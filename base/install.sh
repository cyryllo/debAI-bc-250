#!/usr/bin/env bash
# debai-250 base: a BC-250 on Debian 13 with the STOCK Debian kernel.
#
#   sudo ./install.sh [--enable-8core] [--no-acpi] [--force]
#
# What it does, in order:
#   1. Mesa from trixie-backports (and only Mesa: see apt/90-debai-mesa.pref)
#   2. amdgpu/kernel parameters in /etc/default/grub.d/90-debai-bc250.cfg
#   3. the ACPI P-state table, so the CPU gets cpufreq (skip: --no-acpi)
#   4. the 8-core unlock service; it only runs if you pass --enable-8core
#   5. debai-check, to see where the machine stands after the reboot
#
# Then: reboot, sudo ./build-umr.sh, sudo ../tuning/install.sh, reboot.
#
# Safe to run again: every step overwrites its own files and nothing else.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENABLE_8CORE=0 ACPI=1 FORCE=0
for a in "$@"; do
  case "$a" in
    --enable-8core) ENABLE_8CORE=1 ;;
    --no-acpi)      ACPI=0 ;;
    --force)        FORCE=1 ;;
    -h|--help)      sed -n '2,16p' "$0"; exit 0 ;;
    *) echo "unknown option: $a" >&2; exit 2 ;;
  esac
done

[ "$(id -u)" -eq 0 ] || { echo "Run as root: sudo $0 $*" >&2; exit 1; }

. /etc/os-release
if [ "${VERSION_CODENAME:-}" != trixie ]; then
  echo "This is for Debian 13 (trixie); found: ${PRETTY_NAME:-unknown}." >&2
  echo "The apt pinning below names trixie-backports and would be wrong elsewhere." >&2
  exit 1
fi
if ! grep -qi 'AMD BC-250' /proc/cpuinfo && [ "$FORCE" = 0 ]; then
  echo "This machine is not an AMD BC-250. Everything here is BC-250 specific;" >&2
  echo "use --force only to test the installer itself." >&2
  exit 1
fi

echo "==> 1/5 Mesa from trixie-backports"
install -m 0644 "$HERE/apt/debian-backports.sources" /etc/apt/sources.list.d/debai-backports.sources
install -m 0644 "$HERE/apt/90-debai-mesa.pref"       /etc/apt/preferences.d/90-debai-mesa
apt-get update
# -t trixie-backports for this one command so any dependency Mesa needs from
# backports comes along; the pin file keeps Mesa updating from there afterwards.
apt-get install -y -t trixie-backports \
  mesa-vulkan-drivers libgl1-mesa-dri libglx-mesa0 libegl-mesa0 libgbm1 mesa-va-drivers
apt-get install -y vulkan-tools cpio python3 mokutil
if ! apt-get install -y firmware-amd-graphics; then
  echo "WARNING: firmware-amd-graphics did not install. Enable the non-free-firmware" >&2
  echo "         component in your apt sources: amdgpu cannot start without it." >&2
fi

echo "==> 2/5 Kernel parameters"
install -d /etc/default/grub.d
install -m 0644 "$HERE/grub/90-debai-bc250.cfg" /etc/default/grub.d/90-debai-bc250.cfg

echo "==> 3/5 Tools and ACPI tables"
install -m 0755 "$HERE/bin/skillfish-is-bc250"    /usr/local/bin/skillfish-is-bc250
install -m 0755 "$HERE/bin/skillfish-core-unlock" /usr/local/bin/skillfish-core-unlock
install -m 0755 "$HERE/bin/debai-acpi-pstates"    /usr/local/bin/debai-acpi-pstates
install -m 0755 "$HERE/bin/debai-check"           /usr/local/bin/debai-check
install -d /usr/local/share/debai-250/acpi
install -m 0644 "$HERE"/acpi/* /usr/local/share/debai-250/acpi/

if [ "$ACPI" = 1 ]; then
  # Under Secure Boot the kernel is locked down and ignores ACPI tables passed
  # as an initrd: writing it would do nothing and look like it worked.
  if mokutil --sb-state 2>/dev/null | grep -qi 'SecureBoot enabled'; then
    echo "Secure Boot is on: the ACPI table would be ignored, skipping it." >&2
    echo "Turn Secure Boot off and run: sudo debai-acpi-pstates enable" >&2
  else
    if [ "$FORCE" = 1 ]; then debai-acpi-pstates enable --force
    else debai-acpi-pstates enable; fi
  fi
fi
update-grub

echo "==> 4/5 8-core unlock service"
install -m 0644 "$HERE/systemd/skillfish-core-unlock.service" /etc/systemd/system/skillfish-core-unlock.service
systemctl daemon-reload
systemctl enable skillfish-core-unlock.service
install -d /etc/skillfish
if [ "$ENABLE_8CORE" = 1 ]; then
  touch /etc/skillfish/core-unlock.abilitato
  echo "8-core unlock ON. Costs one extra automatic reboot after every cold power-on:"
  echo "a cold start resets the core mask, the service rewrites it and warm-reboots."
else
  echo "8-core unlock installed but OFF. Turn it on with: sudo $0 --enable-8core"
  echo "(or: sudo touch /etc/skillfish/core-unlock.abilitato)"
fi

echo "==> 5/5 Done"
echo
echo "Next:"
echo "  1. reboot                      (kernel parameters, ACPI table, 8 cores)"
echo "  2. sudo $HERE/build-umr.sh     (needed for 40 CU)"
echo "  3. sudo $HERE/../tuning/install.sh"
echo "  4. reboot, then: sudo debai-check"
