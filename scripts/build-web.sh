#!/bin/bash
# Compila OTClient Redemption (client/otclient) a WebAssembly.
# Mismas banderas que client/otclient/Dockerfile.browser, pero con emsdk FIJO (el oficial usa "latest").
# Salida: web/dist-release/ o web/dist-debug/ (otclient.html/.js/.wasm/.data).
# BUILD_TYPE=Debug -> ws:// sin TLS (solo sirve abierto desde localhost). Release -> wss://.
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$PWD
CPUS=${CPUS:-6}
BUILD_TYPE=${BUILD_TYPE:-Release}
EMSDK_VERSION=6.0.11
IMAGE=otmmo-emsdk:$EMSDK_VERSION

OUT=${OUT_DIR:-web/dist-${BUILD_TYPE,,}}   # OUT_DIR=web/dist-prueba compila SIN tocar lo que sirve el sitio
mkdir -p .cache/vcpkg-wasm .cache/vcpkg-downloads $OUT

if ! docker image inspect $IMAGE >/dev/null 2>&1; then
  docker build -t $IMAGE - <<EOF
FROM emscripten/emsdk:$EMSDK_VERSION
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
    autoconf autoconf-archive automake libltdl-dev libtool libtool-bin ninja-build pkg-config zip unzip perl \
 && rm -rf /var/lib/apt/lists/*
EOF
fi

BASELINE=$(grep builtin-baseline client/otclient/vcpkg.json | cut -d'"' -f4)

# Sello de versión: se empaqueta en el .data y el Admin Panel (game_admin) lo enseña al pie, para saber de un vistazo si
# la pestaña tiene el cliente recién publicado (el .data solo se renueva al recargar la página). Ignorado en git.
date -u '+%d-%m-%Y %H:%M UTC' > client/otclient/data/version-cliente.txt
BUILD_DIR=/p/client/otclient/build-wasm-${BUILD_TYPE,,}

docker run --rm --cpus="$CPUS" \
  -v "$ROOT":/p \
  -v "$ROOT/$OUT":/out \
  -v "$ROOT/.cache/vcpkg-wasm":/root/.cache/vcpkg \
  -v "$ROOT/.cache/vcpkg-downloads":/opt/vcpkg-downloads \
  -e BASELINE="$BASELINE" -e JOBS="$CPUS" -e BUILD_TYPE="$BUILD_TYPE" -e BUILD_DIR="$BUILD_DIR" \
  -w /p/client/otclient $IMAGE bash -euo pipefail -c '
    git config --global --add safe.directory "*"
    git clone -q https://github.com/microsoft/vcpkg.git /opt/vcpkg
    git -C /opt/vcpkg checkout -q "$BASELINE"
    /opt/vcpkg/bootstrap-vcpkg.sh -disableMetrics >/dev/null
    export VCPKG_ROOT=/opt/vcpkg VCPKG_DOWNLOADS=/opt/vcpkg-downloads VCPKG_MAX_CONCURRENCY=$JOBS
    cmake -G Ninja -S /p/client/otclient -B "$BUILD_DIR" \
      -DWASM=ON \
      -DVCPKG_CHAINLOAD_TOOLCHAIN_FILE=$EMSDK/upstream/emscripten/cmake/Modules/Platform/Emscripten.cmake \
      -DCMAKE_TOOLCHAIN_FILE=/opt/vcpkg/scripts/buildsystems/vcpkg.cmake \
      -DVCPKG_TARGET_TRIPLET=wasm32-emscripten-pthread \
      -DVCPKG_OVERLAY_TRIPLETS=/p/client/otclient/browser/triplets \
      -DVCPKG_OVERLAY_PORTS=/p/client/otclient/browser/overlay-ports \
      -DVCPKG_BUILD_TYPE=${BUILD_TYPE,,} \
      -DWASM_USE_WASM_EXCEPTIONS=OFF \
      -DOPTIONS_ENABLE_IPO=OFF \
      -DTOGGLE_BIN_FOLDER=ON \
      -DCMAKE_BUILD_TYPE=$BUILD_TYPE \
      -DCMAKE_CXX_STANDARD=20 \
      -DCMAKE_C_FLAGS="-pthread -matomics -mbulk-memory -fno-lto" \
      -DCMAKE_CXX_FLAGS="-pthread -matomics -mbulk-memory -fno-lto -std=c++20 -D_LIBCPP_DISABLE_AVAILABILITY -fexperimental-library" \
      -DCMAKE_EXE_LINKER_FLAGS="-pthread -matomics -mbulk-memory -s ALLOW_MEMORY_GROWTH=0 -s INITIAL_MEMORY=1073741824 -s USE_PTHREADS=1 -s PTHREAD_POOL_SIZE=4 -s WASM=1 -s NO_EXIT_RUNTIME=1 -fno-lto" \
      -DCMAKE_CXX_FLAGS_RELEASE="-O2 -DNDEBUG -fno-lto" \
      -DCMAKE_CXX_FLAGS_DEBUG="-O0 -g -fno-lto" \
      -DCMAKE_INTERPROCEDURAL_OPTIMIZATION=OFF
    # ninja no vigila los archivos de --preload-file (data/, modules/...): forzamos el re-enlace para re-empaquetarlos.
    rm -f "$BUILD_DIR"/bin/otclient.*
    cmake --build "$BUILD_DIR" --target otclient -j"$JOBS"
    # Publicar sin hueco: copiar aparte y renombrar (mismo disco = atómico por archivo). Antes se borraba /out y durante
    # unos segundos el sitio no servía nada. El .js va al final: trae el package_uuid que decide si se baja el .data.
    rm -rf /out/.nuevo; mkdir -p /out/.nuevo; cp -r "$BUILD_DIR"/bin/. /out/.nuevo/
    for f in otclient.data otclient.wasm otclient.html otclient.js; do mv -f /out/.nuevo/$f /out/; done
    rm -rf /out/.nuevo
  '
ls -lh $OUT
