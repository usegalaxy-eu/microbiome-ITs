# sylphd (https://github.com/Abrinca/sylphd) packaged as a Galaxy Interactive Tool.
#
# The image runs two processes:
#   - `sylphd serve` on 127.0.0.1:8765, the profiling API (holds the database)
#   - Caddy on 0.0.0.0:8080, serving upstream's static web app at / and
#     proxying /api/* to the API (prefix stripped), so page and API share one
#     origin and no CORS configuration is needed.
#
# Reads and assemblies are sketched in the user's browser (WebAssembly); only
# the sketch is uploaded. The WebAssembly sketcher is not committed upstream
# (web/wasm is gitignored), so it is built here from the same release tag.
ARG SYLPHD_VERSION=0.10.0

# --- stage 1: web app + WebAssembly sketcher --------------------------------
FROM rust:1-slim-trixie AS web
ARG SYLPHD_VERSION
# Must match the `wasm-bindgen` crate pin in upstream rust/Cargo.toml.
ARG WASM_BINDGEN_VERSION=0.2.129
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl git binaryen \
    && rm -rf /var/lib/apt/lists/*
RUN rustup target add wasm32-unknown-unknown \
    && curl -fsSL "https://github.com/wasm-bindgen/wasm-bindgen/releases/download/${WASM_BINDGEN_VERSION}/wasm-bindgen-${WASM_BINDGEN_VERSION}-x86_64-unknown-linux-musl.tar.gz" \
       | tar -xz --strip-components=1 -C /usr/local/bin \
         "wasm-bindgen-${WASM_BINDGEN_VERSION}-x86_64-unknown-linux-musl/wasm-bindgen"
RUN git clone --depth 1 --branch "v${SYLPHD_VERSION}" https://github.com/Abrinca/sylphd /src
WORKDIR /src
RUN rust/sylphd-wasm/build.sh web/wasm \
    && test -s web/wasm/sylph_sketch_bg.wasm

# --- stage 2: runtime ---------------------------------------------------------
FROM abrincagenomics/sylphd:${SYLPHD_VERSION}
ARG SYLPHD_VERSION

LABEL org.opencontainers.image.title="sylphd" \
      org.opencontainers.image.description="sylphd server and web app (sylph read profiling and assembly identification), packaged for the Galaxy Interactive Tools framework" \
      org.opencontainers.image.source="https://github.com/Abrinca/sylphd" \
      org.opencontainers.image.version="${SYLPHD_VERSION}" \
      org.opencontainers.image.licenses="AGPL-3.0-or-later"

RUN apt-get update \
    && apt-get install -y --no-install-recommends caddy curl \
    && rm -rf /var/lib/apt/lists/*

COPY --from=web /src/web/ /srv/web/
# Points the web app at ./api on its own origin (see the file for details).
COPY docker/config.js /srv/web/config.js
COPY docker/Caddyfile /etc/caddy/Caddyfile
COPY docker/entrypoint.sh /usr/local/bin/sylphd-gxit

ARG PORT=8080
EXPOSE ${PORT}

# Galaxy appends its job script to the container command, so no ENTRYPOINT:
# the tool XML's <command> calls sylphd-gxit itself.
ENTRYPOINT []
CMD ["/usr/local/bin/sylphd-gxit"]
