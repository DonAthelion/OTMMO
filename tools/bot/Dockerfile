# El Faro (bot de Discord). El token llega por env_file (tools/bot/.env.local), nunca dentro de la imagen.
FROM node:24.19.0-bookworm-slim
WORKDIR /bot
COPY package.json package-lock.json ./
RUN npm ci --omit=dev
COPY *.js ./
USER node
CMD ["node", "bot.js"]
