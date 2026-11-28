#!/usr/bin/env bash
# debai-250: build and install umr (AMD's User Mode Register tool).
#
# skillfish-cu, which turns the 40 CU on, writes the WGP masks through umr and
# can do nothing without it. umr is not packaged in Debian, so we build it.
#
# Pinned to a release tag rather than master, for the same reason the rest of
# this setup sits on Debian stable: a rebuild must give the same tool.
# 1.0.11 carries database/cyan_skillfish.asic, the register map for the
# BC-250's GPU.
#
# Built without the GUI, the server and LLVM (shader disassembly): skillfish-cu
# only reads and writes registers, and this keeps the build dependencies to a
# handful of -dev packages.
#
# Installs to /usr/local: /usr/local/bin/umr (the path skillfish-cu expects)
# and the register database in /usr/local/share/umr/database/.
set -euo pipefail

UMR_TAG="${UMR_TAG:-1.0.11}"
UMR_URL="https://gitlab.freedesktop.org/tomstdenis/umr.git"

[ "$(id -u)" -eq 0 ] || { echo "Run as root: sudo $0" >&2; exit 1; }

echo "==> Build dependencies"
apt-get install -y --no-install-recommends \
  git ca-certificates build-essential cmake pkgconf \
  libpciaccess-dev libdrm-dev libncurses-dev zlib1g-dev

SRC="$(mktemp -d /tmp/umr-build.XXXXXX)"
trap 'rm -rf "$SRC"' EXIT

echo "==> umr $UMR_TAG"
git clone --quiet --depth 1 --branch "$UMR_TAG" "$UMR_URL" "$SRC/umr"

cmake -S "$SRC/umr" -B "$SRC/build" \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/usr/local \
  -DUMR_NO_GUI=ON -DUMR_NO_SERVER=ON -DUMR_NO_LLVM=ON
cmake --build "$SRC/build" -j"$(nproc)"
cmake --install "$SRC/build"

echo "==> Check"
/usr/local/bin/umr --help >/dev/null 2>&1 || true
if [ -f /usr/local/share/umr/database/cyan_skillfish.asic ]; then
  echo "umr installed, register map for cyan_skillfish present."
else
  echo "WARNING: umr installed but cyan_skillfish.asic is missing from the database." >&2
fi
if [ -d /sys/kernel/debug/dri ]; then
  /usr/local/bin/umr -e 2>/dev/null | head -5 || true
fi
