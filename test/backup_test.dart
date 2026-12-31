import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:startrail/main.dart';
import 'package:startrail/backup.dart';
import 'package:startrail/journal.dart';
import 'widget_test.dart' show Memory;

class TestStore extends Memory {
  @override
  Future<void> restoreEmpty(List<Orbit> list) async {
    check(data.isEmpty);
    await save(list);
  }
}

void main() {
  final data = [
    Orbit('夜读', Kind.reading, 4)
        .advance(2, '🌙\n你好', DateTime.utc(2026, 2, 1, 0, 0, 0, 1, 2))
        .change(archived: true),
    Orbit('旅行', Kind.daily, 2),
  ];
  final raw = backupText(data);
  test(
    'reject altered schema, conflicting keys, invalid values, dates, sizes',
    () {
      expect(backupText(parseBackup(raw)), raw);
      for (final s in [
        '{}',
        '{',
        journalJson([]),
        raw.replaceFirst('"version":1', '"version":2'),
        raw.replaceFirst('"version":1', '"version":1.0'),
        raw.replaceFirst('{', '{"version":1,'),
        raw.replaceFirst('{', '{"extra":0,'),
        raw.replaceFirst('true', '1'),
        raw.replaceFirst('reading', 'book'),
        raw.replaceFirst('02-01', '02-30'),
        raw.replaceFirst('"amount":2', '"amount":5'),
        raw.replaceFirst('"goal":4', '"goal":4.0'),
        raw.replaceFirst('夜读', '星' * 61),
        raw.replaceFirst('你好', 'a' * 241),
        '月' * 180000,
      ]) {
        expect(() => parseBackup(s), throwsFormatException);
      }
      expect(
        () => backupText(List.filled(4000, data.first)),
        throwsFormatException,
      );
    },
  );

  test(
    'atomic disk restore, reopen, reject nonempty or corrupt file and failed write',
    () async {
      final dir = await Directory.systemTemp.createTemp('startrail-backup-');
      addTearDown(() => dir.delete(recursive: true));
      final f = File('${dir.path}/state.json');
      final journal = Journal(f);
      await journal.restoreEmpty(parseBackup(raw));
      expect(backupText(await Journal(f).read()), raw);
      for (final text in [raw, '{', '{"version":1,"orbits":[],"unknown":0}']) {
        await f.writeAsString(text);
        await expectLater(
          journal.restoreEmpty([data.last]),
          throwsFormatException,
        );
        expect(await f.readAsString(), text);
      }
      await journal.save([]);
      await Directory('${f.path}.pending').create();
      await expectLater(
        journal.restoreEmpty(data),
        throwsA(isA<FileSystemException>()),
      );
      expect(await Journal(f).read(), isEmpty);
    },
  );

  testWidgets(
    'manual preview, cancel, failed save, confirm, explicit copy only',
    (t) async {
      t.view.physicalSize = const Size(320, 740);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 1.4;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final store = TestStore();
      final writes = <String>[];
      int reads = 0;
      final m = t.binding.defaultBinaryMessenger;
      m.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          writes.add(call.arguments['text'] as String);
        }
        if (call.method == 'Clipboard.getData') reads++;
        return null;
      });
      addTearDown(
        () => m.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await t.pumpWidget(Startrail(open: () async => store));
      await t.pumpAndSettle();
      Future<void> tap(Finder f) async {
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      final entry = find.byTooltip('备份与恢复');
      await tap(find.text('轨道'));
      await tap(entry);
      await t.enterText(find.byType(TextField), '{}');
      await tap(find.text('检查备份'));
      expect(find.textContaining('请粘贴星轨'), findsOneWidget);
      Future<void> preview() async {
        await t.enterText(find.byType(TextField), raw);
        await tap(find.text('检查备份'));
        expect(find.textContaining('2 条轨道 · 1 次推进'), findsOneWidget);
      }

      await preview();
      await tap(find.text('取消'));
      expect(store.data, isEmpty);
      store.fail = true;
      await preview();
      await tap(find.text('确认恢复'));
      expect(store.data, isEmpty);
      expect(find.textContaining('无法恢复'), findsOneWidget);
      store.fail = false;
      await tap(entry);
      await preview();
      await tap(find.text('确认恢复'));
      expect(backupText(store.data), raw);
      await tap(find.text("轨道"));
      await tap(entry);
      expect(find.byType(TextField), findsNothing);
      expect(writes, isEmpty);
      expect(reads, 0);
      await tap(find.text('复制完整备份'));
      expect(writes, [raw]);
      expect(find.textContaining('已复制'), findsOneWidget);
    },
  );
}
