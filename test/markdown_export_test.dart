import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:startrail/main.dart';
import 'package:startrail/journal.dart';
import 'package:startrail/markdown_export.dart';
import 'widget_test.dart' show Memory;

void main() {
  final now = DateTime.parse('2026-08-01T01:00:00+08:00');
  test('literal Unicode notes, stable ties and explicit UTC', () {
    final o = Orbit('灯*塔[1]\n#', Kind.reading, 3);
    expect(orbitMarkdown(o), contains('暂无推进记录'));
    final text = orbitMarkdown(
      o.advance(1, '🌟\r\n<img>\r# x', now).advance(2, '末' * 240, now),
    );
    expect(utf8.decode(utf8.encode(text)), text);
    expect(text, startsWith(r'# 灯\*塔\[1\] \#'));
    expect(text, contains('阅读 · 3/3 页 · 已完成'));
    expect(text, contains('2026-07-31T17:00:00.000Z'));
    expect(text, contains('    🌟\n    <img>\n    # x'));
    expect(text, endsWith('${"末" * 240}\n'));
  });
  testWidgets(
    'archived preview cancels safely, retries clipboard failure and copies only this orbit',
    (t) async {
      t.view.physicalSize = const Size(320, 740);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 1.4;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final o = Orbit(
        '灯塔',
        Kind.reading,
        4,
      ).advance(2, '星' * 240, now).change(archived: true);
      final original = [o, Orbit('另一条', Kind.daily, 1)];
      final store = Memory()..data = original;
      final calls = <String>[];
      final messenger = t.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          calls.add(call.arguments['text'] as String);
          if (calls.length == 1) throw PlatformException(code: 'denied');
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await t.pumpWidget(Startrail(open: () async => store));
      await t.pumpAndSettle();
      Future<void> tap(Finder f) async {
        await t.ensureVisible(f);
        await t.tap(f);
        await t.pumpAndSettle();
      }

      Future<void> preview() async {
        await tap(find.byTooltip('管理灯塔'));
        await tap(find.text('导出 Markdown'));
        expect(find.text(orbitMarkdown(o)), findsOneWidget);
      }

      await tap(find.text('轨道'));
      await preview();
      await tap(find.byType(CloseButton));
      expect(calls, isEmpty);
      expect(store.data, same(original));
      await preview();
      await tap(find.text('复制 Markdown'));
      expect(find.text('复制失败，请重试'), findsOneWidget);
      await tap(find.text('复制 Markdown'));
      expect(find.text('已复制到剪贴板'), findsOneWidget);
      expect(calls, [orbitMarkdown(o), orbitMarkdown(o)]);
      expect(calls.last, isNot(contains('另一条')));
      expect(store.data, same(original));
    },
  );
}
