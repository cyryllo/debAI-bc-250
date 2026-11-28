# debai-250: stan prac i ustalenia

Ostatnia aktualizacja: 2026-11-28 (krok 2: kernel).

## Cel

Stabilny system na **Debianie 13 (trixie)** dla płyty **AMD BC-250** z
poprawkami z SkillFishOS: odblokowanie 40 CU, odblokowanie 2 dodatkowych
rdzeni CPU (8c/16t) i governor GPU. Dlaczego nie sam SkillFishOS: stoi na
Debianie sid i aktualizacje regularnie coś psują.

### Cele docelowe (2026-11-28)

- **Własny obraz ISO** z tym systemem.
- **Proste narzędzie do zarządzania**: CU, GPU (governor, krzywa,
  częstotliwości), CPU (8 rdzeni, OC), najlepiej coś, co już istnieje.

Co już istnieje do zarządzania:
- `webui/` — panel w przeglądarce (`skillfish-tunerd` +
  `tuner.html`), okrojony fork dashboardu autora; gada z
  `tuning/skillfish-tuner-helper` (już przycina krzywe do zakresu kernela).
- Autor (SkillFishOS): `apps/control-center/` — Control Center w PyQt6, 12 sekcji;
  helper `skillfish-cc-helper` to nadzbiór `skillfish-tuner-helper`. Zależy
  od wielu pakietów `skillfish-*` i od V/F governora (łatany kernel), więc
  wziąć go w całości można dopiero po kroku 2, a i tak trzeba by go okroić.
- Autor (SkillFishOS): `iso/` — live-build + Calamares; wzór dla naszego ISO.

Kolejność, żeby ISO było proste: najpierw wszystko jako pakiety `.deb`
(baza, tuning, narzędzie, kernel) + własne repozytorium apt; wtedy ISO to
live-build z listą pakietów, a aktualizacje idą przez apt, nie przez skrypty.

## Skąd to jest

- Repo: **https://github.com/cyryllo/debAI-bc-250** (od 2026-11-28),
  lokalnie `~/Projekty/debAI-bc-250`. Świeża historia; wcześniej ta praca
  leżała w `debai-250/` na gałęzi `debai-250-trixie` w checkoucie
  SkillFishOS — tamtego repo i forka cyryllo/SkillFishOS już nie używamy.
- Źródło BC-250: **MTSistemi/SkillFishOS** `main` @ `fafa656` (2026-11-21).
  Stąd: łatki kernela (`kernel/patches/`, kopia bez zmian), skrypty z
  `system/usr/local/bin/` (core unlock, CU, ACPI), tuner, governor.
  Lokalna kopia źródeł autora do podglądu: `~/Projekty/debai-250-trixie`
  (tylko do czytania; autor przepisuje historię `main` force-pushem, więc
  do porównań trzymać się commitu `fafa656`).
- Licencja GPL-3, jak SkillFishOS (nasze skrypty są pochodnymi ich).

## Plan w dwóch krokach (decyzja z 2026-11-28)

1. **Krok 1 — stockowy kernel Debiana 6.12 + Mesa z backports.** Gotowy
   w `base/` + poprawki w `tuning/`. **Nieprzetestowany na BC-250.**
2. **Krok 2 — własny kernel** z łatkami autora (`kernel/patches/`, kopia
   `kernel-build/userpatches-350/` z SkillFishOS), zbudowany na Debianie 13, `apt-mark hold`, stockowy 6.12
   zostaje w GRUB jako zapasowy. Przepis gotowy w `kernel/` (2026-11-28),
   **nieprzetestowany na BC-250**.

Odrzucone: samo 6.12 na stałe (brak V/F governora i poprawki TSC); porting
łatek na 6.12 (49 łatek pod 7.3, nikt tego nie testował); gotowy `.deb`
autora (zbudowany na sid — DKMS, np. `nct6687`, wymaga tego samego
kompilatora).

## Co gdzie działa — ustalenia z kodu autora

| Funkcja | Jak autor to robi | Na stockowym 6.12 |
|---|---|---|
| 8 rdzeni | `system/usr/local/bin/skillfish-core-unlock`: SMN `0x5A870` 0x77→0xFF przez SMU msg 0x98 (kolejka 3), przez PCI config `00:00.0`; potem ciepły restart | ✅ userspace |
| 40 CU | `skillfish-cu` zapisuje `CC_GC_SHADER_ARRAY_CONFIG` i `SPI_PG_ENABLE_STATIC_WGP_MASK` przez `umr` | ⚠️ powinno działać dla Vulkana; ROCm widzi 24 (łatka 0132) |
| Governor | `skillfish-vf-governor`: wymusza zegar przez debugfs `amdgpu_smu_send_raw` (łatki Ariel 0106/0107) | ❌ brak węzła; zostaje `cyan-skillfish-governor` przez `pp_od_clk_voltage`, zakres 1000–2000 MHz |
| Zakres zegara GPU | łatka 0001: 350–2230 MHz | ❌ 1000–2000 |
| GFXOFF wyłączony | łatka 0111 w kodzie | ✅ parametrem `ppfeaturemask` |
| TSC | łatka 0205 + `tsc=directsync` | ❌ |
| cpufreq | SSDT z `system/usr/share/skillfish/acpi/` jako wczesny initrd | ✅ (Debian ma `CONFIG_ACPI_TABLE_UPGRADE=y`; wymaga wyłączonego Secure Boot) |
| OC CPU | `bc250_smu_oc` (userspace) | ✅ |

## Fakty sprawdzone (2026-11-28)

- trixie: Mesa **25.0.7** (bez RADV dla BC-250; wsparcie od 25.1 wg
  poradników społeczności, nie potwierdzone w release notes Mesy).
- trixie-backports: Mesa **26.1.6-1~bpo13+1**, kernel **7.3.4-1~bpo13+1**
  — to dokładnie wersja, pod którą autor pisał `userpatches-350`.
- Pin `Package: src:mesa` → trixie-backports, priorytet 500: w symulacji apt
  (osobny katalog, laptop z Debianem 13) z backports przychodzi tylko Mesa
  (9 pakietów), bez nowego libdrm/LLVM; `linux-image-amd64` zostaje 6.12.118
  z trixie-security. Uwaga: bez `trixie-security` w źródłach kernel
  z backports wygrywał (równe priorytety 100, wyższa wersja).
- `firmware-amd-graphics` 20250410 z trixie zawiera `cyan_skillfish2_*`.
- `umr`: brak w Debianie; tag **1.0.11** (wrzesień 2025) ma
  `database/cyan_skillfish.asic`; opcje CMake `UMR_NO_GUI/SERVER/LLVM`.
- `ppfeaturemask`: autor używa `0xfff73ef7` (wyłączone: GFXOFF 0x8000,
  OverDrive 0x4000, GFX DCS 0x80000, deep sleep 0x8, ULV 0x100). My używamy
  **`0xfff77ef7`** — to samo z włączonym OverDrive, bo bez niego nie ma
  `pp_od_clk_voltage`.
- Laptop Cyryla (Ryzen 7 8700G / Phoenix, Debian 13, kernel 6.12.118) **nie
  jest BC-250** — na nim nie da się testować sprzętu, tylko budować i
  symulować.

## Pakiety i repozytorium apt (2026-11-28)

Instalacja to teraz: czysty Debian 13 → `debai-archive` → `apt install`
(instrukcja: `docs/INSTALACJA.md`). Stare `install.sh` / `build-umr.sh`
usunięte — jedna droga instalacji.

Pakiety (`packaging/build.sh`, kontener `debian:trixie`, `dpkg-deb`, bez
debhelpera), wersja z `packaging/VERSION` (0.1.0):
- `debai-archive` — klucz, `debai.sources` (płaskie repo), backports, pin Mesy.
- `debai-bc250-base` — `Depends` na Mesę `>= 25.1~` (więc apt bierze ją
  z backports), `firmware-amd-graphics`, grub.d, ACPI (włączane w postinst na
  BC-250 przy pierwszej instalacji, jeśli nie ma Secure Boot), core unlock
  (opt-in plikiem `/etc/skillfish/core-unlock.abilitato`), `debai-check`.
- `umr` 1.0.11 — budowany z tagu, sprawdzany commit `595b864…`,
  prefiks `/usr`, bez GUI/serwera/LLVM; `cyan_skillfish.asic` w bazie.
- `debai-bc250-tuning` — `bc250_smu_oc` z upstreamu (commit `17294cb…`,
  czysty Python, bez venv i pip), **OC CPU zainstalowane, ale wyłączone**
  (wcześniej `install.sh` włączał je od razu); governor dostał
  `ExecStartPre=/usr/libexec/debai-250/governor-config`, który przy każdym
  starcie wybiera krzywą dla działającego kernela (tylko gdy plik konfiguracji
  jest bajt w bajt jednym z naszych dwóch).
- `debai-bc250-webui` — domyślny login = użytkownik z uid 1000.
- `debai-bc250-network`, metapakiety `debai-bc250` i `debai-kernel`.
- Ścieżki: wszystko w `/usr/bin`, `/usr/lib`, `/usr/share` (nic w
  `/usr/local` ani `/opt`).

Repozytorium: **płaskie repo apt jako GitHub Release `apt`** (decyzja
Cyryla: na razie release, później własny serwer). Kernel ma 124 MB, a GitHub
nie przyjmuje plików > 100 MB w repo i na Pages, za to w assetach release do
2 GB. Dzięki temu kernel jest w podpisanym indeksie jak każdy pakiet (autor
SkillFishOS obchodzi to pakietem-wrapperem pobierającym `.deb` w postinst).
Przeprowadzka na własny serwer = nowa wersja `debai-archive` z innym `URIs`.
- Klucz: ed25519 `A423197DD57D4D9C2F8EC6EE90DF6377A0970F15`
  („debAI-bc-250 APT archive”, bez e-maila), prywatny w
  `~/.local/share/debai-apt/gnupg` (bez hasła), **do skopiowania offline**.
  Publiczny: `packaging/apt/debai-archive-keyring.gpg`.
- `apt-repo/publish.sh` składa repo (`apt-ftparchive`, `InRelease`,
  `Release.gpg`), pomija `-dbg` (1,1 GB) i `linux-libc-dev`; `--upload`
  wysyła do release `apt` i kasuje stare assety.

Sprawdzone w czystym kontenerze `debian:trixie` (repo z `file:`): pełna
ścieżka `debai-archive` → `apt update` → `apt install debai-bc250
debai-kernel debai-bc250-network` przechodzi; Mesa 26.1.6 z backports;
usługi włączone; `bc250_smu` importuje się systemowym `python3`; `umr`
działa; `purge` sprząta `/etc`. `update-grub` w kontenerze się nie udaje
(brak `/boot/grub`) — oczekiwane.

**Opublikowane 2026-11-28**: release `apt`
(https://github.com/cyryllo/debAI-bc-250/releases/tag/apt), 10 pakietów.
Sprawdzone w czystym kontenerze z prawdziwego URL-a, poleceniami
z `docs/INSTALACJA.md`: `wget debai-archive.deb` → `apt install` →
`apt update` (InRelease i Packages z GitHuba, podpis OK, przekierowania OK) →
`apt install debai-bc250 debai-kernel` bez błędów i ostrzeżeń.

Zrzuty panelu webowego: z kontenera na laptopie (Playwright/Chromium), PL i EN,
w `docs/img/`, podpisane jako „nie z BC-250”. Zrzuty `debai-check` i panelu
z płyty — do zrobienia na BC-250 (`docs/img/README.md`).

## Krok 2: kernel 7.3.4-debai (2026-11-28)

Decyzje:
- **Waniliowy 7.3.4 z kernel.org**, nie linux-tkg i nie źródła Debiana.
  Wszystkie **49 łatek z `userpatches-350` wchodzą czysto** (`patch -F0`, bez
  fuzz) — linux-tkg nie jest do nich potrzebny.
- **Konfiguracja Debiana** z `linux-base-7.3.4+deb13-amd64`
  (`7.3.4-1~bpo13+1`; w backports obraz jest teraz podzielony na
  `linux-base-*` / `linux-binary-*` / `linux-modules-*`, config jest
  w `linux-base`, w `/usr/lib/modules/<wersja>/config`) + `debai-bc250.config`:
  `LOCALVERSION=-debai`, moduły podpisane jednorazowym kluczem z budowy,
  domyślny governor CPU `performance` (za autorem). Reszta = wybory Debiana:
  HZ 250, generyczne x86-64, bez BORE/-O3/znver2.
- Po `olddefconfig` z konfiguracji Debiana znika tylko 5 opcji istniejących
  wyłącznie z łatkami Debiana: binder jako moduł, lockdown przy Secure Boot,
  `SECURITY_PERF_EVENTS_RESTRICT`, domyślne IOMMU dla Intel iGPU, x32
  wyłączone domyślnie. Dla BC-250 bez znaczenia.
- Budowa w kontenerze `debian:trixie` (Dockerfile w `kernel/`) tym samym
  toolchainem co Debian: gcc 14.2.0-19, pahole 1.30, rustc 1.85.1
  (`CONFIG_RUST=y` jak u Debiana). Ten sam gcc jest na laptopie i będzie na
  płytce → DKMS (np. `nct6687`) się zgadza.
- Tarball sprawdzany podpisem `sha256sums.asc` (klucz kernel.org autosigner
  `B8868C80…89DA6B1`, pobierany przez WKD) i sumą SHA-256.
- Instalacja przez apt (`debai-kernel`); do repo idą tylko `linux-image`
  i `linux-headers` (nie `linux-libc-dev` — podmieniłby Debianowy — i nie
  `-dbg`). `apt-mark hold` niepotrzebny: aktualizacje kernela są nasze.
- `tsc=directsync` dodane do `base/grub/90-debai-bc250.cfg` dla obu kerneli:
  stockowe 6.12 parsuje `tsc=` i po cichu ignoruje nieznane wartości
  (sprawdzone w `tsc_setup`). `ppfeaturemask` zostaje `0xfff77ef7` (z
  OverDrive) — wspólna linia poleceń dla obu wpisów GRUB.
- `debai-check` pokazuje, czy działa kernel `-debai` czy stockowy.

Wynik budowy (2026-11-28): **zbudowany**, 21 min na 16 wątkach.
`linux-image-7.3.4-debai_7.3.4-1debai1` 124 MB, `linux-headers` 11 MB,
`-dbg` 1,1 GB, `linux-libc-dev`. Sprawdzone: `vermagic 7.3.4-debai`, moduły
podpisane, w `amdgpu` są wszystkie parametry `bc250_*` i `cs_eight_core_map`,
`amdgpu_smu_send_raw` w module, `CONFIG_SCHED_CLASS_EXT=y`. **Startuje
w QEMU/KVM** (busybox initrd) do userspace z `tsc=directsync`, `sched_ext`
obecny. Jedyne ostrzeżenie budowy: brak `rustfmt` (formatowanie bindgen,
nieszkodliwe; dodany do Dockerfile).

## Niesprawdzone / otwarte pytania

- **Nic nie było uruchomione na BC-250** (ani pakiety, ani kernel).
- Czy dołączony binarny `cyan-skillfish-governor` dobrze działa z dolnym
  punktem 1000 MHz (stockowy kernel).
- Czy zapis CU przez `umr` trzyma się na stockowym 6.12 (autor mierzył na
  swoim kernelu z wyłączonym GFXOFF w kodzie).
- Czy na stockowym kernelu TSC zostaje źródłem zegara (`debai-check`).
- Czy świeży Debian na BC-250 (przed naszymi pakietami, z GFXOFF) w ogóle
  stabilnie startuje — instrukcja ma obejście przez GRUB `e`.
- Panel: podpowiedź w CU „pierwsze 3 kolumny zablokowane” jest nieaktualna
  wobec `skillfish-cu` (każdą WGP da się wyłączyć) — do poprawy w `tuner.html`.
- `bc250memcfg` (zmiana VRAM) — w panelu odwołanie bez źródła;
  autor wskazuje https://github.com/fanoush/bc250_memcfg.
- `cyan-skillfish-governor` to binarka bez źródeł w repo.

## Następne kroki

1. ~~Publikacja release `apt`~~ — zrobione 2026-11-28.
2. **Test na BC-250** według `docs/INSTALACJA.md`: najpierw `debai-bc250` na
   stockowym kernelu, `sudo debai-check`; potem `debai-kernel`, restart,
   `uname -r`, `sudo debai-check`,
   `grep -a SCLK /sys/class/drm/card*/device/pp_od_clk_voltage` (ma być
   350–2230), `ls /sys/kernel/debug/dri/*/amdgpu_smu_send_raw`. Zrzuty
   z `docs/img/README.md`.
3. Po teście kernela: governor autora (`packages/skillfish-vf-governor`)
   zamiast `cyan-skillfish-governor`, krzywa 350–2200.
4. **Narzędzie `debai`** (CLI: status, CU, GPU, CPU, 8 rdzeni) na tym samym
   helperze co panel webowy.
5. Własny serwer apt (Cyryl) → nowa wersja `debai-archive`.
6. **ISO**: live-build na trixie, wzorowane na `iso/` autora, z naszymi
   pakietami z repo.
