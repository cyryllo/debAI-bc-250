# debAI-bc-250 tools: what they do and how to use them

*[Wersja polska](NARZEDZIA.md)*

Everything the `debai-bc250-*` packages install, in one place. Start with
`debai-check` (what works) and the web panel (control); the rest are
terminal commands.

> 📷 Places marked **Screenshot to take** wait for screenshots from a real
> BC-250; the list is in [img/README.md](img/README.md).

| Tool | Package | What for |
|---|---|---|
| [`debai-check`](#debai-check) | base | machine status, read-only |
| [Web panel](#web-panel) | webui | CPU, GPU, CU, fan, profiles from a browser |
| [`skillfish-cu`](#skillfish-cu--compute-units) | tuning | compute units on/off, live |
| [GPU governor](#gpu-governor) | tuning | GPU clock and voltage by load |
| [CPU overclock](#cpu-overclock) | tuning | CPU overclock and undervolt |
| [8 cores](#8-cores) | base | unlock the 2 disabled cores |
| [`debai-acpi-pstates`](#debai-acpi-pstates--cpufreq) | base | CPU cpufreq (ACPI table) |
| [Fan](#fan) | tuning | fan readout and control |
| [Wake-on-LAN](#wake-on-lan) | network | wake the board over the network |
| [`umr`](#umr) | umr | GPU registers (used by `skillfish-cu`) |
| [Kernel parameters](#kernel-parameters-debai-kernel) | debai-kernel | options of the BC-250 patches |

## debai-check

```sh
sudo debai-check
```

Changes nothing. Checks each feature in turn and prints one line: **OK**
(works), **WARN** (works, but not as it should) or **FAIL** (does not work),
always with what to do. It runs without `sudo` too, but then cannot read the
SMU core mask or the GPU registers.

> 📷 **Screenshot to take:** `img/debai-check-debai-kernel.png` —
> `sudo debai-check` on the 7.3.4-debai kernel with 8 cores.

| Section | Checks | When wrong |
|---|---|---|
| System | Debian 13, which kernel (debai / stock), is it a BC-250 | — |
| Mesa / Vulkan | Mesa ≥ 25.1, Vulkan device, `cyan_skillfish2` firmware | `sudo apt install debai-bc250-base` |
| Kernel command line | GFXOFF off, OverDrive on, IOMMU off | reboot after installing; IOMMU off in the BIOS |
| CPU | threads (12 or 16), core mask, cpufreq, clocksource (TSC) | [8 cores](#8-cores), [cpufreq](#debai-acpi-pstates--cpufreq), [debai kernel](INSTALL.en.md#the-734-debai-kernel-recommended-once-the-base-works) |
| GPU | clock range (1000–2000 or 350–2230), governor running, active CUs | `systemctl status cyan-skillfish-governor skillfish-cu` |
| Services | `skillfish-core-unlock`, `skillfish-cu`, `bc250-smu-oc`, `cyan-skillfish-governor` | — |

When reporting a problem, paste the whole `sudo debai-check` output.

## Web panel

Package `debai-bc250-webui` (`debai-bc250` installs it too).

**Address:** `https://<board-address>:8443/` from any computer on the LAN.
The certificate is made on the board, so the browser warns the first time.
**Login:** any Linux account with a password on the board, e.g. the one
from the installer.

> *Screenshots from a test computer, not a BC-250: the panel looks the same, the numbers do not (e.g. 0 active CUs, as there is no BC-250 GPU there; the core map is a Ryzen 8700G). Screenshots from the board will follow the first test.*

![Panel login screen](img/webui-login-en.png)

<details><summary>The whole panel after login (long screenshot)</summary>

![The whole panel](img/webui-tuner-en.png)

</details>

| Panel | What is there |
|---|---|
| ⚡ **Preset** | ready-made settings in one click |
| 🧠 **CPU** | max frequency, undervolt (scale), temperature limit; **Apply**, **Save at boot**, **Test (60 s)**, **Suggest UV**, **Find max**. ≥ 4000 MHz is for benchmarks only |
| 🎮 **GPU** | max voltage, governor mode **Balanced** / **Performance**. Above 2200 MHz at ≤ 1000 mV the clock is capped to 2200 |
| 🔢 **Compute Unit** | WGP grid (1 WGP = 2 CU) in 4 rows: **Apply CUs** immediately, no reboot; **Test CU** (needs vkpeak); profiles: **Save as…**, **Load**, **Delete** |
| 🧩 **CPU core map** | physical core layout and live MHz per core (e.g. for pinning games) |
| 🌀 **Fan** | manual (speed) or a temperature → % curve (**+ point**, **Save curve**); "Off" hands the fan back to the firmware |
| 💾 **VRAM (UMA)** | memory split; **not working yet** (no `bc250_memcfg`) |
| 🔌 **Wake-on-LAN** | status and toggle (with `debai-bc250-network`) |

| | |
|---|---|
| ![CPU](img/webui-cpu-en.png) | ![GPU](img/webui-gpu-en.png) |
| ![Compute Unit](img/webui-cu-en.png) | ![CPU core map](img/webui-coremap-en.png) |

![Fan](img/webui-fan-en.png)

Settings: `/etc/skillfish/tunerd.json` (`port`, `bind`, default login); after
a change `sudo systemctl restart skillfish-tunerd`. The panel listens on all
interfaces (`"bind": "0.0.0.0"`): **do not expose port 8443 to the
internet**. For remote access use a VPN or an SSH tunnel
(`ssh -L 8443:localhost:8443 login@board`, then `https://localhost:8443/`).

## skillfish-cu — compute units

The BC-250's GPU has 40 CU in 20 pairs (WGP), in 4 rows (2 shader engines × 2
shader arrays) of 5 WGP. 24 CU are on from the factory. `skillfish-cu` writes
the WGP masks through `umr`; `skillfish-cu.service` does it at boot.

```sh
sudo skillfish-cu get          # state: active CUs, row masks (JSON)
sudo skillfish-cu max          # all 40 CU
sudo skillfish-cu stock        # back to 24 CU
sudo skillfish-cu set-rows 0x1f 0x1f 0x1f 0x1d   # a mask per row (5 bits = 5 WGP)
sudo skillfish-cu boot-save 0x1f 0x1f 0x1f 0x1d  # remember for boot
sudo skillfish-cu boot-clear   # all on again at boot
cat /run/skillfish/cu_active   # e.g. 40/40
```

Why turn CUs off? If one is faulty (artifacts, hangs in games), you turn off
just that one: `0x1d` = WGP1 off, the rest of the row on. Every row keeps at
least one WGP.

Vulkan sees the change right away. **ROCm/KFD** counts CUs once, when the
driver starts; to make it see 40 you need the debai kernel and
`amdgpu.bc250_cc_wgp_mask` ([below](#kernel-parameters-debai-kernel)).

## GPU governor

`cyan-skillfish-governor` samples GPU load and sets clock and voltage from a
curve of (MHz, mV) points.

- **The curve follows the running kernel**: at every service start
  `/usr/libexec/debai-250/governor-config` reads the range from
  `pp_od_clk_voltage` and picks `config-stock-kernel.toml` (1000–2000 MHz) or
  `config.toml` (350–2230 MHz), but only while the file is one of those two.
  **Once you or the panel change it, it stays as it is.**
- Config: `/etc/cyan-skillfish-governor/config.toml`; after editing,
  `sudo systemctl restart cyan-skillfish-governor`. Templates:
  `/usr/share/debai-250/governor/`.
- **Balanced / Performance** is easiest from the panel (GPU).

```sh
systemctl status cyan-skillfish-governor
journalctl -u cyan-skillfish-governor -f          # what it does, live
grep -a SCLK /sys/class/drm/card*/device/pp_od_clk_voltage   # kernel range
```

## CPU overclock

The package carries `bc250_smu_oc` ([bc250-collective](https://github.com/bc250-collective/bc250_smu_oc)),
which sets CPU frequency and undervolt through the SMU. **Off after install.**

Settings in `/etc/bc250-smu-oc.conf`:

```ini
[overclock]
frequency = 3900        ; MHz
scale = -24             ; undervolt (negative = lower voltage)
max_temperature = 85    ; °C
```

```sh
sudo python3 /usr/lib/bc250-smu-oc/bc250_detect.py -f <MHz> -v <mV>   # stress test: does the board hold it (--help)
sudo python3 /usr/lib/bc250-smu-oc/bc250_apply.py --apply /etc/bc250-smu-oc.conf   # once, until reboot
sudo systemctl enable --now bc250-smu-oc                # at every boot
```

Easiest from the panel: CPU → **Test (60 s)**, and if stable, **Save at
boot**. If the board hangs after overclocking, disable the service
(`sudo systemctl disable bc250-smu-oc`) and reboot.

## 8 cores

```sh
sudo touch /etc/skillfish/core-unlock.abilitato   # on
sudo reboot
nproc                                             # 16
sudo skillfish-core-unlock --maschera             # 0xff = 8 cores, 0x77 = 6
sudo rm /etc/skillfish/core-unlock.abilitato      # off (then a cold start)
```

After every **cold** start (power cut) the service writes the mask and
reboots once by itself; a normal reboot goes through without that. It only
writes when it reads `0x77`.

## debai-acpi-pstates — cpufreq

The BC-250 firmware gives Linux no P-state table, so without it the cores sit
at ~1400 MHz and never slow down when idle. The package loads its own SSDT
tables as an early initrd (`/boot/debai-acpi.cpio`); on a BC-250 this is
turned on at install.

```sh
debai-acpi-pstates status         # cpufreq driver/governor, is the table there
sudo debai-acpi-pstates enable    # on (reboot)
sudo debai-acpi-pstates disable   # off (reboot)
```

The default CPU governor is `performance` on the debai kernel, `schedutil` on
the stock one. Change it e.g. with
`echo schedutil | sudo tee /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor`.

## Fan

The board's NCT6686 chip is driven by `nct6683` with `force=1`; the package
loads it at boot (`/usr/lib/modules-load.d/skillfish-nct6686.conf`). Control
it from the panel (🌀 Fan). Readout in a terminal:

```sh
sensors                 # from lm-sensors
skillfish-hud-val all   # temperatures and other readings as the panel sees them
```

## Wake-on-LAN

`debai-bc250-network` turns magic-packet wake on (`ethtool -s <nic> wol g`) at
every boot and whenever the card appears. The BIOS has to allow it too.

```sh
sudo ethtool enp1s0 | grep Wake-on     # "g" = on (find the card name with: ip -br l)
wakeonlan <board-MAC>                  # from another computer (package wakeonlan)
```

## umr

AMD's tool for reading and writing GPU registers. Not in Debian, so we build
release 1.0.11. `skillfish-cu` uses it; on its own it is handy for
diagnostics:

```sh
sudo umr -e                  # list GPU blocks
sudo umr -r 'cyan_skillfish.*.mmSPI_PG_ENABLE_STATIC_WGP_MASK'   # read a register (as skillfish-cu does)
```

## Kernel parameters (debai-kernel)

The BC-250 patches add parameters to `amdgpu`. **All are off by default**
except `bc250_early_sdma_trap`. Add them to `GRUB_CMDLINE_LINUX_DEFAULT` in a
new file, e.g. `/etc/default/grub.d/95-local.cfg`, then `sudo update-grub`.

```sh
# /etc/default/grub.d/95-local.cfg — appends to, does not replace, the debai parameters
GRUB_CMDLINE_LINUX_DEFAULT="$GRUB_CMDLINE_LINUX_DEFAULT amdgpu.bc250_cc_wgp_mask=0x1f,0x1f,0x1f,0x1f"
```

| Parameter | What it does |
|---|---|
| `amdgpu.bc250_cc_wgp_mask=0x1f,0x1f,0x1f,0x1f` | 40 CU visible to ROCm/KFD too (masks of the 4 rows) |
| `amdgpu.bc250_cc_write_mode=` | CU unlock in the driver (0 = off; an alternative to `skillfish-cu`) |
| `amdgpu.bc250_skip_sdma0=1` | user SDMA queues off engine 0 (it loses interrupts) |
| `amdgpu.bc250_flush_by_runlist=1` | flush the compute TLB by rebuilding the runlist |
| `amdgpu.bc250_sdma_fw=` | other SDMA firmware (experimental) |
| `amdgpu.bc250_fault_probe=1` | extended GPUVM fault diagnostics |
| `amdgpu.cs_eight_core_map=1` | force the 8-core SMU telemetry layout (normally detected) |

What each patch does: [kernel/patches/README.md](../kernel/patches/README.md).
