# Build environment for the debai .deb packages (everything except the kernel,
# which has its own image in ../kernel). Plain Debian 13.
FROM debian:trixie

RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential cmake pkgconf git ca-certificates curl file \
        libpciaccess-dev libdrm-dev libncurses-dev zlib1g-dev \
        dpkg-dev apt-utils gnupg xz-utils python3 \
    && rm -rf /var/lib/apt/lists/*

ARG UID=1000
ARG GID=1000
RUN groupadd -g "$GID" build && useradd -m -u "$UID" -g "$GID" build
USER build
WORKDIR /work
