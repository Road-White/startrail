import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:startrail/main.dart';
import 'package:startrail/journal.dart';
import 'widget_test.dart' show Memory;

void main() {
  test(
    'normalizes case, line breaks and full-width spaces while preserving emoji',
    () {
      expect(searchKey('　Étoile\n  中文　🌟  '), 'étoile 中文 🌟');
      expect(searchKey('　 \t'), '');
    },
  );
  testWidgets(
    'search archived notes and titles, clear and scroll without writing',
    (t) async {
      t.view.physicalSize = const Size(320, 740);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final now = DateTime.now();
      final note = '${"星" * 230}🌙\n  API';
      var orbit = Orbit('Flutter 入门', Kind.reading, 90);
      for (int i = 0; i < 16; i++) {
        orbit = orbit.advance(1, '第$i节', now.subtract(Duration(days: 10 + i)));
      }
      final original = [
        orbit
            .advance(2, note, now.subtract(const Duration(minutes: 1)))
            .change(archived: true),
        Orbit('日记', Kind.daily, 2).advance(1, '走路', now),
      ];
      final store = Memory()..data = original;
      await t.pumpWidget(Startrail(open: () async => store));
      await t.pumpAndSettle();
      await t.tap(find.text('足迹'));
      await t.pumpAndSettle();
      final field = find.byType(TextField);
      await t.scrollUntilVisible(
        field,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      Future<void> type(String s) async {
        await t.ensureVisible(field);
        await t.enterText(field, s);
        await t.pumpAndSettle();
      }

      await type('　🌙　api ');
      expect(find.text('找到 1 条足迹'), findsOneWidget);
      expect(find.text(note), findsOneWidget);
      await t.drag(find.byType(ListView), const Offset(0, 200));
      await t.pumpAndSettle();
      expect(find.text('日常 1 次'), findsOneWidget);
      await type('不存在');
      expect(find.text('没有匹配的足迹'), findsOneWidget);
      await type('　 ');
      expect(find.text('走路'), findsOneWidget);
      await type('FlUtTeR');
      expect(find.text('找到 17 条足迹'), findsOneWidget);
      await t.testTextInput.receiveAction(TextInputAction.search);
      await t.pumpAndSettle();
      final list = find.byType(ListView);
      await t.scrollUntilVisible(
        find.text('第15节'),
        250,
        scrollable: find
            .descendant(of: list, matching: find.byType(Scrollable))
            .first,
      );
      await t.pumpAndSettle();
      expect(find.text('第15节'), findsOneWidget);
      await t.scrollUntilVisible(
        field,
        -250,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      await t.ensureVisible(field);
      await t.tap(find.byTooltip('清除搜索'));
      await t.pumpAndSettle();
      expect(find.text('走路'), findsOneWidget);
      expect(store.data, same(original));
    },
  );
  testWidgets(
    'undo removes match while overall stats reflect all remaining entries',
    (t) async {
      final now = DateTime.now();
      final store = Memory()
        ..data = [
          Orbit(
            '光',
            Kind.reading,
            5,
          ).advance(2, '起点', now).advance(1, '终点', now),
        ];
      await t.pumpWidget(Startrail(open: () async => store));
      await t.pumpAndSettle();
      Future<void> tap(Finder f) async {
        await t.ensureVisible(f);
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tap(find.text('足迹'));
      await t.enterText(find.byType(TextField), '终点');
      await t.pumpAndSettle();
      expect(find.text('找到 1 条足迹'), findsOneWidget);
      expect(find.text('阅读 3 页'), findsOneWidget);
      await tap(find.text('轨道'));
      await tap(find.byTooltip('管理光'));
      await tap(find.text('撤回上次推进'));
      await tap(find.text('确认撤回'));
      await tap(find.text('足迹'));
      expect(find.text('没有匹配的足迹'), findsOneWidget);
      expect(find.text('阅读 2 页'), findsOneWidget);
    },
  );
}
