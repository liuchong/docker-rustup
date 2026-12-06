# syntax=docker/dockerfile:1

FROM ghcr.io/liuchong/rustup:stable-musl AS builder

WORKDIR /work
COPY Cargo.toml Cargo.lock ./
COPY src ./src

RUN set -eux; \
    cargo build --release; \
    cp target/*-unknown-linux-musl/release/my-program /usr/local/bin/my-program

FROM scratch
COPY --from=builder /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/
COPY --from=builder /usr/local/bin/my-program /my-program
ENTRYPOINT ["/my-program"]
