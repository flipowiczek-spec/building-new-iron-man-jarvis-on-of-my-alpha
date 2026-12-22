# Monetyzacja

Wklej ID z Creator Hub w `ReplicatedStorage.Shared.MonetizationConfig` (pole `id`, teraz `0`). Dopóki `id = 0`, zakup działa tylko jako symulacja w Studio.

| Game Pass | Cena R$ | Cena w Secret Shopie | Klucz |
|---|---|---|---|
| Auto-Collect | 99 | 69 | `AutoCollect` |
| Turbo Hatch | 149 | 99 | `TurboHatch` |
| VIP Jet Dash | 149 | 99 | `VIPJetDash` |
| Auto-Shield | 199 | 139 | `AutoShield` |
| Golden Baguette | 249 | 179 | `GoldenBaguette` |
| 2x Crumbs | 399 | 279 | `DoubleCrumbs` |

**Secret Shop:** w Robloxie jeden pass ma jedną cenę, więc tańsza wersja to drugi pass o tym samym działaniu. Utwórz 6 dodatkowych passów z cenami z trzeciej kolumny, ich ID wklej w pole `saleId` i nie zaznaczaj przy nich „Listed”, żeby nie były widoczne na stronie gry. Serwer sprzedaje je tylko graczowi, który znalazł wszystkie ukryte gołębie i stoi przy sklepie. Kto ma jedną wersję, nie kupi w grze drugiej.

| Developer Product | Cena R$ | Klucz |
|---|---|---|
| Instant Wash | 19 | `InstantWash` |
| Safe Toast Ticket | 39 | `SafeToastTicket` |
| Mutation Reroll | 49 | `MutationReroll` |
| Daily Skin 1–5 | po 49 | `DailySkin1` do `DailySkin5` |
| Crumbs Pack S / M / L | 49 / 149 / 399 | `CrumbsS`, `CrumbsM`, `CrumbsL` |
| 5 Boss Pizza Tokens | 79 | `BossTokenPack5` |
| Server Croissant Rain | 99 | `ServerCroissantRain` |
| Extra Plot Expansion | 129 | `ExtraPlotExpansion` |
| Server 2x Luck (15 min) | 149 | `ServerLuck15` |
| Spawn Boss Now | 199 | `SpawnBossNow` |

## Przed włączeniem zakupów
- Serwer prywatny 100 R$, maksymalnie 50 graczy.
- **Free Trials wyłączone** przy każdym passie. Kod i tak ignoruje okres próbny.
- W ankiecie dojrzałości zaznacz płatne losowe przedmioty. Szanse są pokazane w panelach Boxes (przycisk ODDS DETAILS), Mega Toaster i Reroll.
- Gdzie prawo ogranicza płatną losowość, gra nie sprzedaje produktów z `random = true`. Sprawdź to w Test > Player Emulator.

## Kody
URL GitHub Raw do `docs/promo_codes.json` wklej na górze `ServerScriptService.PigeonCrew.CodeSystem` i włącz Allow HTTP Requests. Nagroda jest stała: 1 Street Box i 250 okruchów. Plik jest publiczny, więc nowy kod dodawaj dopiero w dniu ogłoszenia.
