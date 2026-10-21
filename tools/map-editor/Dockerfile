# Editor de mapas (YATME adaptado) servido bajo /ot-admin/editor/ detrás del panel (servicio «editor» de
# deploy/docker-compose.yml). La imagen NO lleva assets de Tibia ni mapas: todo llega por volúmenes al arrancar.
#   /assets       ← tools/map-editor/data/sprites-png      (solo lectura; preparar.sh los convierte)
#   /editor-data  ← tools/map-editor/data/editor           (solo lectura; monsters.xml de generar_criaturas.py)
#   /items.xml    ← server/xml/items.xml                   (solo lectura)
#   /maps         ← maps/vigilia                           (lectura y escritura: es lo único que escribe)
FROM node:24.19.0-bookworm-slim AS build
WORKDIR /app
COPY yatme/package.json yatme/package-lock.json ./
# Scripts de instalación desactivados; se recompilan solo los 3 revisados (esbuild, lzma-native, sharp).
RUN npm ci --ignore-scripts && npm rebuild esbuild lzma-native sharp
COPY yatme/ ./
ARG EDITOR_BASE=/ot-admin/editor
ENV EDITOR_BASE=$EDITOR_BASE VITE_STORAGE=server
RUN npx vite build && npm prune --omit=dev --ignore-scripts

FROM node:24.19.0-bookworm-slim
WORKDIR /app
ARG EDITOR_BASE=/ot-admin/editor
ENV NODE_ENV=production EDITOR_BASE=$EDITOR_BASE HOST=0.0.0.0 PORT=8080 \
    MAP_DIR=/maps MAP_FILE=vigilia.otbm ASSETS_DIR=/assets ITEMS_XML=/items.xml CREATURES_XML=/editor-data/monsters.xml
COPY --from=build /app/node_modules ./node_modules
COPY --from=build /app/dist ./dist
COPY --from=build /app/server ./server
COPY --from=build /app/data ./data
COPY --from=build /app/package.json /app/tsconfig.server.json ./
EXPOSE 8080
# Corre como root a propósito: maps/vigilia pertenece a root en el host y el contenedor solo puede escribir ahí
# (sistema de archivos de solo lectura, sin capacidades; ver el servicio en docker-compose.yml).
CMD ["node_modules/.bin/tsx", "server/index.ts"]
