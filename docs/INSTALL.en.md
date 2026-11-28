# Install from scratch: clean Debian 13 on a BC-250

*[Wersja polska](INSTALACJA.md)*

From an empty disk to a BC-250 with 40 CU, the GPU governor and the web
panel. About 30–45 minutes, most of it the Debian installer.

> **Test release.** The packages are checked on a clean Debian 13 in a
> container but have not run on a real BC-250 yet. If anything goes
> differently from what is written here, please open an
> [issue](https://github.com/cyryllo/debAI-bc-250/issues) with the output of
> `sudo debai-check`.

## Contents

1. [What you need](#1-what-you-need)
2. [Board BIOS](#2-board-bios)
3. [Debian 13 USB stick](#3-debian-13-usb-stick)
4. [Debian installer](#4-debian-installer)
5. [First boot](#5-first-boot)
6. [Add the debAI repository](#6-add-the-debai-repository)
7. [Install the BC-250 packages](#7-install-the-bc-250-packages)
8. [Check](#8-check)
9. [Options: kernel, 8 cores, Wake-on-LAN](#9-options)
10. [Updates and removal](#10-updates-and-removal)
11. [Troubleshooting](#11-troubleshooting)

## 1. What you need

- A **BC-250** with power and **active cooling**: the heatsink is passive and
  the board overheats without airflow.
- A disk (NVMe/SATA, whatever the board takes), a **monitor** on the board's
  output, a USB keyboard.
- A **network cable**: the installer and apt download from the internet.
- A USB stick **≥ 2 GB** (it gets wiped) and another computer to write it.

## 2. Board BIOS

- **IOMMU: off.** It is broken on the BC-250. It is off by default; only
  touch it if someone turned it on (on a modded BIOS with a chipset menu).
- **Secure Boot:** the BC-250 firmware has none, nothing to turn off. (If it
  were on, the kernel would refuse the ACPI table that gives cpufreq.)
- **Boot from USB:** pick the stick in the boot menu, or put it first.
- Leave the memory split (UMA VRAM) at its default for now. It is changed
  with [bc250_memcfg](https://github.com/fanoush/bc250_memcfg), which we do
  not package yet.

## 3. Debian 13 USB stick

1. Download the Debian 13 **amd64 netinst** from
   <https://www.debian.org/distrib/netinst>
   (`debian-13.x.x-amd64-netinst.iso`). It already carries the AMD GPU
   firmware.
2. Write it to the stick:
   - Linux: `sudo dd if=debian-13.*-amd64-netinst.iso of=/dev/sdX bs=4M status=progress conv=fsync`
     (`/dev/sdX` is the stick, not your disk: check with `lsblk`),
   - Windows / macOS: [balenaEtcher](https://etcher.balena.io/) or
     [Rufus](https://rufus.ie/) (DD mode).

## 4. Debian installer

Boot the BC-250 from the stick, choose **Graphical install** or **Install**.
Defaults are fine almost everywhere; four screens matter:

| Screen | Choose | Why |
|---|---|---|
| **Root password** | **leave it empty** (Enter twice) | your account then gets `sudo`, which every command below uses |
| **User account** | your name, login, password | the same login opens the web panel |
| **Partitioning** | *Guided – use entire disk*, all files in one partition | simplest; nothing here needs separate partitions |
| **Software selection** | ✅ **SSH server**, ✅ **standard system utilities**; a desktop as you like (below) | SSH lets you do the rest from another computer |

Desktop:
- **Gaming / working on the board:** tick *Debian desktop environment* and
  **KDE Plasma**.
- **Server (AI, controlled over the network):** untick *Debian desktop
  environment*; the panel is used from a browser on another computer.

At the end the installer asks about GRUB: **Yes**, on the disk you installed
to. Remove the stick and reboot.

## 5. First boot

Log in on the board, or over SSH from another computer:
`ssh your-login@<board-address>` (`ip -br a` on the board, or your router,
shows the address).

Update the system first:

```sh
sudo apt update
sudo apt full-upgrade -y
```

> **Set a root password after all?** Then your account has no `sudo`:
> `su -`, `apt install sudo`, `usermod -aG sudo your-login`, `exit`, then log
> out and back in.

## 6. Add the debAI repository

One package, `debai-archive`, adds our repository and its signing key,
Debian **trixie-backports**, and a pin that takes only Mesa from backports
(trixie's Mesa 25.0 has no RADV support for the BC-250's GPU).

```sh
wget https://github.com/cyryllo/debAI-bc-250/releases/download/apt/debai-archive.deb
sudo apt install ./debai-archive.deb
sudo apt update
```

`apt update` now lists `trixie-backports` and
`github.com/cyryllo/debAI-bc-250`.

> If you had added trixie-backports yourself, apt warns that the source is
> configured twice. Harmless; you can delete your own entry.

## 7. Install the BC-250 packages

```sh
sudo apt install debai-bc250
```

This brings:
- **Mesa 26.x from backports** (Vulkan/RADV for the BC-250) and the GPU firmware,
- the BC-250 **kernel parameters**, in
  `/etc/default/grub.d/90-debai-bc250.cfg`: GFXOFF off, OverDrive on, GPU
  memory limits, `tsc=directsync`,
- the **ACPI P-state table** that gives the CPU cpufreq (without it the cores
  sit at ~1400 MHz even when idle),
- **40 CU** at every boot (`skillfish-cu` + `umr`),
- the **GPU governor**, which sets clock and voltage by load,
- the **fan module** (`nct6683`),
- the **web panel** on port 8443.

The CPU overclock is installed but **off**; turn it on yourself once you know
the board is stable (see [TOOLS.en.md](TOOLS.en.md#cpu-overclock)).

Reboot, for the kernel parameters and the ACPI table:

```sh
sudo reboot
```

## 8. Check

```sh
sudo debai-check
```

It changes nothing: one line per feature, **OK**, **WARN** (works, but not
as it should) or **FAIL** (does not work), with what to do. Every line is
explained in [TOOLS.en.md](TOOLS.en.md#debai-check).

> 📷 **Screenshot to take:** `img/debai-check-stock.png` — `sudo debai-check`
> after this step, on the stock kernel.

The web panel, from any computer on the network:
**`https://<board-address>:8443/`**. The browser warns about the
certificate (it is made on the board); accept it and log in with the login
and password from the installer.

## 9. Options

### The 7.3.4-debai kernel (recommended once the base works)

The full GPU clock range (350–2230 MHz instead of 1000–2000), the TSC fix and
the GPU fixes built into the driver.

```sh
sudo apt install debai-kernel
sudo reboot
uname -r            # 7.3.4-debai
sudo debai-check
```

GRUB now boots `7.3.4-debai` by default. **The stock Debian kernel stays**
under GRUB → *Advanced options for Debian GNU/Linux*. If the new kernel does
not boot, pick the stock one there and remove the new one (section 11).

The governor follows the kernel by itself: 1000–2000 MHz on the stock one,
350–2230 MHz on debai.

### 8 cores / 16 threads

The BC-250 has 8 cores, 2 of them switched off in software (mask `0x77`).
The unlock writes `0xFF` through the SMU at boot and takes **one extra,
automatic reboot after every cold start** (a power cut resets the mask). It
refuses any mask other than `0x77`, which could mean genuinely bad cores.

```sh
sudo touch /etc/skillfish/core-unlock.abilitato
sudo reboot
nproc               # 16
```

Off: `sudo rm /etc/skillfish/core-unlock.abilitato`, then power the board
off and cut the power.

### Wake-on-LAN

```sh
sudo apt install debai-bc250-network
```

The BIOS has to allow Wake-on-LAN too, or the board will not wake from off.

## 10. Updates and removal

Updates come with the rest of the system:

```sh
sudo apt update && sudo apt upgrade
```

Remove everything (the stock kernel and Mesa stay):

```sh
sudo apt purge debai-bc250 debai-bc250-base debai-bc250-tuning debai-bc250-webui \
               debai-bc250-network debai-kernel linux-image-7.3.4-debai linux-headers-7.3.4-debai umr
sudo apt purge debai-archive      # last: removes the apt sources too
sudo apt update
```

## 11. Troubleshooting

**On the first boot of the fresh Debian (before section 7) the screen
freezes or the board hangs.** Probably GFXOFF, which only our packages turn
off. In the GRUB menu press `e`, add `amdgpu.ppfeaturemask=0xfff77ef7` at
the end of the line starting with `linux`, press `F10`. Then install
`debai-bc250` (sections 6–7), which makes it permanent.

**The 7.3.4-debai kernel does not boot.** In GRUB: *Advanced options* → the
stock kernel (`6.12…`), then
`sudo apt purge debai-kernel linux-image-7.3.4-debai linux-headers-7.3.4-debai`.
Please report it with a photo of the screen.

**`debai-check`: "Compute Units 24/40" or "skillfish-cu has not run yet".**
`systemctl status skillfish-cu` and `journalctl -b -u skillfish-cu`.

**`debai-check`: "no cpufreq".** The ACPI table did not load:
`debai-acpi-pstates status`; `sudo debai-acpi-pstates enable` and reboot.

**`apt update`: signature error or 404 for debAI.** Check that
`/etc/apt/sources.list.d/debai.sources` points to
`https://github.com/cyryllo/debAI-bc-250/releases/download/apt/`; if it
persists, report it.
