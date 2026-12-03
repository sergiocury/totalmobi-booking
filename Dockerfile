# Totalmobi Booking — imagem de produção (Next.js standalone), 2026-12-03.
# O build corre no GitHub Actions (.github/workflows/deploy.yml), não no servidor.
# As NEXT_PUBLIC_* entram como build-args: o Next grava-as no código do browser.

# ── 1. Dependências (camada em cache enquanto os package*.json não mudam) ──
FROM node:22-bookworm-slim AS deps
WORKDIR /app
COPY package.json package-lock.json ./
COPY apps/web/package.json apps/web/
COPY packages/availability/package.json packages/availability/
COPY packages/conversation/package.json packages/conversation/
COPY packages/database/package.json packages/database/
COPY packages/notifications/package.json packages/notifications/
COPY packages/shared/package.json packages/shared/
COPY packages/ui/package.json packages/ui/
COPY packages/whatsapp/package.json packages/whatsapp/
RUN npm ci --no-audit --no-fund

# ── 2. Build ──
FROM node:22-bookworm-slim AS build
WORKDIR /app
COPY --from=deps /app ./
COPY . .
ARG NEXT_PUBLIC_APP_URL
ARG NEXT_PUBLIC_SUPABASE_URL
ARG NEXT_PUBLIC_SUPABASE_ANON_KEY
ENV NEXT_PUBLIC_APP_URL=$NEXT_PUBLIC_APP_URL \
    NEXT_PUBLIC_SUPABASE_URL=$NEXT_PUBLIC_SUPABASE_URL \
    NEXT_PUBLIC_SUPABASE_ANON_KEY=$NEXT_PUBLIC_SUPABASE_ANON_KEY \
    NEXT_TELEMETRY_DISABLED=1
RUN npm run build --workspace=@totalmobi/web

# ── 3. Execução: só a pasta standalone, sem código-fonte nem devDependencies ──
FROM node:22-bookworm-slim AS run
WORKDIR /app
ENV NODE_ENV=production \
    NEXT_TELEMETRY_DISABLED=1 \
    PORT=3000 \
    HOSTNAME=0.0.0.0
COPY --from=build --chown=node:node /app/apps/web/.next/standalone ./
COPY --from=build --chown=node:node /app/apps/web/.next/static ./apps/web/.next/static
COPY --from=build --chown=node:node /app/apps/web/public ./apps/web/public
# Sem root dentro do container.
USER node
EXPOSE 3000
# O favicon responde sem ir à base de dados.
HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
  CMD node -e "fetch('http://127.0.0.1:3000/favicon.ico').then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))"
CMD ["node", "apps/web/server.js"]
