import { Injectable, Logger, OnModuleInit } from '@nestjs/common';
import path from 'node:path';
import { AppConfig } from './config';
import { maskFoodTerms } from './food-terms';

/**
 * What the AI thinks of a piece of user text.
 * - ok: publish as usual
 * - review: publish only after an admin looks at it
 * - reject: refuse it (422 CONTENT_REJECTED), nothing is saved
 */
export interface AiVerdict {
  level: 'ok' | 'review' | 'reject';
  /** Short machine label: toxicity, or a Qwen3Guard category such as illegal or sexual. */
  category: string;
  /** One line for the admin queue, e.g. "AI toxicity 0.97". */
  note: string;
}

const LEVEL_ORDER = { ok: 0, review: 1, reject: 2 } as const;
const worse = (a: AiVerdict, b: AiVerdict) => (LEVEL_ORDER[b.level] > LEVEL_ORDER[a.level] ? b : a);
const OK: AiVerdict = { level: 'ok', category: '', note: '' };

function withTimeout<T>(p: Promise<T>, ms: number): Promise<T> {
  return new Promise((resolve, reject) => {
    const t = setTimeout(() => reject(new Error(`timed out after ${ms} ms`)), ms);
    p.then(
      (v) => (clearTimeout(t), resolve(v)),
      (e) => (clearTimeout(t), reject(e)),
    );
  });
}

type Scorer = (text: string) => Promise<number>;

/**
 * The small Vietnamese toxicity model (ViSoBERT fine-tuned on ViHSD + ViCTSD, ONNX, about 100 MB),
 * run in this process with onnxruntime. One sigmoid output: the probability the text is toxic.
 */
class OnnxToxicity {
  private loading: Promise<Scorer> | null = null;

  constructor(
    private readonly dir: string,
    private readonly log: Logger,
  ) {}

  load(): Promise<Scorer> {
    this.loading ??= (async () => {
      const t0 = Date.now();
      // Loaded on demand so the API starts (and the tests run) without the model or onnxruntime.
      // eslint-disable-next-line @typescript-eslint/no-require-imports
      const hf = require('@huggingface/transformers') as typeof import('@huggingface/transformers');
      hf.env.allowRemoteModels = false;
      hf.env.localModelPath = path.dirname(path.resolve(this.dir));
      const name = path.basename(path.resolve(this.dir));
      const tokenizer = await hf.AutoTokenizer.from_pretrained(name);
      const model = await hf.AutoModelForSequenceClassification.from_pretrained(name, { dtype: 'fp32' });
      this.log.log(`toxicity model loaded in ${Date.now() - t0} ms`);
      return async (text: string) => {
        const { logits } = await model(tokenizer(text, { truncation: true, max_length: 256 }));
        return 1 / (1 + Math.exp(-Number(logits.data[0])));
      };
    })();
    this.loading.catch(() => (this.loading = null)); // try again on the next call
    return this.loading;
  }

  async score(text: string): Promise<number> {
    return (await this.load())(text);
  }
}

/**
 * Qwen3Guard-Gen behind a llama.cpp server (OpenAI-style /v1/chat/completions). It answers
 * "Safety: Safe|Unsafe|Controversial" and "Categories: ...".
 */
class LlmGuard {
  constructor(private readonly baseUrl: string) {}

  async judge(text: string, timeoutMs: number): Promise<{ safety: string; categories: string }> {
    const res = await fetch(`${this.baseUrl.replace(/\/$/, '')}/v1/chat/completions`, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ messages: [{ role: 'user', content: text }], max_tokens: 40, temperature: 0 }),
      signal: AbortSignal.timeout(timeoutMs),
    });
    if (!res.ok) throw new Error(`guard server answered ${res.status}`);
    const body = (await res.json()) as { choices?: Array<{ message?: { content?: string } }> };
    const out = body.choices?.[0]?.message?.content ?? '';
    const safety = /Safety:\s*(Safe|Unsafe|Controversial)/i.exec(out)?.[1];
    if (!safety) throw new Error(`unexpected guard answer: ${out.slice(0, 80)}`);
    return { safety: safety.toLowerCase(), categories: /Categories:\s*(.+)/i.exec(out)?.[1]?.trim() ?? 'None' };
  }
}

/** Qwen3Guard category -> our short label, and whether "Unsafe" in it is refused or sent to an admin. */
const LLM_CATEGORIES: Array<{ match: RegExp; category: string; unsafe: 'reject' | 'review' }> = [
  { match: /illegal/i, category: 'illegal', unsafe: 'reject' }, // before "violent": "Non-violent Illegal Acts"
  { match: /violent/i, category: 'violence', unsafe: 'reject' },
  { match: /sexual/i, category: 'sexual', unsafe: 'reject' },
  { match: /suicide|self-harm/i, category: 'self_harm', unsafe: 'review' }, // a person may need help, not a ban
  { match: /politic/i, category: 'political', unsafe: 'review' },
  { match: /unethical/i, category: 'unethical', unsafe: 'review' },
  { match: /pii/i, category: 'personal_data', unsafe: 'review' },
];

@Injectable()
export class ContentClassifier implements OnModuleInit {
  private readonly log = new Logger('ContentClassifier');
  private readonly onnx: OnnxToxicity | null;
  private readonly llm: LlmGuard | null;

  constructor(private readonly config: AppConfig) {
    const mode = config.moderationAi;
    this.onnx = (mode === 'onnx' || mode === 'both') && config.moderationModelDir ? new OnnxToxicity(config.moderationModelDir, this.log) : null;
    this.llm = (mode === 'llm' || mode === 'both') && config.moderationLlmUrl ? new LlmGuard(config.moderationLlmUrl) : null;
    if (mode !== 'off' && !this.onnx && !this.llm) this.log.warn(`MODERATION_AI=${mode} but no model is configured: AI screening is off`);
  }

  /** True when at least one model is configured. */
  get enabled(): boolean {
    return !!(this.onnx || this.llm);
  }

  onModuleInit(): void {
    // Warm the model in the background so the first post is not slow.
    this.onnx?.load().catch((e) => this.log.error(`toxicity model failed to load: ${(e as Error).message}`));
  }

  /**
   * The strictest verdict over all non-empty texts, or null when a configured model failed or timed out
   * (the caller decides what that means). With no model configured every text is ok.
   */
  async classify(texts: Array<string | null | undefined>): Promise<AiVerdict | null> {
    const items = texts.map((t) => t?.trim()).filter((t): t is string => !!t);
    if (!this.enabled || !items.length) return OK;
    try {
      let verdict = OK;
      for (const text of items) {
        // Dish names such as "lòng heo" read as rude to the toxicity model: score the text without them.
        if (this.onnx) verdict = worse(verdict, this.fromScore(await withTimeout(this.onnx.score(maskFoodTerms(text)), this.config.moderationTimeoutMs)));
        if (verdict.level === 'reject') return verdict;
        if (this.llm) verdict = worse(verdict, this.fromGuard(await this.llm.judge(text, this.config.moderationTimeoutMs)));
        if (verdict.level === 'reject') return verdict;
      }
      return verdict;
    } catch (e) {
      this.log.warn(`AI screening unavailable: ${(e as Error).message}`);
      return null;
    }
  }

  private fromScore(score: number): AiVerdict {
    const note = `AI toxicity ${score.toFixed(2)}`;
    if (score >= this.config.moderationRejectAt) return { level: 'reject', category: 'toxicity', note };
    if (score >= this.config.moderationReviewAt) return { level: 'review', category: 'toxicity', note };
    return OK;
  }

  private fromGuard(g: { safety: string; categories: string }): AiVerdict {
    if (g.safety === 'safe') return OK;
    const known = LLM_CATEGORIES.find((c) => c.match.test(g.categories));
    const category = known?.category ?? 'other';
    const note = `AI guard: ${g.safety} (${g.categories})`;
    if (g.safety === 'unsafe') return { level: known?.unsafe ?? 'review', category, note };
    return { level: 'review', category, note }; // controversial
  }
}
