#!/usr/bin/env bash
set -euo pipefail

IMAGE="${1:?usage: smoke.sh <image> <variant>}"
VARIANT="${2:?usage: smoke.sh <image> <variant>}"

echo "=== Smoke testing ${IMAGE} (${VARIANT}) ==="

docker run --rm --user 1000:1000 "${IMAGE}" sh -eu -c '
    rustup --version
    rustc --version
    cargo --version
    rustfmt --version
    clippy-driver --version
'

if [ "${VARIANT}" = "all" ] || [ "${VARIANT}" = "all-musl" ]; then
    docker run --rm "${IMAGE}" sh -eu -c '
        rustup run beta rustc --version
        rustup run nightly rustc --version
    '
fi

case "${VARIANT}" in
    *-musl)
        docker run --rm --user 1000:1000 "${IMAGE}" sh -eu -c '
            arch="$(dpkg --print-architecture)"
            case "${arch}" in
                amd64) target="x86_64-unknown-linux-musl" ;;
                arm64) target="aarch64-unknown-linux-musl" ;;
                *) echo "Unsupported arch: ${arch}" >&2; exit 1 ;;
            esac

            work="$(mktemp -d)"
            trap "rm -rf \"${work}\"" EXIT
            cd "${work}"

            cargo new --vcs none --bin smoke
            cd smoke
            cargo build --release
            bin="target/${target}/release/smoke"
            test -x "${bin}"
            if readelf -l "${bin}" | grep -q "INTERP"; then
                echo "Expected static binary, found PT_INTERP in ${bin}" >&2
                exit 1
            fi
            out="$("${bin}")"
            test "${out}" = "Hello, world!"

            ssl_ver="$(pkg-config --modversion openssl)"
            echo "musl OpenSSL pkg-config version: ${ssl_ver}"
            case "${ssl_ver}" in
                3.5.*) ;;
                *) echo "Unexpected OpenSSL version: ${ssl_ver}" >&2; exit 1 ;;
            esac

            cat > "${work}/ssl_check.c" <<EOF
#include <stdio.h>
#include <openssl/crypto.h>
int main(void) {
    printf("%s\n", OpenSSL_version(OPENSSL_VERSION));
    return 0;
}
EOF
            musl-gcc -static \
                -I"${OPENSSL_INCLUDE_DIR}" \
                "${work}/ssl_check.c" \
                -L"${OPENSSL_LIB_DIR}" -lssl -lcrypto \
                -o "${work}/ssl_check"
            if readelf -l "${work}/ssl_check" | grep -q "INTERP"; then
                echo "Expected static OpenSSL binary, found PT_INTERP" >&2
                exit 1
            fi
            ssl_out="$("${work}/ssl_check")"
            echo "Static musl OpenSSL output: ${ssl_out}"
            case "${ssl_out}" in
                "OpenSSL 3.5."*) ;;
                *) echo "Unexpected runtime OpenSSL version: ${ssl_out}" >&2; exit 1 ;;
            esac
        '
        ;;
    *)
        docker run --rm --user 1000:1000 "${IMAGE}" sh -eu -c '
            work="$(mktemp -d)"
            trap "rm -rf \"${work}\"" EXIT
            cd "${work}"

            cargo new --vcs none --bin smoke
            cd smoke
            cargo build --release
            out="$(./target/release/smoke)"
            test "${out}" = "Hello, world!"

            ssl_ver="$(pkg-config --modversion openssl)"
            echo "gnu OpenSSL pkg-config version: ${ssl_ver}"
        '
        ;;
esac

echo "=== Passed smoke test for ${IMAGE} (${VARIANT}) ==="
