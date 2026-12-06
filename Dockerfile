# syntax=docker/dockerfile:1

ARG DEBIAN_VERSION=trixie-slim
ARG OPENSSL_VERSION=3.5.10
ARG DEFAULT_TOOLCHAIN=stable
ARG EXTRA_TOOLCHAINS=""
ARG RUSTUP_PROFILE=default

FROM debian:${DEBIAN_VERSION} AS rustup-base

ARG DEFAULT_TOOLCHAIN
ARG EXTRA_TOOLCHAINS
ARG RUSTUP_PROFILE

LABEL org.opencontainers.image.title="docker-rustup" \
      org.opencontainers.image.description="Multi-toolchain Rust Docker images with rustup and musl static build support" \
      org.opencontainers.image.source="https://github.com/liuchong/docker-rustup" \
      org.opencontainers.image.licenses="MIT"

ENV RUSTUP_HOME=/usr/local/rustup \
    CARGO_HOME=/usr/local/cargo \
    PATH=/usr/local/cargo/bin:$PATH

WORKDIR /work

RUN set -eux; \
    apt-get update; \
    apt-get install -y --no-install-recommends \
        build-essential \
        ca-certificates \
        curl \
        git \
        pkg-config \
        ; \
    rm -rf /var/lib/apt/lists/*; \
    curl --proto '=https' --tlsv1.2 -fsSL https://sh.rustup.rs | \
        sh -s -- -y --no-modify-path \
            --profile "${RUSTUP_PROFILE}" \
            --default-toolchain "${DEFAULT_TOOLCHAIN}"; \
    for tc in ${EXTRA_TOOLCHAINS}; do \
        rustup toolchain install --profile "${RUSTUP_PROFILE}" "${tc}"; \
    done; \
    mkdir -p /work; \
    chmod 1777 /work; \
    chmod -R a+w "${RUSTUP_HOME}" "${CARGO_HOME}"; \
    rustup --version; \
    rustc --version; \
    cargo --version

FROM rustup-base AS gnu

RUN set -eux; \
    apt-get update; \
    apt-get install -y --no-install-recommends \
        libssl-dev \
        ; \
    rm -rf /var/lib/apt/lists/*

FROM debian:${DEBIAN_VERSION} AS openssl-musl-builder

ARG OPENSSL_VERSION

RUN set -eux; \
    apt-get update; \
    apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        gcc \
        linux-libc-dev \
        make \
        musl-dev \
        musl-tools \
        perl \
        ; \
    rm -rf /var/lib/apt/lists/*; \
    arch="$(dpkg --print-architecture)"; \
    case "${arch}" in \
        amd64) \
            musl_inc="/usr/include/x86_64-linux-musl"; \
            gnu_inc="/usr/include/x86_64-linux-gnu"; \
            openssl_target="linux-x86_64"; \
            openssl_extra_flags=""; \
            ;; \
        arm64) \
            musl_inc="/usr/include/aarch64-linux-musl"; \
            gnu_inc="/usr/include/aarch64-linux-gnu"; \
            openssl_target="linux-aarch64"; \
            openssl_extra_flags="-mno-outline-atomics"; \
            ;; \
        *) \
            echo "Unsupported architecture: ${arch}" >&2; \
            exit 1; \
            ;; \
    esac; \
    ln -s /usr/include/linux "${musl_inc}/linux"; \
    ln -s /usr/include/asm-generic "${musl_inc}/asm-generic"; \
    ln -s "${gnu_inc}/asm" "${musl_inc}/asm"; \
    mkdir -p /tmp/openssl-build; \
    cd /tmp/openssl-build; \
    url="https://github.com/openssl/openssl/releases/download/openssl-${OPENSSL_VERSION}/openssl-${OPENSSL_VERSION}.tar.gz"; \
    curl --proto '=https' --tlsv1.2 -fsSLO "${url}"; \
    curl --proto '=https' --tlsv1.2 -fsSLO "${url}.sha256"; \
    sha256sum -c "openssl-${OPENSSL_VERSION}.tar.gz.sha256"; \
    tar -xzf "openssl-${OPENSSL_VERSION}.tar.gz"; \
    cd "openssl-${OPENSSL_VERSION}"; \
    CC=musl-gcc ./Configure "${openssl_target}" \
        --prefix=/usr/local/musl \
        --openssldir=/usr/local/musl/ssl \
        --libdir=lib \
        no-shared \
        no-module \
        no-dso \
        no-async \
        no-tests \
        no-docs \
        -Os ${openssl_extra_flags}; \
    make -j"$(nproc)" build_libs; \
    make install_dev; \
    cd /; \
    rm -rf /tmp/openssl-build

FROM rustup-base AS musl

ARG DEFAULT_TOOLCHAIN
ARG EXTRA_TOOLCHAINS

COPY --from=openssl-musl-builder /usr/local/musl /usr/local/musl

ENV OPENSSL_DIR=/usr/local/musl \
    OPENSSL_LIB_DIR=/usr/local/musl/lib \
    OPENSSL_INCLUDE_DIR=/usr/local/musl/include \
    OPENSSL_STATIC=1 \
    PKG_CONFIG_ALLOW_CROSS=1 \
    PKG_CONFIG_PATH=/usr/local/musl/lib/pkgconfig \
    CC_x86_64_unknown_linux_musl=musl-gcc \
    CC_aarch64_unknown_linux_musl=musl-gcc \
    CFLAGS_aarch64_unknown_linux_musl=-mno-outline-atomics

RUN set -eux; \
    apt-get update; \
    apt-get install -y --no-install-recommends \
        linux-libc-dev \
        musl-dev \
        musl-tools \
        ; \
    rm -rf /var/lib/apt/lists/*; \
    arch="$(dpkg --print-architecture)"; \
    case "${arch}" in \
        amd64) \
            musl_target="x86_64-unknown-linux-musl"; \
            musl_inc="/usr/include/x86_64-linux-musl"; \
            gnu_inc="/usr/include/x86_64-linux-gnu"; \
            ;; \
        arm64) \
            musl_target="aarch64-unknown-linux-musl"; \
            musl_inc="/usr/include/aarch64-linux-musl"; \
            gnu_inc="/usr/include/aarch64-linux-gnu"; \
            printf '#!/bin/sh\nexec /usr/bin/musl-gcc -mno-outline-atomics "$@"\n' > /usr/local/bin/musl-gcc; \
            chmod +x /usr/local/bin/musl-gcc; \
            ;; \
        *) \
            echo "Unsupported architecture: ${arch}" >&2; \
            exit 1; \
            ;; \
    esac; \
    ln -s /usr/include/linux "${musl_inc}/linux"; \
    ln -s /usr/include/asm-generic "${musl_inc}/asm-generic"; \
    ln -s "${gnu_inc}/asm" "${musl_inc}/asm"; \
    for tc in ${DEFAULT_TOOLCHAIN} ${EXTRA_TOOLCHAINS}; do \
        rustup target add "${musl_target}" --toolchain "${tc}"; \
    done; \
    printf '[build]\ntarget = "%s"\n\n[target.%s]\nlinker = "musl-gcc"\n' \
        "${musl_target}" "${musl_target}" > "${CARGO_HOME}/config.toml"; \
    chmod -R a+w "${RUSTUP_HOME}" "${CARGO_HOME}"
