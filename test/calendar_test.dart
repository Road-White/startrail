import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:startrail/main.dart';
import 'package:startrail/journal.dart';
import 'widget_test.dart' show Memory;

void main() {
  test("local midnight follows calendar and offset changes", () {
    for (final start in [
      DateTime(2026, 3, 8),
      DateTime(2026, 11, 1),
      DateTime(2027, 12, 31),
    ]) {
      final end = nextLocalMidnight(start);
      expect(end, DateTime(start.year, start.month, start.day + 1));
      expect(
        end.difference(start),
        const Duration(days: 1) + start.timeZoneOffset - end.timeZoneOffset,
      );
      expect(sameDay(start.toUtc(), start), isTrue);
      expect(sameDay(end.toUtc(), start), isFalse);
    }
  });
  testWidgets(
    'foreground midnight changes year, stars and suggestions without edits',
    (t) async {
      await t.binding.setSurfaceSize(const Size(600, 1400));
      addTearDown(() => t.binding.setSurfaceSize(null));
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      var now = DateTime(2027, 12, 31, 23, 59, 55);
      final original = [
        Orbit('已读', Kind.reading, 5).advance(1, '', now),
        Orbit('待看', Kind.reading, 2),
      ];
      final store = Memory()..data = original;
      await t.pumpWidget(
        Startrail(open: () async => store, now: () => now.toUtc()),
      );
      await t.pumpAndSettle();
      expect(find.textContaining('2027.12.31'), findsOneWidget);
      expect(find.text('今日点亮  1  颗星'), findsOneWidget);
      double y(String name) => t.getTopLeft(find.text(name)).dy;
      expect(y('待看'), lessThan(y('已读')));
      now = DateTime(2028);
      await t.pump(const Duration(seconds: 5));
      expect(find.textContaining('2028.01.01'), findsOneWidget);
      expect(find.text('今日点亮  0  颗星'), findsOneWidget);
      expect(y('已读'), lessThan(y('待看')));
      expect(store.data, same(original));
    },
  );
  testWidgets(
    'resume rolls the calendar window without losing search or scroll',
    (t) async {
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      var now = DateTime(2026, 3, 8, 12);
      final original = [
        Orbit(
          '阅读计划',
          Kind.reading,
          9,
        ).advance(3, '原文', DateTime(2026, 3, 2, 12)).advance(2, '补充', now),
      ];
      final store = Memory()..data = original;
      await t.pumpWidget(Startrail(open: () async => store, now: () => now));
      await t.pumpAndSettle();
      await t.tap(find.text('足迹'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), '原文');
      await t.pumpAndSettle();
      expect(find.text('阅读 5 页'), findsOneWidget);
      final scroll = t
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      scroll.jumpTo(24);
      await t.pumpAndSettle();
      final before = scroll.pixels;
      expect(before, greaterThan(0));
      final header = find.textContaining('STARTRAIL');
      final old = t.widget(header);
      now = DateTime(2026, 3, 8, 13);
      await t.pump(const Duration(minutes: 6));
      expect(t.widget(header), same(old));
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      now = DateTime(2026, 3, 9, 8);
      await t.pump(const Duration(hours: 20));
      expect(find.text('阅读 5 页'), findsOneWidget);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(find.text('阅读 2 页'), findsOneWidget);
      expect(find.text('找到 1 条足迹'), findsOneWidget);
      expect(
        t.widget<TextField>(find.byType(TextField)).controller!.text,
        '原文',
      );
      expect(scroll.pixels, before);
      expect(store.data, same(original));
    },
  );
}
