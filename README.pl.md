# debai-250

*[English version: README.md](README.md)*

Minimalny, samodzielny build do uruchomienia stosu tuningowego AMD BC-250 na
**czystym Debianie 13**, bez reszty pipeline'u ISO/desktopu SkillFishOS.
Elementy:

0. **`base/`** — od tego zacznij. Debian 13 na **stockowym jądrze**: Mesa z
   trixie-backports (i nic więcej stamtąd), parametry amdgpu potrzebne
   BC-250, tabela ACPI P-states (cpufreq), odblokowanie 8 rdzeni, skrypt
   budujący `umr` (do 40 CU) oraz `debai-check`. Co ten wariant daje, a czego
   nie — zobacz `base/README.md`.
1. **`kernel/`** — krok drugi: waniliowy Linux 7.3.4 + 49 łatek BC-250
   z SkillFishOS (`kernel/patches/`, kopia ich `kernel-build/userpatches-350`) + konfiguracja Debiana dla
   7.3.4, budowany jako `.deb` w kontenerze `debian:trixie`; `uname -r` =
   `7.3.4-debai`. Stockowe jądro zostaje w GRUB jako zapasowe.
2. **`tuning/`** — stos sterowania CU/SMU/governorem GPU/wentylatorem
   (`skillfish-tuner-helper` + `bc250_smu_oc` + `skillfish-cu` +
   `cyan-skillfish-governor`), wydzielony z naprawionymi kilkoma realnymi
   błędami w okablowaniu (zobacz `tuning/README.md`) — oryginał miał trzy
   różne, wzajemnie niespójne ścieżki instalacji tego samego komponentu oraz
   brakującą zależność Pythona, przez którą usługa systemd do OC CPU
   wywaliłaby się przy starcie.
3. **`webui/`** — panel sterowania w przeglądarce (`skillfish-tunerd`),
   okrojony fork webowego dashboardu SkillFishOS zachowujący tylko moduł
   tunera, z dodanym ekranem logowania (oryginalna strona tunera go nie miała
   — polegała w całości na większej powłoce SPA, której tutaj nie używamy),
   plus mały panel podglądu/przełącznika Wake-on-LAN.
4. **`network/`** — trwały Wake-on-LAN: usługa systemd + reguła udev, które
   utrzymują włączone budzenie magic-packet na głównej karcie sieciowej mimo
   restartów (samo `ethtool -s wol g` nie przeżywa restartu). Ogólne — nie
   specyficzne dla BC-250 jak pozostałe trzy elementy.

Założenie sprzętowe dla `kernel/` i `tuning/`: płytka AMD BC-250. Nic tam nie
jest pod sprzęt ogólnego przeznaczenia — łatki jądra, komendy mailboksa SMU i
zapisy rejestrów CU/WGP są specyficzne dla BC-250. `webui/` i `network/` nie
mają takiego założenia.

## Kolejność instalacji

Na stockowym jądrze Debiana (zalecane na początek):

```sh
cd base   && sudo ./install.sh      # --enable-8core daje 8c/16t; potem restart
sudo ./build-umr.sh                 # potrzebne do 40 CU
cd ../tuning && sudo ./install.sh   # governor, CU, OC CPU, wentylatory; potem restart
sudo debai-check                    # stan maszyny
cd ../webui  && sudo ./install.sh   # opcjonalnie
cd ../network && sudo ./install.sh  # opcjonalnie
```

`kernel/` to krok drugi: `kernel/build.sh` na dowolnej maszynie z dockerem,
potem `sudo kernel/install.sh out/` na płytce. Jeszcze nie uruchomione na
BC-250 — zacznij od stockowego jądra.

Szczegóły, niezaspokojone tu zależności zewnętrzne (`umr`, opcjonalnie
`vkpeak`, oraz nierozwiązane odwołanie do `bc250memcfg`) i kroki weryfikacji
— zobacz `README.md` w każdym z podkatalogów (na razie tylko po angielsku).

Domyślnie bez środowiska graficznego (headless) — panel webowy ma być
otwierany z innego urządzenia w sieci LAN, nie na samej maszynie. Zobacz
`docs/kde-optional.md`, jeśli później zechcesz lokalny pulpit; nie jest on
potrzebny do niczego innego tutaj.

## Co celowo nie zostało przeniesione z SkillFishOS

- Pipeline ISO/live-build, kreatory pierwszego uruchomienia, natywne aplikacje
  Qt, sklep z aplikacjami, stos AI/Ollama, zdalny pulpit/terminal, ZeroTier i
  reguły automatyczne — nic z tego nie jest potrzebne do "samego jądra i
  tunera", a pominięcie tego utrzymuje ten katalog małym i łatwym do
  ogarnięcia. (Wake-on-LAN *jest* przeniesiony, w `network/` — zobacz wyżej.)
- Mechanizm dystrybucji jądra przez GitHub Releases — nieistotny dla
  pojedynczej prywatnej maszyny; buduje się raz i instaluje `.deb`
  bezpośrednio.
- Model zaufania polkit bez hasła dla `skillfish-tuner-helper` **jest**
  przeniesiony bez zmian — to nadal projekt pod prywatną maszynę, nie coś do
  postawienia w sieci, której w pełni nie ufasz.
