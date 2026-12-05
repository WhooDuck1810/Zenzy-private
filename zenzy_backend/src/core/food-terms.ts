/**
 * Vietnamese dish names that the toxicity model (ViSoBERT) reads as rude because of words like "lòng",
 * "dồi", "phá" or "vú" (production 2026-12-04: a "phá lấu" shop was refused; "Lòng heo, dồi trường" scores 0.63).
 * Before the text goes to the model, each of these phrases is replaced by "món ăn" ("a dish"), so a menu
 * is judged on the rest of its words. Only whole dish names are listed, never a single risky word, so an
 * insult cannot hide behind them. The banned keyword list (BR-01) still sees the original text.
 */
export const FOOD_TERMS = [
  'phá lấu',
  'lòng heo',
  'lòng bò',
  'lòng gà',
  'lòng non',
  'lòng mề',
  'cháo lòng',
  'dồi trường',
  'dồi sụn',
  'dồi heo',
  'dồi chó',
  'tiết canh',
  'óc heo',
  'óc bò',
  'vú dê',
  'vú heo',
  'ngầu pín',
  'cật heo',
  'bao tử',
  'lưỡi bò',
  'đuôi bò',
  'trứng vịt lộn',
  'hột vịt lộn',
  'mắm tôm',
  'bún đậu mắm tôm',
  'thịt chó',
  'cầy tơ',
  'chân gà',
  'ếch chiên',
  'ốc móng tay',
  'ốc len',
  'ốc hương',
  'ốc bươu',
];

// Longest first, so "bún đậu mắm tôm" is replaced before "mắm tôm".
const PATTERN = new RegExp(
  [...FOOD_TERMS].sort((a, b) => b.length - a.length).map((t) => t.replace(/\s+/g, '\\s+')).join('|'),
  'giu',
);

/** The text with every dish name of FOOD_TERMS replaced by "món ăn" (case-insensitive). */
export function maskFoodTerms(text: string): string {
  return text.normalize('NFC').replace(PATTERN, 'món ăn');
}
