# Architektura

Serwer decyduje o wszystkim, klient tylko wyświetla i prosi. `src/` to kopia skryptów z Roblox Studio.

| Plik | Rola |
|---|---|
| `Shared/GameConfig`, `Shared/MonetizationConfig` | liczby balansu, produkty i ich ID |
| `Shared/ModelBuilder` | modele 3D z prostych części |
| `PigeonCrew/Main.server` | start serwera, wejścia i wyjścia graczy |
| `PigeonCrew/Core` | sesje, zdalne akcje, limit 10 żądań/s |
| `PigeonCrew/DataManager` | zapis, blokada sesji, autozapis co 75–105 s |
| `PigeonCrew/MapBuilder` | mapa: plac, 5 dzielnic, 50 działek |
| `PlotSystem`, `PigeonSystem`, `CombatSystem`, `BossSystem`, `RainSystem` | zasady gry |
| `SecretSystem` | ukryte gołębie, portal, dostęp do Secret Shopu |
| `CodeSystem`, `MonetizationServer`, `Leaderboards` | kody, zakupy, tablice wyników |
| `Client/ClientMain`, `HUD`, `Panels`, `UIKit`, `Movement` | ekran i sterowanie |
| `Client/Icons` | ikonki 3D z części, bez wgrywania obrazków |
| `Client/ClientAnimatorLOD` | jedyna pętla animacji |

## Zasady
- **Zdalne akcje:** jeden `RemoteFunction` `Action`. Serwer sprawdza typy, dystans, ceny, limity i własność.
- **Dane:** klucz `User_<id>`. Profil otwiera tylko jeden serwer naraz. `BindToClose` zapisuje wszystkich.
- **Zakupy:** paragon jest potwierdzany dopiero po udanym zapisie i nigdy nie daje nagrody drugi raz.
- **Wydajność:** streaming 128/384, brak animacji na serwerze, ruch gołębi i maszyn tylko do 130 studów od kamery (balony do 450), cząsteczki do 100.

## Narzędzia (otwarte Studio z włączonym MCP, tryb Edit)
```
python tools/sync.py        # wgrywa src/ do Studio
python tools/build_map.py   # buduje mapę od nowa
python tools/test.py        # 70 testów serwera na sztucznej bazie
```
Po zmianie w `MapBuilder` lub `ModelBuilder` uruchom oba pierwsze. Ręczne zmiany wewnątrz `Workspace.PigeonCrewMap` znikną przy przebudowie mapy.
