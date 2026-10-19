# Runtime de Canary. El binario NO se copia: se monta desde server/bin (lo produce scripts/build-server.sh).
FROM ubuntu:24.04
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates tzdata \
 && rm -rf /var/lib/apt/lists/*
WORKDIR /canary
ENTRYPOINT ["/canary/canary"]
