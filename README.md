# docker-rustup

[![Build](https://github.com/liuchong/docker-rustup/actions/workflows/build.yml/badge.svg?branch=master)](https://github.com/liuchong/docker-rustup/actions/workflows/build.yml)

Multi-architecture (`linux/amd64`, `linux/arm64`) Rust Docker images managed with `rustup`, based on Debian 13 (`trixie-slim`), with ready-to-use `musl` static linking and static OpenSSL 3.5 LTS support.

Images are built and smoke-tested natively on GitHub Actions and published to:

- GitHub Container Registry: `ghcr.io/liuchong/rustup`
- Docker Hub: `liuchong/rustup` (https://hub.docker.com/r/liuchong/rustup)

## Tags

| Tag(s) | Toolchains | Default target | OpenSSL |
| :--- | :--- | :--- | :--- |
| `latest`, `musl`, `all-musl` | `stable` (default), `beta`, `nightly` | `*-unknown-linux-musl` (static) | Static OpenSSL 3.5 LTS (`musl`) |
| `all` | `stable` (default), `beta`, `nightly` | `*-unknown-linux-gnu` | Debian `libssl-dev` (OpenSSL 3.5) |
| `stable-musl`, `<version>-musl`, `<major.minor>-musl` | Pinned stable release | `*-unknown-linux-musl` (static) | Static OpenSSL 3.5 LTS (`musl`) |
| `stable`, `<version>`, `<major.minor>` | Pinned stable release | `*-unknown-linux-gnu` | Debian `libssl-dev` (OpenSSL 3.5) |
| `beta-musl` | `beta` | `*-unknown-linux-musl` (static) | Static OpenSSL 3.5 LTS (`musl`) |
| `beta` | `beta` | `*-unknown-linux-gnu` | Debian `libssl-dev` (OpenSSL 3.5) |
| `nightly-musl` | `nightly` | `*-unknown-linux-musl` (static) | Static OpenSSL 3.5 LTS (`musl`) |
| `nightly` | `nightly` | `*-unknown-linux-gnu` | Debian `libssl-dev` (OpenSSL 3.5) |

All images include `rustup`, `rustc`, `cargo`, `rustfmt`, `clippy`, `git`, `pkg-config`, and `build-essential`, with world-writable `RUSTUP_HOME=/usr/local/rustup` and `CARGO_HOME=/usr/local/cargo` so both `root` and non-root (`--user`) containers work cleanly.

## Usage

### Pull images

```sh
docker pull ghcr.io/liuchong/rustup:latest
docker pull ghcr.io/liuchong/rustup:stable
docker pull ghcr.io/liuchong/rustup:stable-musl
```

### Build a static musl binary

The `musl` images configure Cargo's default target and `musl-gcc` linker automatically for the container architecture (`x86_64-unknown-linux-musl` on `amd64`, `aarch64-unknown-linux-musl` on `arm64`):

```sh
docker run --rm -u "$(id -u):$(id -g)" -v "$PWD:/work" -w /work \
  ghcr.io/liuchong/rustup:musl cargo build --release
```

To use another installed toolchain (`beta` or `nightly`) in `latest` / `musl` / `all-musl` / `all`:

```sh
docker run --rm -u "$(id -u):$(id -g)" -v "$PWD:/work" -w /work \
  ghcr.io/liuchong/rustup:musl rustup run nightly cargo build --release
```

### Multi-stage `FROM scratch` example

See [examples/Dockerfile](examples/Dockerfile) for a minimal static runtime container built with `ghcr.io/liuchong/rustup:stable-musl`.

## Building from source

All variants are built from the single multi-stage [Dockerfile](Dockerfile):

```sh
# Build a musl image with all 3 toolchains
docker buildx build --target musl \
  --build-arg DEFAULT_TOOLCHAIN=stable \
  --build-arg EXTRA_TOOLCHAINS="beta nightly" \
  -t rustup:all-musl .

# Build a pinned stable glibc image
docker buildx build --target gnu \
  --build-arg DEFAULT_TOOLCHAIN=1.100.1 \
  -t rustup:1.100.1 .
```

## Automated publishing

The [Build workflow](.github/workflows/build.yml) runs weekly, on pushes to `master`, and on manual dispatch. It resolves the latest Rust stable version from `channel-rust-stable.toml`, builds and smoke-tests all variants natively on `ubuntu-24.04` (`amd64`) and `ubuntu-24.04-arm` (`arm64`), and publishes multi-arch manifests to GHCR automatically. If `DOCKERHUB_USERNAME` and `DOCKERHUB_TOKEN` repository secrets are configured, it also publishes the same multi-arch manifests to Docker Hub.

## License

[MIT](LICENSE)
