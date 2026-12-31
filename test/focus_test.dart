import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:startrail/main.dart';
import 'package:startrail/focus.dart';
import 'widget_test.dart' show Memory;

class FakeStore extends FocusStore {
  FakeStore() : super(() => throw StateError('unexpected disk access'));
  DateTime? end;
  int writes = 0;
  bool broken = false, fail = false;
  Completer<void>? gate;
  @override
  Future<DateTime?> read() async {
    if (broken) throw const FormatException();
    return end;
  }

  @override
  Future<void> save(DateTime? value) async {
    writes++;
    await gate?.future;
    if (fail) throw const FileSystemException();
    end = value;
  }
}

void main() {
  final start = DateTime.utc(2027, 1, 1, 23, 55);
  test(
    'deadline survives disk reopen, interrupted write, clear and corrupt file',
    () async {
      final dir = await Directory.systemTemp.createTemp('star-clock-');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/fresh/support/focus-v1.txt');
      FocusStore open() => FocusStore(() async => file);
      expect(await open().read(), isNull);
      await open().save(start.toLocal());
      expect(await open().read(), start);
      final block = await Directory('${file.path}.pending').create();
      await expectLater(open().save(null), throwsA(isA<FileSystemException>()));
      expect(await open().read(), start);
      await block.delete();
      await open().save(null);
      expect(await open().read(), isNull);
      const bad = '2027-02-30T12:00:00.000Z';
      await file.writeAsString(bad);
      await expectLater(open().read(), throwsFormatException);
      final clock = FocusClock(open(), () => start);
      addTearDown(clock.dispose);
      await clock.reload();
      expect(clock.unreadable, isTrue);
      await clock.start(10);
      await clock.clear();
      expect(await file.readAsString(), bad);
    },
  );
  testWidgets('single writer, failed start, dispose during save', (t) async {
    final store = FakeStore()..fail = true;
    final clock = FocusClock(store, () => start);
    await clock.reload();
    await clock.start(45);
    expect(clock.seconds, isNull);
    expect(clock.error, isNotNull);
    store.fail = false;
    store.gate = Completer<void>();
    final saving = clock.start(25);
    await clock.start(10);
    expect(store.writes, 2);
    clock.dispose();
    store.gate!.complete();
    await saving;
    expect(store.end, start.add(const Duration(minutes: 25)));
  });
  testWidgets(
    'home to focus, pause and resume, restart expired, never writes progress',
    (t) async {
      t.view.physicalSize = const Size(320, 740);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final journal = Memory();
      final original = journal.data;
      final store = FakeStore();
      var now = start;
      Future<void> launch() async {
        await t.pumpWidget(
          Startrail(
            key: UniqueKey(),
            open: () async => journal,
            focus: store,
            now: () => now,
          ),
        );
        await t.pumpAndSettle();
      }

      Future<void> tap(String label) async {
        final f = find.text(label);
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await launch();
      await tap('专注星钟');
      await tap('开始 10 分钟');
      expect(find.text('10:00'), findsOneWidget);
      now = start.add(const Duration(seconds: 61, milliseconds: 800));
      await t.pump(const Duration(seconds: 1));
      expect(find.text('08:59'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('08:59'), findsOneWidget);
      await launch();
      await tap('08:59');
      await tap('取消专注');
      await tap('继续专注');
      expect(store.writes, 1);
      await tap('取消专注');
      await tap('确认取消');
      expect(store.end, isNull);
      await tap('开始 45 分钟');
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      now = now.add(const Duration(hours: 2));
      await t.pump(const Duration(seconds: 3));
      expect(find.text('45:00'), findsOneWidget);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(find.text('时间到'), findsOneWidget);
      await launch();
      await tap('时间到');
      store.fail = true;
      await tap('结束本次专注');
      expect(find.textContaining('保存失败'), findsOneWidget);
      expect(store.end, isNotNull);
      store.fail = false;
      await tap('结束本次专注');
      expect(store.end, isNull);
      expect(journal.data, same(original));
    },
  );
  testWidgets('unreadable clock prevents overwrite and allows retry', (
    t,
  ) async {
    final store = FakeStore()..broken = true;
    await t.pumpWidget(Startrail(open: () async => Memory(), focus: store));
    await t.pumpAndSettle();
    await t.tap(find.text('星钟异常'));
    await t.pumpAndSettle();
    expect(find.text('开始 25 分钟'), findsNothing);
    store.broken = false;
    await t.tap(find.text('重新读取'));
    await t.pumpAndSettle();
    expect(find.text('开始 25 分钟'), findsOneWidget);
    expect(store.writes, 0);
  });
}
