# syntax=docker/dockerfile:1.7
# ---------------------------------------------------------------------------
# ODDS ANALYST — image de l'interface Next.js (build autonome)
#
# API_URL est figé à la construction : les réécritures Next.js (« /api » vers
# l'API) sont compilées dans le serveur autonome. En Docker, l'adresse est donc
# le nom du service Compose : http://api:8000.
#
# HTTPS_ENABLED reste false tant que l'application est servie en HTTP simple.
# Il ne doit passer à true que derrière un reverse proxy TLS.
# ---------------------------------------------------------------------------

FROM node:24-alpine AS deps
WORKDIR /app
ENV NEXT_TELEMETRY_DISABLED=1
COPY package.json package-lock.json ./
RUN npm ci

FROM node:24-alpine AS builder
WORKDIR /app
ENV NEXT_TELEMETRY_DISABLED=1 \
    NODE_ENV=production

ARG API_URL=http://api:8000
ARG HTTPS_ENABLED=false
ENV API_URL=$API_URL \
    HTTPS_ENABLED=$HTTPS_ENABLED

COPY --from=deps /app/node_modules ./node_modules
COPY . .
RUN npm run build

FROM node:24-alpine AS runner
WORKDIR /app
ENV NODE_ENV=production \
    NEXT_TELEMETRY_DISABLED=1 \
    PORT=3100 \
    HOSTNAME=0.0.0.0

RUN addgroup --system --gid 1001 nodejs \
    && adduser --system --uid 1001 nextjs

COPY --from=builder /app/public ./public
COPY --from=builder --chown=nextjs:nodejs /app/.next/standalone ./
COPY --from=builder --chown=nextjs:nodejs /app/.next/static ./.next/static

USER nextjs

EXPOSE 3100

CMD ["node", "server.js"]
