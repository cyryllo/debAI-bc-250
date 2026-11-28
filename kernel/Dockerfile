# Build environment for the debai-250 kernel: plain Debian 13, the same
# toolchain Debian used for linux 7.3.4-1~bpo13+1 (gcc 14.2, pahole 1.30,
# rustc 1.85.1), so DKMS modules built later on the board match the kernel.
FROM debian:trixie

RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential bc bison flex kmod cpio rsync python3 \
        libssl-dev libelf-dev libdw-dev dwarves \
        debhelper dpkg-dev fakeroot \
        xz-utils zstd ca-certificates curl gnupg \
        rustc rust-src rustfmt bindgen libclang-dev clang lld \
    && rm -rf /var/lib/apt/lists/*

ARG UID=1000
ARG GID=1000
RUN groupadd -g "$GID" build && useradd -m -u "$UID" -g "$GID" build
USER build
WORKDIR /work
