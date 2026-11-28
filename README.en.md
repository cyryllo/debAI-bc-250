# debAI-bc-250

*[Wersja polska](README.md)*

**AMD BC-250 on stable Debian 13 (trixie)**: the fixes that turn this board
into a usable computer (40 CU, 8 CPU cores, GPU governor, cpufreq) as plain
`.deb` packages from a single apt repository.

Install a clean Debian, add the repository with one package, `apt install`.
Updates come with `apt upgrade`, like everything else.

> **Status: test release (0.1.0).** Packages and kernel are built and tested
> in a clean Debian 13 container (install, dependencies, removal), and the
> kernel boots in a virtual machine. **Nothing has run on a real BC-250
> yet.** Details (Polish): [docs/STATUS.pl.md](docs/STATUS.pl.md).

## What you get

| | Stock Debian kernel 6.12 | + `debai-kernel` (7.3.4-debai) |
|---|---|---|
| RADV / Vulkan (Mesa ≥ 25.1 from backports) | ✅ | ✅ |
| 40 CU instead of 24 | ✅ (Vulkan) | ✅ (ROCm too, with a parameter) |
| 8 cores / 16 threads (opt-in) | ✅ | ✅ |
| CPU cpufreq (ACPI table) | ✅ | ✅ |
| GPU governor | 1000–2000 MHz | 350–2230 MHz |
| TSC fix (`tsc=directsync`) | ❌ | ✅ |
| gfx1013 fixes (GFXOFF, KFD, SDMA…) | parameter only | ✅ in code |
| Web panel, fans, CPU overclock | ✅ | ✅ |

The 7.3.4-debai kernel is vanilla Linux 7.3.4, the 49 BC-250 patches from
SkillFishOS and Debian's own kernel config. The stock kernel stays in GRUB as
the fallback.

## Install

**Full guide from scratch, with BIOS and Debian installer settings:
[docs/INSTALL.en.md](docs/INSTALL.en.md).**

In short, on a fresh Debian 13:

```sh
wget https://github.com/cyryllo/debAI-bc-250/releases/download/apt/debai-archive.deb
sudo apt install ./debai-archive.deb
sudo apt update
sudo apt install debai-bc250          # base + tuning + web panel
sudo apt install debai-kernel         # optional: the kernel with the BC-250 patches
sudo reboot
sudo debai-check                      # what works and what does not
```

## Tools

How to use `debai-check`, the web panel, CU switching, 8 cores, the governor,
CPU overclock and the rest: **[docs/TOOLS.en.md](docs/TOOLS.en.md)**.

![Web panel: CPU and GPU](docs/img/webui-cpu-en.png)
![](docs/img/webui-gpu-en.png)

*The web panel (screenshot from a test computer, not a BC-250).*

## Packages

| Package | What it does |
|---|---|
| `debai-archive` | adds this repository, trixie-backports and the Mesa-from-backports pin |
| `debai-bc250` | metapackage: `-base` + `-tuning` (+ `-webui` recommended) |
| `debai-bc250-base` | kernel parameters, ACPI table (cpufreq), 8 cores (opt-in), `debai-check`, Mesa ≥ 25.1 |
| `debai-bc250-tuning` | 40 CU (`skillfish-cu`), GPU governor, CPU overclock (off), fan module |
| `debai-bc250-webui` | browser panel, `https://<address>:8443/` |
| `debai-bc250-network` | Wake-on-LAN (optional) |
| `umr` | AMD's GPU register tool, needed for 40 CU; not in Debian |
| `debai-kernel` | the `7.3.4-debai` kernel (image + headers) |

For now the repository lives in the GitHub release
[`apt`](https://github.com/cyryllo/debAI-bc-250/releases/tag/apt) (a signed
flat apt repository). It will move to its own server later; a new
`debai-archive` version is all that takes.

## Building

| Directory | Contents |
|---|---|
| `base/`, `tuning/`, `webui/`, `network/` | package sources (scripts, units, config) |
| `kernel/` | kernel recipe: `kernel/build.sh` (docker), patches in `kernel/patches/` |
| `packaging/` | `packaging/build.sh` builds every package except the kernel (docker) |
| `apt-repo/` | `keygen.sh` (signing key, once), `publish.sh` (index, signature, `apt` release) |
| `docs/` | guides, tools, project status |

```sh
kernel/build.sh                 # ~25 min on 16 threads, ~40 GB of disk
packaging/build.sh
apt-repo/publish.sh             # build and sign the repository locally
apt-repo/publish.sh --upload    # upload it to the "apt" release
```

## Credits

Almost everything known about the BC-250 here comes from
[SkillFishOS](https://github.com/MTSistemi/SkillFishOS) (Mattia Tadini and
the community): kernel patches, core and CU unlock, governor, ACPI tables,
tuner. debAI-bc-250 moves it onto stable Debian instead of sid. Other authors
are credited in the files and in
[kernel/patches/README.md](kernel/patches/README.md).

License: GPL-3.0, as SkillFishOS. Kernel patches: GPL-2.0.
