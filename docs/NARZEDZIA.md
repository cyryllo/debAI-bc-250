# Narzędzia debAI-bc-250: co potrafią i jak ich używać

*[English version](TOOLS.en.md)*

Wszystko, co instalują pakiety `debai-bc250-*`, w jednym miejscu. Najprościej
zacząć od `debai-check` (co działa) i od panelu w przeglądarce (sterowanie).
Pozostałe narzędzia to polecenia do terminala.

> 📷 Miejsca oznaczone **Zrzut do zrobienia** czekają na zrzuty z prawdziwej
> BC-250. Lista zrzutów jest w [img/README.md](img/README.md).

| Narzędzie | Pakiet | Do czego |
|---|---|---|
| [`debai-check`](#debai-check) | base | stan maszyny, tylko odczyt |
| [Panel w przeglądarce](#panel-w-przeglądarce) | webui | CPU, GPU, CU, wentylator, profile z przeglądarki |
| [`skillfish-cu`](#skillfish-cu--compute-units) | tuning | włączanie i wyłączanie CU na żywo |
| [Governor GPU](#governor-gpu) | tuning | zegar i napięcie GPU według obciążenia |
| [OC CPU](#oc-cpu) | tuning | podkręcanie i undervolt CPU |
| [8 rdzeni](#8-rdzeni) | base | odblokowanie 2 wyłączonych rdzeni |
| [`debai-acpi-pstates`](#debai-acpi-pstates--cpufreq) | base | cpufreq dla CPU (tabela ACPI) |
| [Wentylator](#wentylator) | tuning | odczyt i sterowanie wentylatorem |
| [Wake-on-LAN](#wake-on-lan) | network | budzenie płyty z sieci |
| [`umr`](#umr) | umr | rejestry GPU (używa go `skillfish-cu`) |
| [Parametry kernela](#parametry-kernela-debai-kernel) | debai-kernel | opcje łatek BC-250 |

## debai-check

```sh
sudo debai-check
```

Niczego nie zmienia. Sprawdza każdą funkcję po kolei i wypisuje jedną linię:
**OK** (działa), **WARN** (działa, ale nie tak, jak powinno) albo **FAIL**
(nie działa), zawsze z podpowiedzią, co zrobić. Bez `sudo` też zadziała,
ale nie odczyta maski rdzeni z SMU ani rejestrów GPU.

> 📷 **Zrzut do zrobienia:** `img/debai-check-debai-kernel.png` — wynik
> `sudo debai-check` na kernelu 7.3.4-debai, z 8 rdzeniami.

| Sekcja | Co sprawdza | Gdy jest źle |
|---|---|---|
| System | Debian 13, który kernel (debai / stockowy), czy to BC-250 | — |
| Mesa / Vulkan | Mesa ≥ 25.1, urządzenie Vulkan, firmware `cyan_skillfish2` | `sudo apt install debai-bc250-base` |
| Kernel command line | GFXOFF wyłączony, OverDrive włączony, IOMMU wyłączone | restart po instalacji; IOMMU wyłącz w BIOS-ie |
| CPU | liczba wątków (12 lub 16), maska rdzeni, cpufreq, źródło zegara (TSC) | [8 rdzeni](#8-rdzeni), [cpufreq](#debai-acpi-pstates--cpufreq), [kernel debai](INSTALACJA.md#kernel-734-debai-zalecany-po-sprawdzeniu-że-baza-działa) |
| GPU | zakres zegara (1000–2000 lub 350–2230), governor działa, liczba aktywnych CU | `systemctl status cyan-skillfish-governor skillfish-cu` |
| Services | stan usług `skillfish-core-unlock`, `skillfish-cu`, `bc250-smu-oc`, `cyan-skillfish-governor` | — |

Zgłaszając problem, wklej cały wynik `sudo debai-check`.

## Panel w przeglądarce

Pakiet `debai-bc250-webui` (instaluje go też `debai-bc250`).

**Adres:** `https://<adres-płyty>:8443/` z dowolnego komputera w sieci
lokalnej. Certyfikat jest wygenerowany na płycie, więc przeglądarka ostrzeże
za pierwszym razem. **Logowanie:** dowolne konto Linuksa z hasłem na
płycie, np. to z instalatora.

> *Zrzuty z komputera testowego, nie z BC-250: wygląd panelu jest ten sam, ale liczby nie (np. 0 aktywnych CU, bo nie ma tam GPU BC-250; mapa rdzeni to Ryzen 8700G). Zrzuty z płyty dojdą po pierwszym teście.*

![Ekran logowania panelu](img/webui-login-pl.png)

<details><summary>Cały panel po zalogowaniu (długi zrzut)</summary>

![Cały panel](img/webui-tuner-pl.png)

</details>

| Panel | Co tam jest |
|---|---|
| ⚡ **Preset** | gotowe ustawienia jednym kliknięciem |
| 🧠 **CPU** | maks. częstotliwość, undervolt (scale), limit temperatury; **Zastosuj**, **Zapisz na starcie**, **Test (60 s)**, **Zasugeruj UV**, **Znajdź maksimum**. ≥ 4000 MHz tylko do benchmarków |
| 🎮 **GPU** | maks. napięcie, tryb governora **Zbalansowany** / **Wydajność**. Powyżej 2200 MHz przy ≤ 1000 mV zegar jest przycinany do 2200 |
| 🔢 **Compute Unit** | siatka WGP (1 WGP = 2 CU) w 4 rzędach: **Zastosuj CU** od razu, bez restartu, **Test CU** (wymaga vkpeak), profile: **Zapisz jako…**, **Wczytaj**, **Usuń** |
| 🧩 **Mapa rdzeni CPU** | fizyczny układ rdzeni i MHz każdego na żywo (np. do przypinania gier) |
| 🌀 **Wentylator** | tryb ręczny (prędkość) albo krzywa temperatura → % (**+ punkt**, **Zapisz krzywą**); „Off” oddaje wentylator firmware'owi |
| 💾 **VRAM (UMA)** | podział pamięci; **jeszcze nie działa** (brak `bc250_memcfg`) |
| 🔌 **Wake-on-LAN** | stan i przełącznik (z pakietem `debai-bc250-network`) |

| | |
|---|---|
| ![CPU](img/webui-cpu-pl.png) | ![GPU](img/webui-gpu-pl.png) |
| ![Compute Unit](img/webui-cu-pl.png) | ![Mapa rdzeni CPU](img/webui-coremap-pl.png) |

![Wentylator](img/webui-fan-pl.png)

Ustawienia: `/etc/skillfish/tunerd.json` (`port`, `bind`, domyślny login).
Po zmianie: `sudo systemctl restart skillfish-tunerd`. Panel słucha na
wszystkich interfejsach (`"bind": "0.0.0.0"`): **nie wystawiaj portu 8443
do internetu**. Do zdalnego dostępu użyj VPN-a albo tunelu SSH
(`ssh -L 8443:localhost:8443 login@płyta`, potem `https://localhost:8443/`).

## skillfish-cu — Compute Units

GPU BC-250 ma 40 CU w 20 parach (WGP), ułożonych w 4 rzędach (2 Shader
Engine × 2 Shader Array) po 5 WGP. Fabrycznie włączone są 24 CU.
`skillfish-cu` zapisuje maski WGP przez `umr`. Przy starcie robi to usługa
`skillfish-cu.service`.

```sh
sudo skillfish-cu get          # stan: aktywne CU, maski rzędów (JSON)
sudo skillfish-cu max          # wszystkie 40 CU
sudo skillfish-cu stock        # z powrotem 24 CU
sudo skillfish-cu set-rows 0x1f 0x1f 0x1f 0x1d   # maska na każdy rząd (5 bitów = 5 WGP)
sudo skillfish-cu boot-save 0x1f 0x1f 0x1f 0x1d  # zapamiętaj na start
sudo skillfish-cu boot-clear   # przy starcie znowu wszystkie
cat /run/skillfish/cu_active   # np. 40/40
```

Po co wyłączać CU? Jeśli któraś jest uszkodzona (artefakty, zawieszenia
w grach), wyłączasz tylko ją. Bit `0x1d` = WGP1 wyłączona, reszta rzędu
włączona. W każdym rzędzie zostaje przynajmniej jedna WGP.

Vulkan widzi zmiany od razu. **ROCm/KFD** liczy CU raz, przy starcie
sterownika; żeby widział 40, potrzebny jest kernel debai i parametr
`amdgpu.bc250_cc_wgp_mask` ([niżej](#parametry-kernela-debai-kernel)).

## Governor GPU

Usługa `cyan-skillfish-governor` co chwilę mierzy obciążenie GPU i ustawia
zegar oraz napięcie z krzywej punktów (MHz, mV).

- **Krzywa dobiera się sama** do działającego kernela: przy każdym starcie
  usługi `/usr/libexec/debai-250/governor-config` sprawdza zakres w
  `pp_od_clk_voltage` i bierze `config-stock-kernel.toml` (1000–2000 MHz)
  albo `config.toml` (350–2230 MHz). Robi to tylko wtedy, gdy plik jest jednym
  z tych dwóch. **Zmieniony przez Ciebie albo panel zostaje taki, jaki jest.**
- Konfiguracja: `/etc/cyan-skillfish-governor/config.toml`; po edycji
  `sudo systemctl restart cyan-skillfish-governor`. Wzorce:
  `/usr/share/debai-250/governor/`.
- Tryb **Zbalansowany / Wydajność** zmienisz najwygodniej w panelu (GPU).

```sh
systemctl status cyan-skillfish-governor
journalctl -u cyan-skillfish-governor -f          # co robi na żywo
grep -a SCLK /sys/class/drm/card*/device/pp_od_clk_voltage   # zakres kernela
```

## OC CPU

Pakiet zawiera `bc250_smu_oc` ([bc250-collective](https://github.com/bc250-collective/bc250_smu_oc)),
który ustawia przez SMU częstotliwość i undervolt CPU. **Po instalacji jest
wyłączony.**

Ustawienia w `/etc/bc250-smu-oc.conf`:

```ini
[overclock]
frequency = 3900        ; MHz
scale = -24             ; undervolt (ujemny = niższe napięcie)
max_temperature = 85    ; °C
```

```sh
sudo python3 /usr/lib/bc250-smu-oc/bc250_detect.py -f <MHz> -v <mV>   # test pod obciążeniem: czy płyta to wytrzyma (--help)
sudo python3 /usr/lib/bc250-smu-oc/bc250_apply.py --apply /etc/bc250-smu-oc.conf   # raz, do restartu
sudo systemctl enable --now bc250-smu-oc                # przy każdym starcie
```

Najprościej z panelu: CPU → **Test (60 s)**, a jeśli jest stabilnie,
**Zapisz na starcie**. Gdy po podkręceniu płyta się wiesza, wyłącz usługę
(`sudo systemctl disable bc250-smu-oc`) i uruchom ponownie.

## 8 rdzeni

```sh
sudo touch /etc/skillfish/core-unlock.abilitato   # włącz
sudo reboot
nproc                                             # 16
sudo skillfish-core-unlock --maschera             # 0xff = 8 rdzeni, 0x77 = 6
sudo rm /etc/skillfish/core-unlock.abilitato      # wyłącz (potem zimny start)
```

Po każdym **zimnym** starcie (po odcięciu zasilania) usługa zapisuje maskę
i robi jeden automatyczny restart; zwykły restart przechodzi bez tego.
Narzędzie zapisze maskę tylko wtedy, gdy odczyta `0x77`.

## debai-acpi-pstates — cpufreq

Firmware BC-250 nie daje Linuksowi tabeli stanów P, więc bez niej rdzenie
stoją na ~1400 MHz i nie zwalniają bez obciążenia. Pakiet ładuje własne
tabele SSDT jako wczesny initrd (`/boot/debai-acpi.cpio`). Na BC-250 włącza
się to samo przy instalacji.

```sh
debai-acpi-pstates status         # sterownik/governor cpufreq, czy tabela jest
sudo debai-acpi-pstates enable    # włącz (restart)
sudo debai-acpi-pstates disable   # wyłącz (restart)
```

Domyślny governor CPU na kernelu debai to `performance`, a na stockowym
`schedutil`. Zmienisz go np. przez
`echo schedutil | sudo tee /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor`.

## Wentylator

Chip NCT6686 na płycie obsługuje sterownik `nct6683` z `force=1`. Pakiet
ładuje go przy starcie (`/usr/lib/modules-load.d/skillfish-nct6686.conf`).
Sterujesz z panelu (🌀 Wentylator). Odczyt w terminalu:

```sh
sensors              # z pakietu lm-sensors
skillfish-hud-val all   # temperatury i inne odczyty tak, jak widzi je panel
```

## Wake-on-LAN

Pakiet `debai-bc250-network` przy każdym starcie i po podłączeniu karty
włącza budzenie magic packetem (`ethtool -s <karta> wol g`). W BIOS-ie też
musi to być dozwolone.

```sh
sudo ethtool enp1s0 | grep Wake-on     # "g" = włączone (nazwę karty sprawdzisz przez: ip -br l)
wakeonlan <MAC-płyty>                  # z innego komputera (pakiet wakeonlan)
```

## umr

Narzędzie AMD do odczytu i zapisu rejestrów GPU. Pakietu nie ma w Debianie,
więc budujemy go z wydania 1.0.11. Używa go `skillfish-cu`. Samodzielnie
przydaje się do diagnostyki:

```sh
sudo umr -e                  # lista bloków GPU
sudo umr -r 'cyan_skillfish.*.mmSPI_PG_ENABLE_STATIC_WGP_MASK'   # odczyt rejestru (tak czyta go skillfish-cu)
```

## Parametry kernela (debai-kernel)

Łatki BC-250 dodają do `amdgpu` parametry. **Wszystkie są domyślnie
wyłączone**, oprócz `bc250_early_sdma_trap`. Dopisuje się je do
`GRUB_CMDLINE_LINUX_DEFAULT` w nowym pliku, np.
`/etc/default/grub.d/95-local.cfg`, a potem uruchamia `sudo update-grub`.

```sh
# /etc/default/grub.d/95-local.cfg — dopisuje, nie nadpisuje parametrów debai
GRUB_CMDLINE_LINUX_DEFAULT="$GRUB_CMDLINE_LINUX_DEFAULT amdgpu.bc250_cc_wgp_mask=0x1f,0x1f,0x1f,0x1f"
```

| Parametr | Co robi |
|---|---|
| `amdgpu.bc250_cc_wgp_mask=0x1f,0x1f,0x1f,0x1f` | 40 CU widoczne też dla ROCm/KFD (maski 4 rzędów) |
| `amdgpu.bc250_cc_write_mode=` | odblokowanie CU w sterowniku (0 = wyłączone; alternatywa dla `skillfish-cu`) |
| `amdgpu.bc250_skip_sdma0=1` | kolejki SDMA użytkownika poza silnikiem 0 (gubi przerwania) |
| `amdgpu.bc250_flush_by_runlist=1` | flush TLB compute przez przebudowę runlisty |
| `amdgpu.bc250_sdma_fw=` | inne firmware SDMA (eksperymentalne) |
| `amdgpu.bc250_fault_probe=1` | rozszerzona diagnostyka błędów GPUVM |
| `amdgpu.cs_eight_core_map=1` | wymusza układ telemetrii SMU dla 8 rdzeni (normalnie wykrywany sam) |

Co robi każda łatka:
[kernel/patches/README.md](../kernel/patches/README.md).
