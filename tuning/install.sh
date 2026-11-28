#!/usr/bin/env bash
# Install the debai-250 CU/SMU/fan/GPU tuning stack on a bare Debian 13 box.
# Run as root (sudo). See tuning/README.md for what each piece does and for
# the external dependencies (umr, vkpeak) this script does NOT build for you.
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "Run this as root: sudo ./install.sh" >&2
  exit 1
fi

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# skillfish-cu.service and the governor unit use it as ExecCondition; base/
# installs it. Without it both units would be skipped on every boot.
if [ ! -x /usr/local/bin/skillfish-is-bc250 ]; then
  echo "Run ../base/install.sh first (it installs skillfish-is-bc250 and the" >&2
  echo "kernel parameters this stack needs), reboot, then run this again." >&2
  exit 1
fi

# The clock range the running kernel accepts: 1000-2000 MHz on the stock
# Debian kernel, 350-2230 on a kernel with the freq-unlock patch. Empty when
# pp_od_clk_voltage is missing, i.e. OverDrive is off in amdgpu.ppfeaturemask.
OD_FILE=$(ls /sys/class/drm/card*/device/pp_od_clk_voltage 2>/dev/null | head -1 || true)
SCLK_MAX=""
if [ -n "$OD_FILE" ]; then
  SCLK_MAX=$(tr -d "\\000" < "$OD_FILE" | sed -n 's/^SCLK: *[0-9]*Mhz *\([0-9]*\)Mhz.*/\1/p' | head -1)
fi
if [ -z "$SCLK_MAX" ]; then
  echo "WARNING: no pp_od_clk_voltage, so the GPU governor cannot work yet." >&2
  echo "         Reboot after base/install.sh (it turns OverDrive on), then rerun." >&2
fi

echo "==> Installing packages needed by this stack"
apt-get update
apt-get install -y python3-venv python3-pip policykit-1

echo "==> Installing bc250_smu_oc into the canonical location: /opt/bc250_smu_oc"
mkdir -p /opt/bc250_smu_oc
cp "$HERE"/bc250_smu_oc/*.py /opt/bc250_smu_oc/
chmod +x /opt/bc250_smu_oc/*.py

echo "==> Creating a dedicated venv for bc250_smu_oc's bc250_smu dependency"
# WHY: the vendored bc250_apply.py/bc250_detect.py import `bc250_smu`, which is
# never installed system-wide anywhere in the original SkillFishOS repo either
# (its ISO hook uses pipx into its own venv, but the systemd unit and the
# tuner-helper both call plain `python3`, which doesn't have it — this venv
# plus the OC_PY constant in skillfish-tuner-helper fixes that mismatch).
python3 -m venv /opt/bc250_smu_oc/venv
/opt/bc250_smu_oc/venv/bin/pip install --upgrade pip
/opt/bc250_smu_oc/venv/bin/pip install "git+https://github.com/bc250-collective/bc250_smu_oc.git"

echo "==> Seeding /etc/bc250-smu-oc.conf (skip if already present)"
if [ ! -f /etc/bc250-smu-oc.conf ]; then
  cat > /etc/bc250-smu-oc.conf <<'EOF'
[overclock]
frequency = 3900
scale = -24
max_temperature = 85
EOF
fi

echo "==> Installing skillfish-tuner-helper, skillfish-cu, skillfish-hud-val"
install -m 0755 "$HERE/skillfish-tuner-helper" /usr/local/bin/skillfish-tuner-helper
install -m 0755 "$HERE/skillfish-cu" /usr/local/bin/skillfish-cu
install -m 0755 "$HERE/skillfish-hud-val" /usr/local/bin/skillfish-hud-val

echo "==> Installing cyan-skillfish-governor (prebuilt binary, vendored)"
install -m 0755 "$HERE/cyan-skillfish-governor/cyan-skillfish-governor" /usr/bin/cyan-skillfish-governor
mkdir -p /etc/cyan-skillfish-governor
GOV_SRC="$HERE/cyan-skillfish-governor/config.toml"
if [ -n "$SCLK_MAX" ] && [ "$SCLK_MAX" -le 2000 ]; then
  GOV_SRC="$HERE/cyan-skillfish-governor/config-stock-kernel.toml"
  echo "    kernel accepts up to ${SCLK_MAX} MHz: using the stock-kernel curve (1000-2000 MHz)"
fi
GOV_DST=/etc/cyan-skillfish-governor/config.toml
if [ ! -f "$GOV_DST" ]; then
  install -m 0644 "$GOV_SRC" "$GOV_DST"
elif [ -n "$SCLK_MAX" ] && [ "$SCLK_MAX" -le 2000 ] && grep -qE '^frequency *= *(350|2[1-9][0-9]{2})\b' "$GOV_DST"; then
  # An existing config with points the kernel refuses (from a patched kernel,
  # or the old default): keep a copy and replace it, or the governor fails.
  cp -a "$GOV_DST" "$GOV_DST.bak.$(date +%Y%m%d%H%M%S)"
  install -m 0644 "$GOV_SRC" "$GOV_DST"
  echo "    replaced a config with points outside 1000-2000 MHz (backup kept next to it)"
fi

echo "==> Installing systemd units"
install -m 0644 "$HERE/systemd/bc250-smu-oc.service" /etc/systemd/system/bc250-smu-oc.service
install -m 0644 "$HERE/systemd/skillfish-cu.service" /etc/systemd/system/skillfish-cu.service
install -m 0644 "$HERE/systemd/cyan-skillfish-governor.service" /etc/systemd/system/cyan-skillfish-governor.service
mkdir -p /etc/systemd/system/cyan-skillfish-governor.service.d
install -m 0644 "$HERE/systemd/cyan-skillfish-governor.service.d/after-oc.conf" \
  /etc/systemd/system/cyan-skillfish-governor.service.d/after-oc.conf

echo "==> Installing fan/sensor module load config (nct6683, force=1)"
install -m 0644 "$HERE/udev-and-modules/skillfish-nct6686.modprobe.conf" /etc/modprobe.d/skillfish-nct6686.conf
install -m 0644 "$HERE/udev-and-modules/skillfish-nct6686.modules-load.conf" /etc/modules-load.d/skillfish-nct6686.conf

echo "==> Installing polkit policy (passwordless local exec of skillfish-tuner-helper)"
install -m 0644 "$HERE/os.skillfish.tuner.policy" /usr/share/polkit-1/actions/os.skillfish.tuner.policy

echo "==> Enabling services"
systemctl daemon-reload
systemctl enable --now bc250-smu-oc.service
systemctl enable --now skillfish-cu.service
systemctl enable --now cyan-skillfish-governor.service

echo
echo "Done. Still needed before everything works:"
[ -x /usr/local/bin/umr ] || echo "  - umr (required for 40 CU): sudo ../base/build-umr.sh, then: sudo systemctl restart skillfish-cu"
echo "  - vkpeak (optional, CU health-test + benchmarks only) — see tuning/vkpeak/README.md"
echo "  - bc250memcfg (optional, VRAM/UMA resize action only) — not sourced anywhere,"
echo "    see the MEMCFG comment at the top of skillfish-tuner-helper"
echo "  - load the fan module now (or reboot): modprobe nct6683 force=1"
