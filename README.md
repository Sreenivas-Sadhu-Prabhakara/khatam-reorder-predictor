# Khatam — Reorder Predictor for kirana shops and sari-sari stores

From the shop's own daily sales log, Khatam works out **days of cover** for every item and
prints a **"buy before next beat" list** sized to the distributor's lead time and pack size —
not a fancy forecast. An offline Flutter app; everything stays on the phone.

Explainer site: **https://sreenivas-sadhu-prabhakara.github.io/khatam-reorder-predictor/** ·
part of [Open MSME](https://sreenivas-sadhu-prabhakara.github.io/openmsme/) (MSME-116).

## What it does

- **Daily stock log.** Per item and day: units *sold*, units *received*, or a shelf
  *count* (closing stock). Type lines in, or paste `date, item, quantity[, kind]` from a
  billing app or spreadsheet — every bad line is reported by number and nothing is
  half-imported.
- **Stock on hand** = latest shelf count + receipts since − sales since (or receipts − sales
  from zero if never counted). If the log sold more than it had, the item shows 0 and asks
  for a count instead of showing a negative.
- **Daily rate** = units sold in the last *N* days (default 28) ÷ *N*. An item whose log is
  younger than *N* days is averaged over its own days.
- **Days of cover** = on hand ÷ daily rate, with the date it runs out.
- **The buy list.** Order on the next beat = rate × (days to the beat + lead time + days
  between beats + safety days) − on hand, rounded **up** to whole distributor packs. Items
  that run out before the order even arrives go to the top; items holding more than *k*
  beats of stock (default 4) are flagged *overstocked — skip*. Optional cost price per unit
  gives an estimated order value. Copy as a tick-list or as a CSV of every item.
- **Example shop** to try the app with: eight made-up items with four weeks of sales.

## Who it's for

Kirana shops (India) and sari-sari stores and small groceries (Philippines) tracking 50–300
core items that are bought on a weekly FMCG beat or a distributor run, and that today
reorder from memory while the salesman waits — so fast movers run out between visits and
slow movers pile up.

## The rules it implements

No regulation applies to this internal stock tool, and it implements none. The rules are
operational and are all in [`lib/domain/reorder.dart`](lib/domain/reorder.dart):

| Rule | Definition |
| --- | --- |
| Next beat | First day ≥ today on the cycle *anchor + k × interval* (today, if today is a beat day) |
| Stock on hand | Latest closing count + receipts − sales on later days; never negative (flagged instead) |
| Daily rate | Sold in window ÷ window days; window = min(*N*, days since the item's first log line) |
| Horizon | (next beat − today) + lead time + beat interval + safety days |
| Need | ⌈rate × horizon⌉ units |
| Order | need − on hand, rounded up to a whole number of packs; 0 if not short |
| Runs out first | on hand ÷ rate < days until the order arrives |
| Overstocked | not ordering, and on hand ÷ rate > overstock beats × beat interval |
| Money | integer paise / centavos; cost × units, no floating point |

All decisions compare integers (cross-multiplied); days of cover is computed as a fraction
only for display, and is rounded *down* so 0.96 days never shows as 1.0.

Worked example (also a test, `test/buy_list_test.dart`): on Tue 8 Dec with a Thursday beat,
next-day delivery, weekly interval and 2 safety days, stock bought must last 12 days. Biscuits
selling 10/day with 20 on hand need 120, are 100 short, and order 5 cases of 24 = 120; with 2
days of cover against 3 days to delivery they are flagged *runs out before the order arrives*.

## Install and run

Flutter 3.44 or newer (Dart 3.12).

```sh
flutter pub get
flutter run                  # on a connected Android phone or emulator
flutter test                 # reorder rule, log, importers, storage format, screens
flutter analyze
dart format --output=none --set-exit-if-changed .

flutter build apk --release
```

Only the Android platform folder is committed. For iOS, run `flutter create --platforms=ios .`
first. To try it in a browser, `flutter create --platforms=web .` then `flutter run -d chrome`
— note that Flutter's web engine itself downloads its Roboto/Noto fonts from Google's font
CDN, so the browser build is for trying the app out; the phone build makes no network calls.

### Layout

```
lib/domain/  pure Dart, no Flutter imports (a test enforces it): days, money, quantities,
             the shop model + storage format, the reorder rule, the buy list text/CSV,
             the paste importers
lib/data/    shared_preferences storage, the ChangeNotifier store, the example shop
lib/ui/      four tabs: Buy list · Daily log · Items · Beat settings
test/        unit tests per domain rule + widget tests of the full flow
docs/        the explainer site published with GitHub Pages
```

One dependency beyond Flutter: `shared_preferences`, to keep the one JSON document
(key `khatam.shop.v1`) on the device. The Android release manifest requests no permissions.

## Scope and accuracy — what it does NOT do

- **Not a forecast.** The rate is a plain average of logged sales. Festivals, promotions,
  paydays, weather and season are not adjusted for.
- **Stock-outs depress the rate.** Days when the shelf was empty count as days with no
  sales, so an item that keeps running out looks slower than it is. The *runs out first*
  flag is the hint to raise its safety days. (Judgement call: excluding zero-stock days
  needs a day-by-day stock reconstruction that the log's occasional counts can't support
  reliably, so it was left out rather than guessed.)
- **A shelf count is closing stock.** Sales and receipts logged on the same day as a count
  are taken as already inside it; log a count at the end of the day.
- **Orders placed but not yet delivered are not tracked.** Log goods as *received* when
  they arrive; don't re-run the list between placing an order and receiving it.
- **One beat per shop.** Several distributors with different beat days, minimum order
  values, schemes and free-goods offers are out of scope. Pack size is the only rounding.
- **Whole units only.** Loose goods must be logged in a whole unit (e.g. 1 kg bags or
  grams).
- **No expiry, batch or FEFO handling**, no supplier prices history, no GST/VAT.
- **No direct billing-app integration**; paste an export. **Never sends an order.**
- **No cloud backup and no sync.** One phone. Copy the CSV now and then.
- **English-only interface.** Dates are shown as `Tue 8 Dec`; the paste format uses
  ISO dates (`2026-12-08`).

MIT licensed — see [LICENSE](LICENSE).
