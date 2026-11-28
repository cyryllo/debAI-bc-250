# BC-250 kernel patches (from SkillFishOS)

A verbatim copy of `kernel-build/userpatches-350/` from
[MTSistemi/SkillFishOS](https://github.com/MTSistemi/SkillFishOS) at commit
[`fafa656`](https://github.com/MTSistemi/SkillFishOS/tree/fafa656a9e1a8da001a73d1fa7f3bc46d1301a76/kernel-build/userpatches-350)
(2026-11-21). Not modified here: authorship and sign-offs are in each file.
Kernel patches, GPL-2.0 like the kernel.

All 49 apply to vanilla Linux 7.3.4 in file-name order with no fuzz
(`patch -p1 -F0`), which is what `../build.sh` does.

| Range | Source |
|---|---|
| 0100-0126 | Project Ariel (cachenetics): SMU/PMFW messages, forced GFX clock, telemetry, CU unlock without RLC_PG, gfx1013 GFXOFF off, 8-core telemetry |
| 0130-0131 | DryhoppedIPA: compute-queue pair |
| 0132 | MastaG/linux-cachyos-bc250 0029, ported: per-shader-array WGP mask (40 CU for KFD) |
| 0200-0212, 0299 | SkillFishOS: rdseed quiet, rtw89 -O2, amdgpu fixes, `tsc=directsync` series, sched_ext BTF, SCLK min 350 |
| 0300 | SkillFishOS: `gpu_busy_percent` for gfx1013 |
| 0310-0313 | SkillFishOS: ccp/PSP fixes, display HPD fix (0313 is upstream in 7.4: drop it there) |

What each patch does, with measurements:
[kernel-build/README.md upstream](https://github.com/MTSistemi/SkillFishOS/blob/fafa656a9e1a8da001a73d1fa7f3bc46d1301a76/kernel-build/README.md).

To update: copy the new set from upstream, keep the file names, rerun
`../build.sh prepare` — it stops on the first patch that does not apply.
