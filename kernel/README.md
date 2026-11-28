# debai-250 kernel: Debian's 7.3.4 + the BC-250 patches

Step two of debai-250 (see `../docs/STATUS.pl.md`). The kernel is:

- **vanilla Linux 7.3.4** from kernel.org (signature and checksum checked),
- **the SkillFishOS author's 49 patches** in `patches/` (a verbatim copy of
  their `kernel-build/userpatches-350/`, see `patches/README.md`): they all apply to vanilla 7.3.4 with no fuzz, linux-tkg
  is not needed,
- **Debian's own config** for 7.3.4 (`linux-base-7.3.4+deb13-amd64` from
  trixie-backports, `7.3.4-1~bpo13+1`) plus the few lines in
  `debai-bc250.config`,
- packaged with `make bindeb-pkg`, in a `debian:trixie` container with the
  toolchain Debian used (gcc 14.2, pahole 1.30, rustc 1.85.1), so DKMS modules
  built on the board match the kernel.

`uname -r` is `7.3.4-debai`.

## What it is not

Not the SkillFishOS kernel: no BORE, no `-O3`, no `-march=znver2`, HZ 250, no
linux-tkg extras. Those are tuning, the patches are the fixes. The CPU target
stays generic x86-64, so the same kernel also boots in QEMU on the build
machine.

What vanilla loses from Debian's config (options that only exist with
Debian's own patches, listed in `out/config-vs-debian.diff` after a build):
binder as a module, lockdown under Secure Boot, `perf_event_paranoid=3`,
the Intel iGPU IOMMU default, x32 off by default. None matters on a BC-250.

## Build (on any Debian/Ubuntu with docker)

```
kernel/build.sh            # ~40 GB in ~/debai-250-kernel-build
kernel/build.sh prepare    # download, patch, configure only
```

`WORK=/elsewhere` moves the work dir. Every run starts from a fresh tree.
Output in `$WORK/out/`: the `.deb` files, `build.log`, the final config and
the diff against Debian's.

## Install (on the BC-250)

From the apt repository: `sudo apt install debai-kernel` (a metapackage that
pulls `linux-image-7.3.4-debai` and `linux-headers-7.3.4-debai`). Not
`linux-libc-dev` (it would replace Debian's) and not the `-dbg` package:
`../apt-repo/publish.sh` leaves both out of the repository. The stock 6.12
stays under "Advanced options" in GRUB as the fallback.

The command line comes from `base/grub/90-debai-bc250.cfg`, which also adds
`tsc=directsync` (patch 0205; the stock kernel ignores it).

## Kernel parameters the patches add (all off unless set)

| Parameter | Patch | What |
|---|---|---|
| `amdgpu.bc250_cc_wgp_mask=0x1f,0x1f,0x1f,0x1f` | 0132 | 40 CU visible to KFD/ROCm too |
| `amdgpu.bc250_cc_write_mode=` | 0114 | CU unlock in the driver |
| `amdgpu.bc250_skip_sdma0`, `bc250_flush_by_runlist`, `bc250_early_sdma_trap`, `bc250_sdma_fw`, `bc250_fault_probe` | 0115-0124 | compute/KFD workarounds |
| `amdgpu.cs_eight_core_map` | 0125 | telemetry layout with 8 cores |
| `tsc=directsync` | 0205 | TSC sync without IA32_TSC_ADJUST |

What each patch does: [SkillFishOS kernel-build/README.md](https://github.com/MTSistemi/SkillFishOS/blob/fafa656a9e1a8da001a73d1fa7f3bc46d1301a76/kernel-build/README.md).
