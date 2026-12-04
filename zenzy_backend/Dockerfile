# Zenzy API container (spec 4.8: the API runs as a container).
# Debian slim, not Alpine: onnxruntime-node (the AI content screening, MODERATION_AI=onnx) needs glibc.
FROM node:24-bookworm-slim AS build
WORKDIR /app
# The in-memory MongoDB used by the tests is not needed in the image; no GPU, so no CUDA download either.
ENV MONGOMS_DISABLE_POSTINSTALL=1 ONNXRUNTIME_NODE_INSTALL_CUDA=skip
COPY package.json package-lock.json ./
RUN npm ci
COPY tsconfig.json tsconfig.build.json ./
COPY src src
COPY scripts scripts
RUN npm run build && npm prune --omit=dev \
  # onnxruntime-node ships binaries for every OS: keep only Linux x64 (about 170 MB less). onnxruntime-web
  # is the browser build, never loaded under Node (about 90 MB less).
  && rm -rf node_modules/onnxruntime-node/bin/napi-v3/darwin node_modules/onnxruntime-node/bin/napi-v3/win32 \
            node_modules/onnxruntime-node/bin/napi-v3/linux/arm64 node_modules/onnxruntime-web

# Vietnamese toxicity model (ViSoBERT, MIT, huggingface.co/dangvansam/vietnamese-toxicity), pinned to one
# revision and checked by SHA-256. Only used when MODERATION_AI=onnx|both and MODERATION_MODEL_DIR points here.
FROM scratch AS model
ARG HF=https://huggingface.co/dangvansam/vietnamese-toxicity/resolve/bac60f3e162d3a06003bf561a9f8365982ccc67a
ADD --checksum=sha256:aad975a36b2bf5c0bd8694edd22f277f1a2e8810d47c15769c3ed2b8ecc28678 ${HF}/config.json /vn-toxicity/config.json
ADD --checksum=sha256:3feb78081252fc85422f95a0a0284b6a03cc3522d0dbbcb2c86f2c15c3e5f0c8 ${HF}/tokenizer.json /vn-toxicity/tokenizer.json
ADD --checksum=sha256:a01b61bae21770afdb367d1987659cde76d8dd618e66e532df830b9ab84e0a64 ${HF}/tokenizer_config.json /vn-toxicity/tokenizer_config.json
ADD --checksum=sha256:06e405a36dfe4b9604f484f6a1e619af1a7f7d09e34a8555eb0b77b66318067f ${HF}/special_tokens_map.json /vn-toxicity/special_tokens_map.json
ADD --checksum=sha256:c6b21c36d89d4a3a9b295a06062a22a9605f942446d50a27d5cfee73b97db01a ${HF}/model.onnx /vn-toxicity/onnx/model.onnx

FROM node:24-bookworm-slim
ENV NODE_ENV=production PORT=3000
WORKDIR /app
COPY --from=build /app/package.json ./
COPY --from=build /app/node_modules node_modules
COPY --from=build /app/dist dist
COPY --from=model --chmod=0755 /vn-toxicity models/vn-toxicity
COPY admin admin
USER node
EXPOSE 3000
# The slim image has no wget/curl: Node's fetch does the health check.
HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
  CMD node -e "fetch('http://127.0.0.1:3000/health').then(r=>process.exit(r.ok?0:1),()=>process.exit(1))"
CMD ["node", "dist/src/main.js"]
