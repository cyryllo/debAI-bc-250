#!/usr/bin/env bash
# Install the debai kernel built by build.sh, on the BC-250.
#
#   sudo ./install.sh /path/to/out        # the folder with the .debs
#
# Installs linux-image and linux-headers only. Leaves out:
#   linux-libc-dev  - would replace Debian's userspace kernel headers with ours
#                     and break apt's view of the toolchain; nothing needs it.
#   linux-image-*-dbg - debug symbols, ~1 GB, only for crash analysis.
# The stock Debian kernel (linux-image-amd64, 6.12) stays installed and stays
# in the GRUB menu ("Advanced options") as the fallback.
set -euo pipefail

KREL=7.3.4-debai
DIR="${1:?usage: sudo $0 <folder with the .deb files>}"
[ "$(id -u)" -eq 0 ] || { echo "run as root (sudo)" >&2; exit 1; }

img=$(ls "$DIR"/linux-image-"$KREL"_*.deb 2>/dev/null | head -1)
hdr=$(ls "$DIR"/linux-headers-"$KREL"_*.deb 2>/dev/null | head -1)
[ -n "$img" ] && [ -n "$hdr" ] || { echo "no linux-image/linux-headers-$KREL in $DIR" >&2; exit 1; }

if ! grep -qi 'AMD BC-250' /proc/cpuinfo; then
    echo "!! this is not a BC-250. The kernel boots on any x86-64, but the patches"
    echo "   are for this board. Ctrl+C to stop, Enter to go on."; read -r _
fi

dpkg-query -W -f '${Status}' linux-image-amd64 2>/dev/null | grep -q 'install ok installed' \
    || echo "!! linux-image-amd64 (stock kernel) is not installed: there will be no fallback in GRUB"

# DKMS modules (e.g. nct6687) are rebuilt for the new kernel by the dkms hook
# during this install; that needs the headers, which is why both go in at once.
apt-get install -y "$img" "$hdr"
apt-mark hold "linux-image-$KREL" "linux-headers-$KREL"

# grub.d/90-debai-bc250.cfg (base/) already adds tsc=directsync.
grep -q 'tsc=directsync' /etc/default/grub.d/90-debai-bc250.cfg 2>/dev/null \
    || echo "!! /etc/default/grub.d/90-debai-bc250.cfg missing or old: run base/install.sh again"
update-grub

echo
echo "Installed $KREL (held). GRUB boots it by default; the stock kernel is under"
echo "'Advanced options for Debian GNU/Linux'. After the reboot: uname -r && sudo debai-check"
