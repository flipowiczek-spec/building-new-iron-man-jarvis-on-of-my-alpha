# Pigeon Crew: opis gry

**Pomysł:** zbierasz stado gołębi, które zarabiają okruchy na Twojej działce, i pilnujesz łupu przed sąsiadami. Serwer do 50 osób, sterowanie pod telefon, teksty w grze po angielsku.

**Styl:** cukierkowe miasteczko. Gładkie, nasycone kolory, plac z wielką pizzą, domki, balony, chorągiewki. Kolory mapy są na górze `MapBuilder`, kolory interfejsu w `UIKit.Colors`.

## Pętla gry
1. Gołębie na służbie dają okruchy do kopca na działce (naliczanie co 2 s, pojemność ograniczona).
2. Wejście na żółte pole zbiera kopiec.
3. Okruchy kupują pudełka, tosty i ulepszenia.
4. Rebirth zeruje okruchy i stado (zostaje 1 gołąb), ale na stałe podnosi dochód o +50%.

Start: 50 okruchów i 1 gołąb Common. Pierwsze pudełka Street kosztują 25, 40, 60 i 80, potem 100. Pierwszy Rebirth kosztuje 8000, w symulacji wypada po ok. 5,6 min. Nikt nie dostaje za darmo boostów premium ani próbnych Game Passów.

## Pudełka (szanse w %)
| Pudełko | Cena | Common | Uncommon | Rare | Epic | Legendary | Secret |
|---|---|---|---|---|---|---|---|
| Street | 100 | 60 | 27 | 10 | 2,5 | 0,4 | 0,1 |
| Golden | 3 000 | 20 | 38 | 28 | 11,5 | 2,3 | 0,2 |
| Cyber | 30 000 | 0 | 20 | 43 | 28 | 8,5 | 0,5 |

Serwerowe 2x Luck podwaja Epic, Legendary i Secret kosztem najniższych rzadkości.

## Mega Toster
65% na mutację, 35% na `Burnt` (dochód x0,25, czyszczony w Bird Bath). Mutacje: Toasted x1,5, Buttered x2, Jammy x3, Golden x5, Cosmic x10. Kolejny tost nigdy nie pogarsza mutacji, a Reroll zawsze daje lepszą.

## Walka i wydarzenia
- **Kradzież:** 20% niezebranego łupu, przytrzymanie 2,5 s, potem trzeba donieść łup do siebie. Gołębi nie da się ukraść.
- **Tarcza:** 45 s, odnowienie 90 s. **Bagietka:** odrzut, odzyskanie łupu i nagroda za poszukiwanego.
- **Deszcz rogalików:** co 6 min 40 sztuk, na serwerze prywatnym co 4 min 54 sztuki.
- **Bossowie:** co 10 min, na zmianę, 900 HP razy liczba graczy do potęgi 0,9, limit 4 min. Każdy ma ochronę, którą zdejmuje jego zadanie. Potem przez 20 s można go bić i zadanie zaczyna się od nowa. Czerwone kręgi pokazują, gdzie spadnie cios.

| Boss | Zadanie |
|---|---|
| Angry Baker | rozbij bagietką gorące piece |
| Jelly Queen | rozdepcz wszystkie małe galaretki |
| Robo Toaster | wchodź na świecące pola po kolei |
| Captain Seagull | zanieś chlebowe bomby do armaty, żeby spadł na ziemię |

Zrobione zadanie zabiera bossowi 10% HP. Nagrody: 2 lub 3 tokeny i okruchy dla każdego, kto pomógł.

## Sekrety
- **7 ukrytych gołębi** na mapie: za stoiskiem z pudełkami, za Mega Tosterem, za domkami, za działkami Harbor Docks, za drzewem w Neon Alley, na końcu ulicy Old Town i u stóp wzgórza. Każdy daje raz 100 okruchów, postęp się zapisuje.
- Po znalezieniu wszystkich otwiera się **portal** za Bird Bath. Prowadzi na szczyt największego balonu, do **Secret Shopu** z tańszymi Game Passami.
- Dotknięcie Mega Tostera wyrzuca tosty, rakieta na stacji ulepszeń startuje, a kaczka w Bird Bath podskakuje.

## Ulepszenia
Plot Slots (4 do 10, z rozszerzeniem 12), Loot Cap, Shield Tech, Baguette Power, Croissant Magnet, Sneaky Hands, Toaster Luck (za Boss Pizza Tokens).

Wszystkie liczby: `src/ReplicatedStorage/Shared/GameConfig.luau`.
