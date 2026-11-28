#!/usr/bin/env bash
# Build every debai .deb except the kernel (kernel/build.sh does that), in a
# debian:trixie container. Output: $OUT (default ~/debai-250-build/debs).
#
#   packaging/build.sh
#
# Packages:
#   debai-archive        apt source for our repo + trixie-backports + Mesa pin, keyring
#   debai-bc250-base     kernel command line, ACPI P-states, 8-core unlock, debai-check;
#                        pulls Mesa >= 25.1 (from backports)
#   umr                  AMD's register tool, built from the pinned upstream tag
#   debai-bc250-tuning   40 CU (skillfish-cu), GPU governor, CPU OC, fan module, tuner helper
#   debai-bc250-webui    the browser panel (skillfish-tunerd), port 8443
#   debai-bc250-network  Wake-on-LAN
#   debai-kernel         metapackage -> linux-image/headers-7.3.4-debai
#   debai-bc250          metapackage: base + tuning (+ webui recommended)
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/.." && pwd)"
OUT="${OUT:-$HOME/debai-250-build/debs}"
IMAGE=debai-250-packaging:trixie

# Pinned upstreams. A commit hash, not just a tag: what we build is what we checked.
UMR_URL=https://gitlab.freedesktop.org/tomstdenis/umr.git
UMR_TAG=1.0.11
UMR_COMMIT=595b864090693135c65b20e130547028dcdc6f24
SMUOC_URL=https://github.com/bc250-collective/bc250_smu_oc.git
SMUOC_COMMIT=17294cb495cf80bbd27254c711af4742c979d951
KERNEL_REL=7.3.4-debai
KERNEL_PKGVER=7.3.4-1debai1

log() { printf '==> %s\n' "$*"; }
die() { printf '!!! %s\n' "$*" >&2; exit 1; }

# ------------------------------------------------------------------ host ----
if [ "${DEBAI_INSIDE:-}" != 1 ]; then
    [ -f "$HERE/apt/debai-archive-keyring.gpg" ] \
        || die "no packaging/apt/debai-archive-keyring.gpg: run apt-repo/keygen.sh once"
    mkdir -p "$OUT"
    log "build image $IMAGE"
    docker build -q -t "$IMAGE" --build-arg UID="$(id -u)" --build-arg GID="$(id -g)" "$HERE" >/dev/null
    exec docker run --rm -e DEBAI_INSIDE=1 -v "$REPO:/src:ro" -v "$OUT:/out" "$IMAGE" \
        bash /src/packaging/build.sh
fi

# ---------------------------------------------------------------- inside ----
SRC=/src
VERSION=$(cat "$SRC/packaging/VERSION")
MAINT="cyryllo <cyryllo@users.noreply.github.com>"
HOMEPAGE=https://github.com/cyryllo/debAI-bc-250
B=$(mktemp -d)
cd "$B"

# root of a package tree
tree() { mkdir -p "$B/$1/DEBIAN"; echo "$B/$1"; }
# ins MODE SRC DST-IN-TREE
ins() { install -D -m "$1" "$2" "$3"; }

# shlibs:Depends of the given binaries, the way debhelper would compute them.
shlibs() {
    local t; t=$(mktemp -d)
    mkdir "$t/debian"; printf 'Source: x\n\nPackage: x\nArchitecture: any\n' > "$t/debian/control"
    (cd "$t" && dpkg-shlibdeps -O "$@" 2>/dev/null) | sed -n 's/^shlibs:Depends=//p'
    rm -rf "$t"
}

# finish NAME VERSION ARCH "Depends" "Recommends" "Suggests" "Short" "Long text"
finish() {
    local name=$1 ver=$2 arch=$3 dep=$4 rec=$5 sug=$6 short=$7 long=$8 d="$B/$1"
    # maintainer scripts, if any
    for s in preinst postinst prerm postrm; do
        [ -f "$SRC/packaging/scripts/$name.$s" ] && install -m 0755 "$SRC/packaging/scripts/$name.$s" "$d/DEBIAN/$s"
    done
    # every file under /etc is a conffile
    if [ -d "$d/etc" ]; then (cd "$d" && find etc -type f | sed 's|^|/|' | sort) > "$d/DEBIAN/conffiles"; fi
    # copyright
    install -d "$d/usr/share/doc/$name"
    [ -f "$d/usr/share/doc/$name/copyright" ] || cat > "$d/usr/share/doc/$name/copyright" <<EOF
debAI-bc-250 ($HOMEPAGE)
License: GPL-3.0, see /usr/share/common-licenses/GPL-3
Parts come from SkillFishOS (https://github.com/MTSistemi/SkillFishOS, GPL-3.0).
EOF
    {
        echo "Package: $name"
        echo "Version: $ver"
        echo "Architecture: $arch"
        echo "Maintainer: $MAINT"
        echo "Installed-Size: $(du -sk --exclude=DEBIAN "$d" | cut -f1)"
        [ -n "$dep" ] && echo "Depends: $dep"
        [ -n "$rec" ] && echo "Recommends: $rec"
        [ -n "$sug" ] && echo "Suggests: $sug"
        echo "Section: misc"
        echo "Priority: optional"
        echo "Homepage: $HOMEPAGE"
        echo "Description: $short"
        printf '%s\n' "$long" | fold -s -w 76 | sed 's/^/ /; s/^ $/ ./'
    } > "$d/DEBIAN/control"
    (cd "$d" && find . -type f ! -path './DEBIAN/*' -printf '%P\0' | sort -z | xargs -0r md5sum) > "$d/DEBIAN/md5sums"
    dpkg-deb --root-owner-group -Zxz --build "$d" "/out/${name}_${ver}_${arch}.deb" >/dev/null
    log "$(basename "/out/${name}_${ver}_${arch}.deb")"
}

rm -f /out/*.deb

# --- debai-archive ------------------------------------------------------------
d=$(tree debai-archive)
ins 0644 "$SRC/packaging/apt/debai-archive-keyring.gpg" "$d/usr/share/keyrings/debai-archive-keyring.gpg"
ins 0644 "$SRC/packaging/apt/debai.sources"             "$d/etc/apt/sources.list.d/debai.sources"
ins 0644 "$SRC/packaging/apt/debai-backports.sources"   "$d/etc/apt/sources.list.d/debai-backports.sources"
ins 0644 "$SRC/packaging/apt/90-debai-mesa.pref"        "$d/etc/apt/preferences.d/90-debai-mesa.pref"
finish debai-archive "$VERSION" all "" "" "" \
    "apt sources for debAI-bc-250 (BC-250 on Debian 13)" \
    "Adds the debAI-bc-250 package repository and its signing key, Debian trixie-backports, and a pin that takes only Mesa from backports (RADV support for the BC-250 needs Mesa >= 25.1; trixie has 25.0)."

# --- debai-bc250-base ---------------------------------------------------------
d=$(tree debai-bc250-base)
for f in skillfish-is-bc250 skillfish-core-unlock debai-acpi-pstates debai-check; do
    ins 0755 "$SRC/base/bin/$f" "$d/usr/bin/$f"
done
for f in "$SRC"/base/acpi/*; do ins 0644 "$f" "$d/usr/share/debai-250/acpi/${f##*/}"; done
ins 0644 "$SRC/base/grub/90-debai-bc250.cfg" "$d/etc/default/grub.d/90-debai-bc250.cfg"
ins 0644 "$SRC/base/systemd/skillfish-core-unlock.service" "$d/usr/lib/systemd/system/skillfish-core-unlock.service"
ins 0644 "$SRC/base/README.md" "$d/usr/share/doc/debai-bc250-base/README.md"
MESA="(>= 25.1~)"
finish debai-bc250-base "$VERSION" all \
    "debai-archive, mesa-vulkan-drivers $MESA, libgl1-mesa-dri $MESA, libglx-mesa0 $MESA, libegl-mesa0 $MESA, libgbm1 $MESA, mesa-va-drivers $MESA, firmware-amd-graphics, cpio, python3, mokutil, grub2-common" \
    "vulkan-tools" "" \
    "AMD BC-250 base setup for Debian 13" \
    "Kernel command line for the BC-250 (GFXOFF off, OverDrive on, TTM limits, tsc=directsync), the ACPI P-state table that gives the CPU cpufreq, the opt-in 8-core unlock, and debai-check, a read-only health check. Works with the stock Debian kernel and with debai-kernel."

# --- umr ------------------------------------------------------------------------
log "umr $UMR_TAG"
git clone -q --branch "$UMR_TAG" --depth 1 "$UMR_URL" "$B/umr-src"
[ "$(git -C "$B/umr-src" rev-parse HEAD)" = "$UMR_COMMIT" ] || die "umr $UMR_TAG is not commit $UMR_COMMIT"
cmake -S "$B/umr-src" -B "$B/umr-build" -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr \
    -DUMR_NO_GUI=ON -DUMR_NO_SERVER=ON -DUMR_NO_LLVM=ON >/dev/null
cmake --build "$B/umr-build" -j"$(nproc)" >/dev/null
d=$(tree umr)
DESTDIR="$d" cmake --install "$B/umr-build" >/dev/null
[ -f "$d/usr/share/umr/database/cyan_skillfish.asic" ] || die "umr: no cyan_skillfish.asic in the database"
find "$d/usr/bin" -type f -exec strip --strip-unneeded {} +
rm -rf "$d/usr/include" "$d/usr/lib"/*/pkgconfig "$d/usr/lib/pkgconfig" 2>/dev/null || true
find "$d" -name '*.a' -delete
install -d "$d/usr/share/doc/umr"
{ echo "umr $UMR_TAG (commit $UMR_COMMIT) from $UMR_URL, built for debAI-bc-250."; echo "License: MIT"; echo
  cat "$B/umr-src/LICENSE" 2>/dev/null || true; } > "$d/usr/share/doc/umr/copyright"
finish umr "$UMR_TAG-1debai1" amd64 "$(shlibs $(find "$d/usr/bin" -type f))" "" "" \
    "AMD GPU user mode register debugger" \
    "umr reads and writes AMD GPU registers. Built without GUI, server and LLVM. debai-bc250-tuning uses it to turn on the BC-250's 40 compute units. Not in Debian, hence this build."

# --- debai-bc250-tuning ---------------------------------------------------------
d=$(tree debai-bc250-tuning)
for f in skillfish-tuner-helper skillfish-cu skillfish-hud-val; do ins 0755 "$SRC/tuning/$f" "$d/usr/bin/$f"; done
ins 0755 "$SRC/tuning/cyan-skillfish-governor/cyan-skillfish-governor" "$d/usr/bin/cyan-skillfish-governor"
ins 0755 "$SRC/tuning/debai-governor-config" "$d/usr/libexec/debai-250/governor-config"
ins 0644 "$SRC/tuning/cyan-skillfish-governor/config.toml"              "$d/usr/share/debai-250/governor/config.toml"
ins 0644 "$SRC/tuning/cyan-skillfish-governor/config-stock-kernel.toml" "$d/usr/share/debai-250/governor/config-stock-kernel.toml"
for u in bc250-smu-oc skillfish-cu cyan-skillfish-governor; do
    ins 0644 "$SRC/tuning/systemd/$u.service" "$d/usr/lib/systemd/system/$u.service"
done
ins 0644 "$SRC/tuning/systemd/cyan-skillfish-governor.service.d/after-oc.conf" \
         "$d/usr/lib/systemd/system/cyan-skillfish-governor.service.d/after-oc.conf"
ins 0644 "$SRC/tuning/udev-and-modules/skillfish-nct6686.modprobe.conf"     "$d/usr/lib/modprobe.d/skillfish-nct6686.conf"
ins 0644 "$SRC/tuning/udev-and-modules/skillfish-nct6686.modules-load.conf" "$d/usr/lib/modules-load.d/skillfish-nct6686.conf"
ins 0644 "$SRC/tuning/os.skillfish.tuner.policy" "$d/usr/share/polkit-1/actions/os.skillfish.tuner.policy"
ins 0644 "$SRC/tuning/README.md" "$d/usr/share/doc/debai-bc250-tuning/README.md"
log "bc250_smu_oc $SMUOC_COMMIT"
git init -q "$B/smuoc" && git -C "$B/smuoc" fetch -q --depth 1 "$SMUOC_URL" "$SMUOC_COMMIT" \
    && git -C "$B/smuoc" checkout -q FETCH_HEAD
for f in bc250_apply.py bc250_detect.py bc250_limits.py stress_helper.py; do
    ins 0755 "$B/smuoc/$f" "$d/usr/lib/bc250-smu-oc/$f"
done
for f in "$B"/smuoc/bc250_smu/*.py; do ins 0644 "$f" "$d/usr/lib/bc250-smu-oc/bc250_smu/${f##*/}"; done
cat > "$d/usr/share/doc/debai-bc250-tuning/copyright" <<EOF
debAI-bc-250 ($HOMEPAGE), GPL-3.0, see /usr/share/common-licenses/GPL-3.
Parts come from SkillFishOS (https://github.com/MTSistemi/SkillFishOS, GPL-3.0).

/usr/lib/bc250-smu-oc: bc250_smu_oc by bc250-collective, commit $SMUOC_COMMIT,
$SMUOC_URL
$(cat "$B/smuoc/LICENSE")

/usr/bin/cyan-skillfish-governor: prebuilt binary as shipped by SkillFishOS.
EOF
finish debai-bc250-tuning "$VERSION" amd64 \
    "debai-bc250-base (= $VERSION), umr (>= 1.0.11), python3, polkitd, pkexec, kmod, $(shlibs "$d/usr/bin/cyan-skillfish-governor")" \
    "" "vkpeak" \
    "AMD BC-250 tuning: 40 CU, GPU governor, CPU overclock, fans" \
    "skillfish-cu turns on all 40 compute units at boot (through umr); cyan-skillfish-governor drives the GPU clock and voltage by load, with a curve picked for the running kernel (1000-2000 MHz stock, 350-2230 MHz debai-kernel); bc250-smu-oc applies a CPU overclock (installed, off until you enable it); the nct6683 module for fan control; skillfish-tuner-helper, the privileged backend of the web panel."

# --- debai-bc250-webui ----------------------------------------------------------
d=$(tree debai-bc250-webui)
ins 0755 "$SRC/webui/skillfish-tunerd" "$d/usr/bin/skillfish-tunerd"
ins 0644 "$SRC/webui/tuner.html" "$d/usr/share/skillfish/tunerd/tuner.html"
ins 0644 "$SRC/webui/systemd/skillfish-tunerd.service" "$d/usr/lib/systemd/system/skillfish-tunerd.service"
ins 0644 "$SRC/webui/README.md" "$d/usr/share/doc/debai-bc250-webui/README.md"
finish debai-bc250-webui "$VERSION" all \
    "debai-bc250-tuning (= $VERSION), python3, openssl, libpam0g" "" "" \
    "AMD BC-250 tuner web panel" \
    "A browser panel (https, port 8443, Linux login) for the BC-250: compute units, GPU governor mode and curve, CPU overclock, fans, sensors."

# --- debai-bc250-network --------------------------------------------------------
d=$(tree debai-bc250-network)
ins 0755 "$SRC/network/enable-wol.sh" "$d/usr/bin/skillfish-enable-wol"
ins 0644 "$SRC/network/systemd/skillfish-wol.service" "$d/usr/lib/systemd/system/skillfish-wol.service"
ins 0644 "$SRC/network/udev/70-skillfish-wol.rules" "$d/usr/lib/udev/rules.d/70-skillfish-wol.rules"
ins 0644 "$SRC/network/README.md" "$d/usr/share/doc/debai-bc250-network/README.md"
finish debai-bc250-network "$VERSION" all "ethtool" "" "" \
    "Wake-on-LAN for the BC-250" \
    "Turns Wake-on-LAN (magic packet) on for the wired network card at boot and whenever the card appears. The BIOS has to allow it too."

# --- metapackages ---------------------------------------------------------------
tree debai-kernel >/dev/null
finish debai-kernel "$KERNEL_PKGVER" amd64 \
    "linux-image-$KERNEL_REL (= $KERNEL_PKGVER), linux-headers-$KERNEL_REL (= $KERNEL_PKGVER)" "" "" \
    "Linux 7.3.4 with the AMD BC-250 patches" \
    "Vanilla Linux 7.3.4, the 49 BC-250 patches from SkillFishOS and Debian's own 7.3.4 config. Gives the GPU its 350-2230 MHz range, the SMU interface of the V/F governor, the TSC fix (tsc=directsync) and the gfx1013 fixes. The stock Debian kernel stays installed as the fallback in GRUB. Not yet tested on a BC-250."

tree debai-bc250 >/dev/null
finish debai-bc250 "$VERSION" all \
    "debai-bc250-base (= $VERSION), debai-bc250-tuning (= $VERSION)" "debai-bc250-webui" \
    "debai-kernel, debai-bc250-network" \
    "AMD BC-250 on Debian 13: everything" \
    "Installs the BC-250 setup: base (kernel parameters, ACPI, 8-core unlock, Mesa >= 25.1), tuning (40 CU, GPU governor, fans) and the web panel. The patched kernel is separate: apt install debai-kernel."

ls -la /out
