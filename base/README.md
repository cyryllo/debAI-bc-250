# debai-250 base: BC-250 on Debian 13 with the stock kernel

Step one of debai-250: a stable Debian 13 system with as much of the BC-250
tuning as works **without a custom kernel**. Only two things move faster than
Debian stable: Mesa, from trixie-backports, and nothing else from there.

Packaged as `debai-bc250-base` (built by `../packaging/build.sh`). Install
it from the apt repository, see `../docs/INSTALL.en.md`:

```sh
sudo apt install debai-bc250      # base + tuning + web panel
sudo reboot
sudo debai-check
```

## What it installs

| Piece | Where | Why |
|---|---|---|
| Mesa 26.1.x from trixie-backports | `../packaging/apt/` (package `debai-archive`) -> `/etc/apt/...` | trixie's Mesa 25.0.7 predates RADV support for the BC-250 (25.1). The pin covers `src:mesa` only. |
| amdgpu parameters | `grub/90-debai-bc250.cfg` -> `/etc/default/grub.d/` | GFXOFF off (the GPU can hang waking from it), OverDrive on (the governor needs `pp_od_clk_voltage`), TTM sized for shared VRAM, `split_lock_detect=off`. Appends only; your own values win. |
| ACPI P-states | `acpi/`, `bin/debai-acpi-pstates` | The firmware has no `_PSS`, so no cpufreq: cores idle near 1400 MHz instead of 800. Needs Secure Boot off. |
| 8-core unlock | `bin/skillfish-core-unlock`, `systemd/` | SkillFishOS's script, unchanged: SMU message 0x98 sets the core mask 0x77 -> 0xFF, then one warm reboot. Opt-in: `touch /etc/skillfish/core-unlock.abilitato`. |
| `umr` 1.0.11 | package `umr` (`../packaging/build.sh`) | `skillfish-cu` writes the WGP masks through it. Not packaged in Debian. |
| `debai-check` | `bin/` | Read-only report of everything above. |

## What you get on the stock kernel, and what you don't

Numbers are SkillFishOS's own measurements on its dev board
([docs/OPTIMIZATIONS.md](https://github.com/MTSistemi/SkillFishOS/blob/fafa656a9e1a8da001a73d1fa7f3bc46d1301a76/docs/OPTIMIZATIONS.md), [kernel-build/README.md](https://github.com/MTSistemi/SkillFishOS/blob/fafa656a9e1a8da001a73d1fa7f3bc46d1301a76/kernel-build/README.md), the governor README),
not ours: nothing here has been run on a BC-250 yet.

**You get:**

- **8 cores / 16 threads.** +20% multi-thread (xz 6.41 -> 5.11 s, CPU
  llama.cpp 34.0 -> 40.8 tok/s). Price: one automatic reboot after every cold
  power-on.
- **CPU overclock** via `bc250_smu_oc` (in `tuning/`), up to the 4000 MHz the
  author verified with 8 cores.
- **cpufreq**: idle cores at 800 MHz, which frees thermal budget.
- **40 CU for Vulkan/games**: 24 -> 40 CU, the largest single gain
  (vkpeak 6868 -> 11329 GFLOPS on the patched kernel at ~2200 MHz; expect
  roughly 10300 here, the same CUs at a 2000 MHz ceiling. That is an
  estimate.)
- **A working GPU governor**, `cyan-skillfish-governor`, the "stock" governor
  SkillFishOS compares its own against.

**You don't get:**

- **SkillFishOS's V/F governor**: it forces the clock through a debugfs node
  that only the patched kernel has. Measured against the governor you do get:
  **+4.5% cold, +11% warm** in Black Myth Wukong. The gap grows with heat,
  because the firmware sheds clock as the board warms and forcing does not.
- **350 MHz idle and the 2200 MHz ceiling.** The stock kernel accepts
  1000-2000 MHz only. The ceiling costs less than it looks: with this
  governor the firmware's power budget already held requests for 2200 at
  1957-2055 MHz under load. The floor costs idle power and heat (not
  measured).
- **40 CU for ROCm**: KFD counts CUs once at init and keeps 24 without
  patch 0132. Vulkan is unaffected.
- **The TSC fix** (`tsc=directsync`, patch 0205). Without it the author saw
  the clock jump on this board. `debai-check` tells you if the kernel fell
  back from TSC.
- **Correct GPU readouts**: with 8 cores the GPU clock reads wrong (patch
  0006), and overlays show 655% GPU load (patch 0300). Cosmetic, but
  MangoHud will lie to you.
- **The compute-queue work** (patches 0130-0131 plus a patched Mesa):
  +4.2% in Cyberpunk from the Mesa half. Debian's Mesa does not have it.
- The amdgpu robustness patches (IH overflow, CSIB, soft recovery): no
  measured FPS effect, they matter for hangs and resets.

The patched kernel (step two, `../kernel/`) recovers everything in the second
list except the compute-queue Mesa half. trixie-backports ships 7.3.4, the
exact version SkillFishOS's `userpatches-350` is written for.

## Never

- **IOMMU on.** Broken on the BC-250. Off in the BIOS by default;
  `debai-check` warns if it is active.
- Kernels 6.15.0-6.15.6 and 6.17.8-6.17.10 (bad for this board per
  SkillFishOS). Debian 13's 6.12 is not affected.
