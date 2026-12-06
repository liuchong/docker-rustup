# Changelog

## 2026-12-07

- Consolidated all image variants into a single BuildKit multi-stage `Dockerfile` based on `debian:trixie-slim`.
- Added native multi-architecture (`linux/amd64` and `linux/arm64`) builds and end-to-end smoke tests in GitHub Actions.
- Replaced EOL OpenSSL 1.0.2u with Debian `libssl-dev` (OpenSSL 3.5) for `gnu` images and static musl-compiled OpenSSL 3.5.10 LTS for `musl` images.
- Migrated publishing from deprecated Docker Cloud autobuilds (`build.sh`) to GitHub Actions publishing to GHCR (and optionally Docker Hub).
- Removed obsolete `onbuild` and `plus` variants.

## 2017-09-20

- Changed tag from `all3` to `all`.

## 2017-09-16

- Added `onbuild` version for `nightly`.

## 2016-05-20

- Added Dockerfile for `musl` building.
- Removed `libssl-dev`, added a downloaded OpenSSL version.

## 2016-04-15

- Initialized the repository.
