import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:startrail/main.dart';
import 'package:startrail/journal.dart';
import 'package:startrail/week.dart';
import 'widget_test.dart' show Memory;

void main() {
  test('calendar boundaries, UTC instants, archived and separate units', () {
    final now = DateTime(2027, 1, 2, 18);
    final week = Week([
      Orbit('读', Kind.reading, 100)
          .advance(30, '', DateTime(2026, 12, 26, 23, 59))
          .advance(2, '', DateTime(2026, 12, 27).toUtc())
          .advance(3, '', DateTime(2027, 1, 2))
          .change(archived: true),
      Orbit(
        '做',
        Kind.project,
        100,
      ).advance(7, '', now).advance(50, '', DateTime(2027, 1, 3)),
      Orbit('走', Kind.daily, 3).advance(1, '', now),
    ], now.toUtc());
    expect(week.days.values, [1, 0, 0, 0, 0, 0, 3]);
    expect(week.totals, {Kind.reading: 5, Kind.project: 7, Kind.daily: 1});
  });
  test('seven distinct local dates across DST and leap day', () {
    for (final end in [
      DateTime(2026, 3, 10),
      DateTime(2026, 11, 3),
      DateTime(2024, 3, 2),
    ]) {
      var o = Orbit('路', Kind.daily, 7);
      for (int i = 6; i >= 0; i--) {
        o = o.advance(
          1,
          '',
          DateTime(end.year, end.month, end.day - i, 23, 59).toUtc(),
        );
      }
      expect(Week([o], end).days.values, List.filled(7, 1));
    }
  });
  testWidgets('footprints reflects undo and zero on narrow large text', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 740);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final store = Memory()
      ..data = [Orbit('灯塔', Kind.reading, 8).advance(4, '', DateTime.now())];
    await t.pumpWidget(Startrail(open: () async => store));
    await t.pumpAndSettle();
    Future<void> tap(Finder f) async {
      await t.ensureVisible(f);
      await t.tap(f);
      await t.pumpAndSettle();
    }

    await tap(find.text('足迹'));
    expect(find.text('阅读 4 页'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('推进 1 次')), findsOneWidget);
    await tap(find.text('轨道'));
    await tap(find.byTooltip('管理灯塔'));
    await tap(find.text('撤回上次推进'));
    await tap(find.text('确认撤回'));
    await tap(find.text('足迹'));
    expect(find.text('阅读 0 页'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('推进 0 次')), findsNWidgets(7));
  });
}
