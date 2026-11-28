# debAI-bc-250

*[English version](README.en.md)*

**AMD BC-250 na stabilnym Debianie 13 (trixie)**: wszystkie poprawki, które
robią z tej płyty sensowny komputer (40 CU, 8 rdzeni CPU, governor GPU,
cpufreq), jako zwykłe pakiety `.deb` z jednego repozytorium apt.

Instalujesz czystego Debiana, dodajesz repozytorium jednym pakietem i robisz
`apt install`. Aktualizacje przychodzą przez `apt upgrade`, jak wszystko inne.

> **Stan: wersja testowa (0.1.0).** Pakiety i kernel są zbudowane i
> przetestowane w czystym kontenerze Debiana 13 (instalacja, zależności,
> usuwanie), kernel startuje w maszynie wirtualnej. **Na prawdziwej BC-250
> jeszcze nic nie było uruchamiane.** Szczegóły:
> [docs/STATUS.pl.md](docs/STATUS.pl.md).

## Co dostajesz

| | Stockowy kernel Debiana 6.12 | + `debai-kernel` (7.3.4-debai) |
|---|---|---|
| RADV / Vulkan (Mesa ≥ 25.1 z backports) | ✅ | ✅ |
| 40 CU zamiast 24 | ✅ (dla Vulkana) | ✅ (też dla ROCm, z parametrem) |
| 8 rdzeni / 16 wątków (opcjonalnie) | ✅ | ✅ |
| cpufreq dla CPU (tabela ACPI) | ✅ | ✅ |
| Governor GPU | 1000–2000 MHz | 350–2230 MHz |
| Poprawka TSC (`tsc=directsync`) | ❌ | ✅ |
| Poprawki gfx1013 (GFXOFF, KFD, SDMA…) | tylko przez parametr | ✅ w kodzie |
| Panel w przeglądarce, wentylatory, OC CPU | ✅ | ✅ |

Kernel 7.3.4-debai to waniliowy Linux 7.3.4, 49 łatek BC-250 z SkillFishOS
i konfiguracja z kernela Debiana. Stockowy kernel zostaje w GRUB jako zapasowy.

## Instalacja

**Pełna instrukcja od zera, z ustawieniami BIOS-u i instalatora Debiana:
[docs/INSTALACJA.md](docs/INSTALACJA.md).**

W skrócie, na świeżym Debianie 13:

```sh
wget https://github.com/cyryllo/debAI-bc-250/releases/download/apt/debai-archive.deb
sudo apt install ./debai-archive.deb
sudo apt update
sudo apt install debai-bc250          # baza + tuning + panel webowy
sudo apt install debai-kernel         # opcjonalnie: kernel z łatkami BC-250
sudo reboot
sudo debai-check                      # co działa, a co nie
```

## Narzędzia

Jak używać `debai-check`, panelu w przeglądarce, przełączania CU, 8 rdzeni,
governora, OC CPU i reszty: **[docs/NARZEDZIA.md](docs/NARZEDZIA.md)**.

![Panel w przeglądarce: CPU i GPU](docs/img/webui-cpu-pl.png)
![](docs/img/webui-gpu-pl.png)

*Panel w przeglądarce (zrzut z komputera testowego, nie z BC-250).*

## Pakiety

| Pakiet | Co robi |
|---|---|
| `debai-archive` | dodaje to repozytorium, trixie-backports i przypięcie Mesy do backports |
| `debai-bc250` | metapakiet: `-base` + `-tuning` (+ `-webui` polecany) |
| `debai-bc250-base` | parametry kernela, tabela ACPI (cpufreq), 8 rdzeni (opt-in), `debai-check`, Mesa ≥ 25.1 |
| `debai-bc250-tuning` | 40 CU (`skillfish-cu`), governor GPU, OC CPU (wyłączony), moduł wentylatorów |
| `debai-bc250-webui` | panel w przeglądarce, `https://<adres>:8443/` |
| `debai-bc250-network` | Wake-on-LAN (opcjonalnie) |
| `umr` | narzędzie AMD do rejestrów GPU, potrzebne do 40 CU; nie ma go w Debianie |
| `debai-kernel` | kernel `7.3.4-debai` (image + headers) |

Repozytorium na razie mieści się w wydaniu GitHub
[`apt`](https://github.com/cyryllo/debAI-bc-250/releases/tag/apt) (płaskie
repozytorium apt, podpisane). Później przejdzie na własny serwer: wystarczy
wtedy nowa wersja `debai-archive`.

## Dla budujących

| Katalog | Zawartość |
|---|---|
| `base/`, `tuning/`, `webui/`, `network/` | źródła pakietów (skrypty, usługi, konfiguracja) |
| `kernel/` | przepis kernela: `kernel/build.sh` (docker), łatki w `kernel/patches/` |
| `packaging/` | `packaging/build.sh` składa wszystkie pakiety poza kernelem (docker) |
| `apt-repo/` | `keygen.sh` (klucz, raz), `publish.sh` (indeks, podpis, wydanie `apt`) |
| `docs/` | instrukcje, opis narzędzi, stan prac |

```sh
kernel/build.sh                 # ~25 min na 16 wątkach, ~40 GB miejsca
packaging/build.sh
apt-repo/publish.sh             # buduje i podpisuje repo lokalnie
apt-repo/publish.sh --upload    # wysyła do wydania "apt"
```

## Skąd to jest

Prawie cała wiedza o BC-250 pochodzi z
[SkillFishOS](https://github.com/MTSistemi/SkillFishOS) (Mattia Tadini
i społeczność): łatki kernela, odblokowanie rdzeni i CU, governor, tabele
ACPI, tuner. debAI-bc-250 przenosi to na stabilnego Debiana zamiast sid.
Pozostali autorzy są wymienieni w plikach i w
[kernel/patches/README.md](kernel/patches/README.md).

Licencja: GPL-3.0, jak SkillFishOS. Łatki kernela: GPL-2.0.
