# debai-250 tuning stack — CU / SMU / GPU governor / fan control

Everything needed to set Compute Units, CPU clock/voltage, GPU safe-point
governor mode, and fan curve on a bare-Debian BC-250 box, extracted from
SkillFishOS and with its wiring bugs fixed. Packaged as `debai-bc250-tuning`
(`../packaging/build.sh`); works on the stock kernel and on `debai-kernel`.

## What's here and how it fits together

- **`bc250_smu_oc`** — CPU overclock/undervolt engine (talks to the SMU
  mailbox), [bc250-collective/bc250_smu_oc](https://github.com/bc250-collective/bc250_smu_oc)
  at a pinned commit, fetched by `../packaging/build.sh` into
  `/usr/lib/bc250-smu-oc/` together with its `bc250_smu` package, so plain
  `python3` imports it: no venv, no pip at install time. The original repo's
  unit called `python3` without `bc250_smu` installed anywhere
  (`ModuleNotFoundError`), and the helper and the unit disagreed on the path;
  both now use `/usr/lib/bc250-smu-oc`. The service is installed **disabled**.
- **`debai-governor-config`** — `ExecStartPre` of the governor: picks
  `config-stock-kernel.toml` (1000-2000 MHz) or `config.toml` (350-2230 MHz)
  for the running kernel, and only while the config is one of those two
  files unchanged.
- **`skillfish-tuner-helper`** — the privileged daemon everything else talks
  to (CPU OC, GPU governor mode, fan curve, CU rows, benchmarks). Started via
  polkit (see `os.skillfish.tuner.policy`), reads one JSON command per stdin
  line. This is what `webui/skillfish-tunerd` (the browser panel) shells out
  to as well.
- **`skillfish-cu`** — bash script that actually flips Compute Units at
  runtime via raw register writes, using AMD's `umr` tool. **`umr` is not
  vendored or built by this repo** — see `umr/README.md`, required before any
  CU action works.
- **`cyan-skillfish-governor/`** — prebuilt binary (vendored as-is, already
  compiled x86-64 ELF) + default `config.toml`: the GPU safe-point governor
  that ramps clock/voltage under load. `skillfish-tuner-helper` rewrites this
  TOML directly for Balanced/Performance mode and preset switching.
- **`skillfish-hud-val`** — sensor readout (temps) used by the fan-curve
  auto mode; not otherwise required.
- **`vkpeak/`** — optional, only used by the CU health-test and benchmark
  actions. Not vendored; see its own README for a build recipe. Everything
  else works fine without it (the helper degrades gracefully).
- **`udev-and-modules/`** — forces the mainline `nct6683` driver to bind the
  BC-250's NCT6686 SuperIO chip (`force=1`), which is what exposes fan
  RPM/PWM control at all.
- **`os.skillfish.tuner.policy`** — polkit action allowing local users to run
  `skillfish-tuner-helper` as root without a password prompt. This is a
  deliberate personal-box trust model (from the original repo) — don't put
  this box on a network you don't fully trust.

## Not resolved here

- **`umr`** — hard requirement for CU control, not in Debian: the `umr`
  package, built by `../packaging/build.sh` from the pinned 1.0.11 tag.
- **`vkpeak`** — optional, for benchmarks/CU health-test only. See
  `vkpeak/README.md`.
- **`bc250memcfg`** (VRAM/UMA resize) — referenced by `skillfish-tuner-helper`
  at `/root/bc250_memcfg/bc250memcfg`, but this tool doesn't exist anywhere in
  the original SkillFishOS repo either — nowhere to source it from was found.
  The set-vram action will just fail gracefully (`{"ok": false}`) until you
  track this down yourself.

## Install

`sudo apt install debai-bc250` (or `debai-bc250-tuning`), then reboot: the
reboot applies the kernel parameters from `debai-bc250-base` (OverDrive on,
without which the governor cannot set a clock) and loads `nct6683 force=1`
for the fans. See `../docs/INSTALL.en.md`.
