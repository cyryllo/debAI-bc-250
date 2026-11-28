#!/usr/bin/env bash
# Build the debai-250 kernel: vanilla Linux 7.3.4 + the author's 49 patches
# (patches/, from SkillFishOS kernel-build/userpatches-350) + Debian's own 7.3.4 config, packaged with
# `make bindeb-pkg`. Runs inside a debian:trixie container, so nothing gets
# installed on the host.
#
#   kernel/build.sh            # everything
#   kernel/build.sh prepare    # download, patch, configure; no compile
#
# Work dir (sources, tree, .debs): $WORK, default ~/debai-250-kernel-build.
# Needs: docker usable without sudo, ~40 GB free in $WORK.
set -euo pipefail

KVER=7.3.4
DEB_KCONFIG_PKG=linux-base-7.3.4+deb13-amd64   # Debian backports 7.3.4-1~bpo13+1
PKGVERSION="${KVER}-1debai1"

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PATCHES="$HERE/patches"
WORK="${WORK:-$HOME/debai-250-kernel-build}"
IMAGE=debai-250-kernel-build:trixie
STEP="${1:-all}"

log() { printf '==> %s\n' "$*"; }
die() { printf '!!! %s\n' "$*" >&2; exit 1; }

# ---------------------------------------------------------------- inside ----
if [ "${DEBAI_INSIDE:-}" = 1 ]; then
    cd /work
    mkdir -p src debian-config out

    # 1. Source tarball, checked against kernel.org's signed checksum list.
    cd src
    [ -f "linux-$KVER.tar.xz" ] || curl -fsSLO "https://cdn.kernel.org/pub/linux/kernel/v7.x/linux-$KVER.tar.xz"
    [ -f sha256sums.asc ] || curl -fsSLO "https://cdn.kernel.org/pub/linux/kernel/v7.x/sha256sums.asc"
    export GNUPGHOME=/work/src/.gnupg; mkdir -p -m 700 "$GNUPGHOME"
    # sha256sums.asc is signed by the kernel.org checksum autosigner, see
    # https://www.kernel.org/signature.html
    AUTOSIGNER=B8868C80BA62A1FFFAF5FDA9632D3A06589DA6B1
    gpg -q --auto-key-locate clear,wkd --locate-keys autosigner@kernel.org >/dev/null 2>&1 \
        || die "could not fetch the kernel.org autosigner key (WKD)"
    gpg --status-fd 1 --verify sha256sums.asc 2>/dev/null | grep -q "^\[GNUPG:\] VALIDSIG $AUTOSIGNER " \
        || die "sha256sums.asc: no valid signature from $AUTOSIGNER"
    grep " linux-$KVER.tar.xz\$" sha256sums.asc | sha256sum -c --quiet - || die "tarball checksum mismatch"
    log "linux-$KVER.tar.xz: signature and checksum OK"
    cd ..

    # 2. Debian's config for the same version.
    CFG="debian-config/config-$KVER+deb13-amd64"
    [ -f "$CFG" ] || die "$CFG missing (the host part fetches it)"

    # 3. Fresh tree every time: no leftovers from a previous run, no .git
    #    (setlocalversion would append "+" to the release).
    rm -rf "linux-$KVER"
    tar xf "src/linux-$KVER.tar.xz"
    cd "linux-$KVER"
    n=0
    for p in /patches/*.mypatch; do
        patch -p1 -F0 -s --no-backup-if-mismatch < "$p" || die "patch failed: ${p##*/}"
        n=$((n + 1))
    done
    log "applied $n patches (no fuzz)"
    printf '%s\n' "$n" > ../out/patch-count

    # 4. Config: Debian's + our fragment.
    cp "/work/$CFG" .config
    scripts/kconfig/merge_config.sh -m .config /recipe/debai-bc250.config >/dev/null
    make -s olddefconfig
    # Every line of the fragment must survive olddefconfig.
    bad=0
    while IFS= read -r line; do
        case "$line" in CONFIG_*=*|"# CONFIG_"*" is not set") ;; *) continue ;; esac
        grep -qxF -- "$line" .config || { echo "    lost: $line"; bad=1; }
    done < /recipe/debai-bc250.config
    [ "$bad" = 0 ] || die "fragment options did not survive olddefconfig"
    # What vanilla dropped from Debian's config (options from Debian's own patches).
    diff <(grep -E '^CONFIG_' "/work/$CFG" | sort) <(grep -E '^CONFIG_' .config | sort) \
        > ../out/config-vs-debian.diff || true
    cp .config "../out/config-$KVER-debai"
    log "config ready; differences from Debian: out/config-vs-debian.diff"
    log "kernel release: $(make -s kernelrelease)"

    [ "$STEP" = prepare ] && exit 0

    # 5. Build.
    log "building with $(nproc) jobs, started $(date +%H:%M)"
    make -j"$(nproc)" bindeb-pkg KDEB_PKGVERSION="$PKGVERSION" \
        > ../out/build.log 2>&1 || { tail -40 ../out/build.log; die "build failed, see out/build.log"; }
    cd ..
    mv ./*.deb out/ 2>/dev/null || true
    rm -f ./*.buildinfo ./*.changes
    log "done $(date +%H:%M):"
    ls -la out/*.deb
    exit 0
fi

# ------------------------------------------------------------------ host ----
case "$STEP" in all|prepare) ;; *) die "usage: $0 [prepare]" ;; esac
[ -d "$PATCHES" ] || die "no $PATCHES"
[ "$(ls "$PATCHES"/*.mypatch | wc -l)" = 49 ] || die "expected 49 patches in $PATCHES"
mkdir -p "$WORK/debian-config"

log "build image $IMAGE"
docker build -q -t "$IMAGE" --build-arg UID="$(id -u)" --build-arg GID="$(id -g)" "$HERE" >/dev/null

CFG="$WORK/debian-config/config-$KVER+deb13-amd64"
if [ ! -f "$CFG" ]; then
    log "fetch Debian's config from $DEB_KCONFIG_PKG (trixie-backports)"
    docker run --rm -u 0 -v "$WORK/debian-config:/out" debian:trixie bash -euc "
        echo 'deb http://deb.debian.org/debian trixie-backports main' > /etc/apt/sources.list.d/bpo.list
        apt-get update -qq
        cd /tmp && apt-get download -qq -t trixie-backports $DEB_KCONFIG_PKG
        dpkg-deb -x ./*.deb x
        install -o $(id -u) -g $(id -g) -m 644 x/usr/lib/modules/*/config /out/config-$KVER+deb13-amd64"
fi

docker run --rm -e DEBAI_INSIDE=1 \
    -v "$WORK:/work" -v "$PATCHES:/patches:ro" -v "$HERE:/recipe:ro" \
    "$IMAGE" bash /recipe/build.sh "$STEP"
