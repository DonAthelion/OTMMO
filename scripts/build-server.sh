#!/bin/bash
# Compila Canary (server/canary) dentro de un contenedor Ubuntu 24.04 con vcpkg.
# Salida: server/bin/canary. Caché de vcpkg en .cache/vcpkg (compartida con build-web.sh).
# ponytail: el Dockerfile.x86 de Canary exige un feed NuGet privado; por eso usamos este builder propio.
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$PWD
CPUS=${CPUS:-6}   # la máquina comparte CPU con los servidores de Eldervale: no usar las 12
IMAGE=otmmo-builder:24.04

mkdir -p .cache/vcpkg .cache/vcpkg-downloads server/bin

if ! docker image inspect $IMAGE >/dev/null 2>&1; then
  docker build -t $IMAGE - <<'EOF'
FROM ubuntu:24.04
ENV DEBIAN_FRONTEND=noninteractive TZ=Etc/UTC
RUN apt-get update && apt-get install -y --no-install-recommends \
    cmake git unzip build-essential ca-certificates curl zip tar pkg-config ninja-build \
    autoconf autoconf-archive automake libtool libtool-bin python3 tzdata linux-libc-dev perl \
 && rm -rf /var/lib/apt/lists/*
EOF
fi

BASELINE=$(grep builtin-baseline server/canary/vcpkg.json | cut -d'"' -f4)

docker run --rm --cpus="$CPUS" \
  -v "$ROOT/server/canary":/srv \
  -v "$ROOT/server/bin":/out \
  -v "$ROOT/.cache/vcpkg":/root/.cache/vcpkg \
  -v "$ROOT/.cache/vcpkg-downloads":/opt/vcpkg-downloads \
  -e BASELINE="$BASELINE" -e JOBS="$CPUS" -w /srv $IMAGE bash -euo pipefail -c '
    git clone -q https://github.com/microsoft/vcpkg.git /opt/vcpkg
    git -C /opt/vcpkg checkout -q "$BASELINE"
    /opt/vcpkg/bootstrap-vcpkg.sh -disableMetrics >/dev/null
    export VCPKG_ROOT=/opt/vcpkg VCPKG_DOWNLOADS=/opt/vcpkg-downloads VCPKG_MAX_CONCURRENCY=$JOBS
    cmake --preset linux-release -DTOGGLE_BIN_FOLDER=ON -DBUILD_TESTS=OFF
    cmake --build --preset linux-release -j "$JOBS"
    cp build/linux-release/bin/canary /out/canary
  '
ls -lh server/bin/canary
