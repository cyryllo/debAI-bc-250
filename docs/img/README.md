# Zrzuty ekranu

Zasada: tylko prawdziwe zrzuty, bez makiet. Zrzuty z komputera testowego są
podpisane w dokumentach jako takie.

## Są (z komputera testowego, nie z BC-250)

Panel w przeglądarce uruchomiony z naszych pakietów w czystym Debianie 13
(kontener), zrzuty z Chromium bez okna, 1280 px, motyw ciemny. Wygląd jest
taki sam jak na płycie, ale liczby nie (0 aktywnych CU, mapa rdzeni Ryzena
8700G).

| Plik (`-pl` / `-en`) | Co |
|---|---|
| `webui-login` | ekran logowania |
| `webui-tuner` | cały panel po zalogowaniu |
| `webui-cpu`, `webui-gpu`, `webui-cu`, `webui-coremap`, `webui-fan` | pojedyncze panele |

## Do zrobienia na BC-250

Po zrobieniu zrzutu wrzuć plik tutaj i zamień w dokumentach linię
„📷 Zrzut do zrobienia” na `![opis](img/nazwa.png)`.

| Plik | Co ma być widać | Gdzie |
|---|---|---|
| `debai-check-stock.png` | `sudo debai-check` po instalacji `debai-bc250`, stockowy kernel 6.12 | INSTALACJA §8, INSTALL §8 |
| `debai-check-debai-kernel.png` | `sudo debai-check` na 7.3.4-debai, z 8 rdzeniami | NARZEDZIA, TOOLS |
| `webui-*-pl.png`, `webui-*-en.png` | te same panele co wyżej, ale z płyty (40 CU, prawdziwe zegary) | zastępują obecne |

Terminal: ciemne tło, okno ~100 kolumn. Panel: okno przeglądarki ~1280 px.
