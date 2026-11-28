# Instalacja od zera: czysty Debian 13 na BC-250

*[English version](INSTALL.en.md)*

Od pustego dysku do BC-250 z 40 CU, governorem GPU i panelem w przeglądarce.
Zajmuje to około 30–45 minut, z czego większość to instalator Debiana.

> **Wersja testowa.** Pakiety są sprawdzone w czystym Debianie 13
> w kontenerze, ale nie były jeszcze uruchamiane na prawdziwej BC-250. Jeśli
> coś pójdzie inaczej niż tu opisano, zgłoś to w
> [Issues](https://github.com/cyryllo/debAI-bc-250/issues) i dołącz wynik
> `sudo debai-check`.

## Spis

1. [Czego potrzebujesz](#1-czego-potrzebujesz)
2. [BIOS płyty](#2-bios-płyty)
3. [Pendrive z Debianem 13](#3-pendrive-z-debianem-13)
4. [Instalator Debiana](#4-instalator-debiana)
5. [Pierwsze uruchomienie](#5-pierwsze-uruchomienie)
6. [Dodanie repozytorium debAI](#6-dodanie-repozytorium-debai)
7. [Instalacja pakietów BC-250](#7-instalacja-pakietów-bc-250)
8. [Sprawdzenie](#8-sprawdzenie)
9. [Opcje: kernel, 8 rdzeni, Wake-on-LAN](#9-opcje)
10. [Aktualizacje i usuwanie](#10-aktualizacje-i-usuwanie)
11. [Gdy coś nie działa](#11-gdy-coś-nie-działa)

## 1. Czego potrzebujesz

- **BC-250** z zasilaniem i **aktywnym chłodzeniem**: radiator płyty jest
  pasywny i bez nawiewu płyta się przegrzeje.
- Dysk (NVMe/SATA, ile pozwala płyta), **monitor** na wyjściu płyty,
  klawiatura USB.
- **Kabel sieciowy**: instalator i apt pobierają pakiety z internetu.
- Pendrive **≥ 2 GB** (zostanie wyczyszczony) i drugi komputer, żeby go
  przygotować.

## 2. BIOS płyty

- **IOMMU: wyłączone.** Na BC-250 jest zepsute. Domyślnie jest wyłączone;
  zmieniaj to tylko wtedy, gdy ktoś wcześniej to włączył (na zmodowanym BIOS-ie
  z menu chipsetu).
- **Secure Boot:** firmware BC-250 go nie ma, więc nie ma czego wyłączać.
  (Gdyby był włączony, kernel odrzuciłby tabelę ACPI odpowiedzialną za
  cpufreq.)
- **Start z USB:** wybierz pendrive w menu startu albo ustaw go jako
  pierwszy w kolejności.
- Podział pamięci na VRAM (UMA) zostaw na razie domyślny. Zmienia się go
  narzędziem [bc250_memcfg](https://github.com/fanoush/bc250_memcfg), którego
  jeszcze nie pakujemy.

## 3. Pendrive z Debianem 13

1. Pobierz **netinst amd64** Debiana 13 ze strony
   <https://www.debian.org/distrib/netinst> (plik
   `debian-13.x.x-amd64-netinst.iso`). Obraz zawiera już firmware dla GPU AMD.
2. Nagraj go na pendrive:
   - Linux: `sudo dd if=debian-13.*-amd64-netinst.iso of=/dev/sdX bs=4M status=progress conv=fsync`
     (`/dev/sdX` to pendrive, a nie Twój dysk: sprawdź przez `lsblk`),
   - Windows / macOS: [balenaEtcher](https://etcher.balena.io/) albo
     [Rufus](https://rufus.ie/) (tryb DD).

## 4. Instalator Debiana

Uruchom BC-250 z pendrive'a i wybierz **Graphical install** albo **Install**.
Prawie wszystko może zostać domyślne. Ważne są cztery miejsca:

| Ekran | Co wybrać | Dlaczego |
|---|---|---|
| **Hasło roota** | **zostaw puste** (dwa razy Enter) | twoje konto dostanie wtedy `sudo`, a wszystkie polecenia niżej go używają |
| **Konto użytkownika** | twoje imię, login i hasło | tym loginem zalogujesz się też do panelu w przeglądarce |
| **Partycjonowanie** | *Z przewodnikiem – użyj całego dysku*, wszystko na jednej partycji | najprościej; nic tu nie wymaga osobnych partycji |
| **Wybór oprogramowania** | ✅ **serwer SSH**, ✅ **standardowe narzędzia systemowe**; środowisko graficzne według uznania (niżej) | SSH pozwala robić resztę z innego komputera |

Środowisko graficzne:
- **Do grania i pracy na płycie:** zaznacz *Debian desktop environment* oraz
  **KDE Plasma**.
- **Jako serwer (AI, sterowanie z sieci):** odznacz *Debian desktop
  environment*. Panelem steruje się wtedy z przeglądarki na innym komputerze.

Na końcu instalator zapyta o GRUB. Odpowiedz **Tak** i wybierz dysk,
na który instalujesz system. Potem wyjmij pendrive i uruchom ponownie.

## 5. Pierwsze uruchomienie

Zaloguj się na płycie albo przez SSH z innego komputera:
`ssh twój-login@<adres-płyty>` (adres sprawdzisz poleceniem `ip -br a` na
płycie albo w routerze).

Najpierw zaktualizuj system:

```sh
sudo apt update
sudo apt full-upgrade -y
```

> **Ustawiłeś jednak hasło roota?** Wtedy twoje konto nie ma `sudo`. Napraw to
> tak: `su -`, potem `apt install sudo`, `usermod -aG sudo twój-login`,
> `exit`, a na koniec wyloguj się i zaloguj ponownie.

## 6. Dodanie repozytorium debAI

Jeden pakiet, `debai-archive`, dodaje nasze repozytorium razem z kluczem
podpisu, Debian **trixie-backports** oraz ustawienie, które bierze
z backports tylko Mesę (Mesa 25.0 z trixie nie obsługuje GPU BC-250 w RADV).

```sh
wget https://github.com/cyryllo/debAI-bc-250/releases/download/apt/debai-archive.deb
sudo apt install ./debai-archive.deb
sudo apt update
```

`apt update` powinno teraz pokazać `trixie-backports` i adres
`github.com/cyryllo/debAI-bc-250`.

> Jeśli wcześniej sam dodałeś trixie-backports, apt ostrzeże, że źródło jest
> skonfigurowane dwa razy. To nieszkodliwe, ale możesz usunąć swój wpis.

## 7. Instalacja pakietów BC-250

```sh
sudo apt install debai-bc250
```

Instalują się:
- **Mesa 26.x z backports** (Vulkan/RADV dla BC-250) i firmware GPU,
- **parametry kernela** dla BC-250, zapisane w
  `/etc/default/grub.d/90-debai-bc250.cfg`: wyłączony GFXOFF, włączony
  OverDrive, limity pamięci GPU, `tsc=directsync`,
- **tabela ACPI P-states**, dzięki której CPU dostaje cpufreq (bez niej
  rdzenie stoją na ~1400 MHz nawet bez obciążenia),
- **40 CU** przy każdym starcie (`skillfish-cu` + `umr`),
- **governor GPU**, który dobiera zegar i napięcie do obciążenia,
- **moduł wentylatorów** (`nct6683`),
- **panel w przeglądarce** na porcie 8443.

Podkręcanie CPU jest zainstalowane, ale **wyłączone**. Włączasz je sam, gdy
już wiesz, że płyta jest stabilna (zobacz [NARZEDZIA.md](NARZEDZIA.md#oc-cpu)).

Teraz uruchom ponownie, żeby załadować parametry kernela i tabelę ACPI:

```sh
sudo reboot
```

## 8. Sprawdzenie

```sh
sudo debai-check
```

`debai-check` niczego nie zmienia: wypisuje po jednej linii na każdą
funkcję, z oznaczeniem **OK**, **WARN** (działa, ale nie tak, jak powinno)
albo **FAIL** (nie działa) i podpowiedzią, co zrobić. Opis wszystkich linii
znajdziesz w [NARZEDZIA.md](NARZEDZIA.md#debai-check).

> 📷 **Zrzut do zrobienia:** `img/debai-check-stock.png` — wynik
> `sudo debai-check` po tym kroku, na stockowym kernelu.

Panel w przeglądarce otworzysz z dowolnego komputera w sieci:
**`https://<adres-płyty>:8443/`**. Przeglądarka ostrzeże przed
certyfikatem, bo jest wygenerowany na płycie; zaakceptuj go. Zaloguj się
loginem i hasłem z instalatora.

## 9. Opcje

### Kernel 7.3.4-debai (zalecany po sprawdzeniu, że baza działa)

Daje pełny zakres zegara GPU (350–2230 MHz zamiast 1000–2000), poprawkę TSC
i poprawki GPU wbudowane w sterownik.

```sh
sudo apt install debai-kernel
sudo reboot
uname -r            # powinno być 7.3.4-debai
sudo debai-check
```

GRUB uruchamia teraz domyślnie `7.3.4-debai`. **Stockowy kernel Debiana
zostaje** w menu GRUB → *Opcje zaawansowane dla Debian GNU/Linux*. Jeśli nowy
kernel nie wystartuje, wybierz tam stockowy i usuń nowy (punkt 11).

Governor sam przełącza krzywą, gdy zmieniasz kernel: 1000–2000 MHz na
stockowym, 350–2230 MHz na debai.

### 8 rdzeni / 16 wątków

BC-250 ma 8 rdzeni, z których 2 są wyłączone programowo (maska `0x77`).
Odblokowanie zapisuje maskę `0xFF` przez SMU przy starcie i robi jeden
**dodatkowy, automatyczny restart po każdym zimnym starcie** (po odcięciu
zasilania maska się kasuje). Narzędzie odmówi zapisu, jeśli maska jest inna
niż `0x77`, bo to mogłoby oznaczać naprawdę uszkodzone rdzenie.

```sh
sudo touch /etc/skillfish/core-unlock.abilitato
sudo reboot
nproc               # powinno być 16
```

Wyłączenie: `sudo rm /etc/skillfish/core-unlock.abilitato`, a potem wyłącz
płytę i odetnij zasilanie.

### Wake-on-LAN

```sh
sudo apt install debai-bc250-network
```

Wake-on-LAN musi być też dozwolone w BIOS-ie, inaczej płyta nie wstanie
z wyłączenia.

## 10. Aktualizacje i usuwanie

Aktualizacje przychodzą razem z resztą systemu:

```sh
sudo apt update && sudo apt upgrade
```

Usunięcie wszystkiego (stockowy kernel i Mesa zostają):

```sh
sudo apt purge debai-bc250 debai-bc250-base debai-bc250-tuning debai-bc250-webui \
               debai-bc250-network debai-kernel linux-image-7.3.4-debai linux-headers-7.3.4-debai umr
sudo apt purge debai-archive      # na końcu: usuwa też źródła apt
sudo apt update
```

## 11. Gdy coś nie działa

**Przy pierwszym starcie świeżego Debiana (przed punktem 7) obraz zamarza
albo płyta się wiesza.** Prawdopodobnie winny jest GFXOFF, który wyłączają
dopiero nasze pakiety. Przy starcie, w menu GRUB, naciśnij `e`, na końcu
linii zaczynającej się od `linux` dopisz
`amdgpu.ppfeaturemask=0xfff77ef7` i naciśnij `F10`. Potem zainstaluj
`debai-bc250` (punkty 6–7): ustawi to na stałe.

**Kernel 7.3.4-debai nie startuje.** W GRUB wybierz *Opcje zaawansowane* →
stockowy kernel (`6.12…`), a potem:
`sudo apt purge debai-kernel linux-image-7.3.4-debai linux-headers-7.3.4-debai`.
Zgłoś to w Issues i dołącz zdjęcie ekranu.

**`debai-check`: „Compute Units 24/40” albo „skillfish-cu has not run
yet”.** Sprawdź `systemctl status skillfish-cu` i `journalctl -b -u skillfish-cu`.

**`debai-check`: „no cpufreq”.** Tabela ACPI nie została wczytana. Sprawdź
`debai-acpi-pstates status`; włączysz ją przez `sudo debai-acpi-pstates enable`
i restart.

**`apt update`: błąd podpisu albo 404 dla debAI.** Sprawdź, czy
`/etc/apt/sources.list.d/debai.sources` wskazuje na
`https://github.com/cyryllo/debAI-bc-250/releases/download/apt/`. Jeśli
problem nie mija, zgłoś go.
