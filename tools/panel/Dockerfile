# Panel de administración de OT-MMO para producción (servicio «panel» de deploy/docker-compose.yml).
# Los secretos NO van en la imagen: llegan por env_file (.env.local, fuera de git) al arrancar.
FROM node:24.19.0-bookworm-slim AS build
WORKDIR /app
RUN npm install -g pnpm@11.0.9 --ignore-scripts
COPY package.json pnpm-lock.yaml ./
RUN pnpm install --frozen-lockfile --ignore-scripts
COPY . .
# El basePath de Next es de compilación.
ARG PANEL_BASE_PATH=/ot-admin
ENV PANEL_BASE_PATH=$PANEL_BASE_PATH NEXT_TELEMETRY_DISABLED=1
RUN pnpm build && pnpm prune --prod --ignore-scripts

FROM node:24.19.0-bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends git && rm -rf /var/lib/apt/lists/*
WORKDIR /app
ENV NODE_ENV=production NEXT_TELEMETRY_DISABLED=1 PANEL_BASE_PATH=/ot-admin
COPY --from=build --chown=node:node /app/package.json /app/next.config.mjs ./
COPY --from=build --chown=node:node /app/node_modules ./node_modules
COPY --from=build --chown=node:node /app/.next ./.next
# public/: estáticos (sonidos de los anuncios para «Oír» en /anuncios; copia de client/otclient/data/sounds/anuncios)
COPY --from=build --chown=node:node /app/public ./public
USER node
EXPOSE 3020
CMD ["node_modules/.bin/next", "start", "-H", "0.0.0.0", "-p", "3020"]
