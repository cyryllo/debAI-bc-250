# debai-250

*[Wersja polska: README.pl.md](README.pl.md)*

A minimal, standalone build for running the AMD BC-250 tuning stack on
**plain Debian 13**, without the rest of SkillFishOS's ISO/desktop pipeline.
The pieces:

0. **`base/`** — start here. Debian 13 with its **stock kernel**: Mesa from
   trixie-backports (and nothing else from there), the amdgpu parameters the
   BC-250 needs, the ACPI P-state table for cpufreq, the 8-core unlock,
   a `umr` build script for the 40 CU, and `debai-check`. See
   `base/README.md` for what this gets you and what it cannot.
1. **`kernel/`** — step two: vanilla Linux 7.3.4 + SkillFishOS's 49 BC-250
   patches (`kernel/patches/`, from their `kernel-build/userpatches-350`) + Debian's own 7.3.4 config,
   built as `.deb` in a `debian:trixie` container; `uname -r` = `7.3.4-debai`.
   The stock kernel stays in GRUB as the fallback.
2. **`tuning/`** — the CU/SMU/GPU-governor/fan control stack
   (`skillfish-tuner-helper` + `bc250_smu_oc` + `skillfish-cu` +
   `cyan-skillfish-governor`), extracted with several real wiring bugs fixed
   (see `tuning/README.md`) — the original had three different,
   mutually-inconsistent install paths for the same component, and a missing
   Python dependency that would have made the CPU-OC systemd service crash
   on start.
3. **`webui/`** — a browser-based control panel (`skillfish-tunerd`), a
   trimmed fork of SkillFishOS's web dashboard keeping only the tuner module,
   with a login screen added (the original tuner page had none — it relied
   entirely on a bigger SPA shell we're not using here), plus a small
   Wake-on-LAN status/toggle panel.
4. **`network/`** — persistent Wake-on-LAN: a systemd unit + udev rule that
   keep the primary NIC's magic-packet wake enabled across reboots (plain
   `ethtool -s wol g` alone doesn't survive a reboot). Generic — not
   BC-250-specific like the other three pieces.

Hardware assumption for `kernel/` and `tuning/`: an AMD BC-250 board. None of
that targets generic hardware — the kernel patches, SMU mailbox commands, and
CU/WGP register writes are all BC-250-specific. `webui/` and `network/` have
no such assumption baked in.

## Install order

On the stock Debian kernel (recommended first):

```sh
cd base   && sudo ./install.sh      # add --enable-8core for 8c/16t; then reboot
sudo ./build-umr.sh                 # needed for 40 CU
cd ../tuning && sudo ./install.sh   # governor, CU, CPU OC, fans; then reboot
sudo debai-check                    # where the machine stands
cd ../webui  && sudo ./install.sh   # optional
cd ../network && sudo ./install.sh  # optional
```

`kernel/` is step two: `kernel/build.sh` on any machine with docker, then
`sudo kernel/install.sh out/` on the board. Not yet booted on a BC-250 —
start on the stock kernel.

See each directory's own `README.md` for details, external dependencies not
resolved here (`umr`, optionally `vkpeak`, and an unresolved `bc250memcfg`
reference for VRAM resize), and verification steps.

Headless by default — the web panel is meant to be opened from another
device on the LAN, not on the box itself. See `docs/kde-optional.md` if you
want a local desktop later; it's not needed for anything else here.

## What's deliberately not carried over from SkillFishOS

- The ISO/live-build pipeline, first-run wizards, native Qt apps, app store,
  AI/Ollama stack, remote desktop/terminal, ZeroTier, and auto-rules — none
  of it is needed for "just the kernel and the tuner," and keeping it out
  keeps this directory small and easy to reason about. (Wake-on-LAN *is*
  carried over, in `network/` — see above.)
- The GitHub-release kernel distribution mechanism — irrelevant for a single
  personal box; build once, install the `.deb` directly.
- The passwordless polkit trust model for `skillfish-tuner-helper` **is**
  carried over as-is — this remains a personal-box design, not something to
  put on a network you don't fully trust.
