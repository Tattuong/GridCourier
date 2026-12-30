import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_gridcourier/activity.dart';
import 'package:app_gridcourier/wallet.dart';
import 'package:app_gridcourier/config.dart';
import 'package:app_gridcourier/main.dart';
import 'factory_test.dart' show Memory, FakePlay, tap;

void main() {
  test(
    'Every map is solvable within fuel and rewards first deliveries only',
    () async {
      final w = Wallet(Memory());
      for (final d in maps) {
        final steps = [
          ...d.path(0, d.parcel).skip(1),
          ...d.path(d.parcel, d.gate).skip(1),
        ];
        expect(steps.length, d.par);
        expect(d.fuel, greaterThanOrEqualTo(d.par));
        for (int pass = 0; pass < 2; pass++) {
          await loadRoute(w, d.level);
          expect(await move(w, -1), isFalse);
          for (final step in steps) {
            expect(await move(w, step), true);
          }
          expect(complete(d, trail(w)), true);
          expect(w.value('best${d.level}'), d.par);
        }
        expect(w.coins, (d.level + 1) * 2);
      }
    },
  );
  testWidgets('First action offline, save state and return', (t) async {
    final box = Memory();
    final w = Wallet(box);
    await initialize(w);
    await t.pumpWidget(Root(w, FakePlay(w)));
    await t.pump();
    final d = maps.first;
    final tile = d.path(0, d.parcel)[1];
    await tap(t, find.byKey(ValueKey('tile$tile')));
    expect(trail(Wallet(box)), [0, tile]);
    await t.scrollUntilVisible(
      find.text('Undo'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tap(t, find.text('Undo'));
    expect(trail(w), [0]);
    await t.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('Every shop option applies and can be toggled off and reused', (
    t,
  ) async {
    t.view.physicalSize = const Size(340, 715);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final w = Wallet(Memory());
    await initialize(w);
    final p = FakePlay(w);
    await w.deliver(packs.keys.last, 'credit');
    await t.pumpWidget(Root(w, p));
    await t.pumpAndSettle();
    for (final item in Item.values) {
      await tap(t, find.byKey(const Key('coin-shop')));
      await tap(
        t,
        find.text(switch (item.category) {
          Category.skin => 'Vans',
          Category.theme => 'Colors',
          Category.wallpaper => 'Scenes',
          Category.tools => 'Tools',
        }).last,
      );
      final target = find.byKey(ValueKey(item.name));
      if (target.evaluate().isEmpty) {
        await t.scrollUntilVisible(
          target,
          100,
          scrollable: find.byType(Scrollable).last,
        );
      }
      await tap(t, target);
      expect(w.active(item), true);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.byType(Home), findsOneWidget);
      final balance = w.coins;
      await w.apply(item);
      await t.pump();
      expect(w.active(item), false);
      await w.apply(item);
      await t.pump();
      expect(w.coins, balance);
    }
    await w.resetLook();
    await t.pump();
    expect(w.active(Item.rare), false);
    await t.pumpWidget(const SizedBox.shrink());
  });
}
