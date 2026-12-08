import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khatam/data/shop_repository.dart';
import 'package:khatam/data/shop_store.dart';
import 'package:khatam/domain/reorder.dart';
import 'package:khatam/domain/shop.dart';
import 'package:khatam/main.dart';
import 'package:khatam/ui/settings_screen.dart';

/// The real widget tree over a shop held in memory, on a fixed Tuesday.
/// `ShopRepository.unavailable()` keeps the tests off the storage plugin.
Future<ShopStore> pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(420, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final store = ShopStore(
    ShopRepository.unavailable(),
    clock: () => DateTime(2026, 12, 8, 19, 30),
  );
  await tester.pumpWidget(KhatamApp(store: store));
  await tester.pumpAndSettle();
  return store;
}

void main() {
  testWidgets('an empty shop offers the example, which fills the list', (
    tester,
  ) async {
    final store = await pumpApp(tester);
    expect(find.text('No items yet'), findsOneWidget);
    expect(find.textContaining('no storage'), findsNothing);

    await tester.tap(find.text('Try the example shop'));
    await tester.pumpAndSettle();

    expect(find.text('Next beat: Thu 10 Dec (in 2 days)'), findsOneWidget);
    final runsOut = store.plan.withVerdict(Verdict.runsOut).length;
    expect(runsOut, greaterThan(0));
    expect(
      find.text('Runs out before the order arrives ($runsOut)'),
      findsOneWidget,
    );
    expect(find.text('Copy the buy list'), findsOneWidget);
    expect(find.textContaining('no storage'), findsOneWidget);
  });

  testWidgets('add an item, log a count and a sale, and it reaches the list', (
    tester,
  ) async {
    final store = await pumpApp(tester);

    // Items tab → Add item.
    await tester.tap(find.text('Items'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add item'));
    await tester.pumpAndSettle();
    final fields = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(fields.at(0), 'Coffee 3-in-1');
    await tester.enterText(fields.at(1), 'sachet');
    await tester.enterText(fields.at(2), '0');
    await tester.pumpAndSettle();
    expect(find.text('1 or more'), findsOneWidget);
    await tester.enterText(fields.at(2), '30');
    await tester.enterText(fields.at(3), '7.50');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(store.shop.skus.single.packSize, 30);
    expect(store.shop.skus.single.costMinor, 750);
    expect(find.text('Coffee 3-in-1'), findsOneWidget);

    // Daily log: yesterday's closing count, then today's sales.
    await tester.tap(find.text('Daily log'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Previous day'));
    await tester.pumpAndSettle();
    expect(find.textContaining('yesterday'), findsOneWidget);

    Future<void> logLine(String kind, String qty) async {
      await tester.tap(find.byType(DropdownMenu<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Coffee 3-in-1').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(kind));
      await tester.enterText(find.widgetWithText(TextField, 'Quantity'), qty);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Add to log'));
      await tester.pumpAndSettle();
    }

    await logLine('Counted', '40');
    await tester.tap(find.byTooltip('Next day'));
    await tester.pumpAndSettle();
    await logLine('Sold', '35');
    expect(find.text('sold 35'), findsOneWidget);
    expect(store.shop.entries.map((e) => e.kind), [
      LogKind.counted,
      LogKind.sold,
    ]);

    // A new shop's beat is today, with goods tomorrow. 5 left, selling 17.5
    // a day: runs out before tomorrow's delivery.
    await tester.tap(find.text('Buy list'));
    await tester.pumpAndSettle();
    expect(find.text('Runs out before the order arrives (1)'), findsOneWidget);
    final p = store.plan.items.single;
    expect(p.stock.onHand, 5);
    expect(p.rate.days, 2);
    // Must last 0 + 1 + 7 + 2 = 10 days: 35 / 2 × 10 = 175, less 5 = 170
    // → 6 packs of 30 = 180, at ₹7.50 = ₹1,350.
    expect(p.needUnits, 175);
    expect(p.orderUnits, 180);
    expect(find.text('Order 6 packs of 30 = 180 sachet'), findsOneWidget);
    expect(find.text('₹1,350'), findsOneWidget);
  });

  testWidgets('beat settings move the dates on the list', (tester) async {
    final store = await pumpApp(tester);
    await store.loadSample();
    await tester.tap(find.text('Beat'));
    await tester.pumpAndSettle();
    expect(find.text('Next beat: Thu 10 Dec 2026'), findsOneWidget);
    await tester.tap(find.byTooltip('More Lead time (days)'));
    await tester.pumpAndSettle();
    expect(store.shop.settings.leadTimeDays, 2);
    expect(store.plan.arrives, store.plan.beat + 2);

    await tester.scrollUntilVisible(
      find.text('What this app does not do'),
      300,
      scrollable: find
          .descendant(
            of: find.byType(SettingsScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.textContaining('It does not forecast'), findsOneWidget);
  });
}
