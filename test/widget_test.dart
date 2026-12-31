import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:startrail/main.dart';
import 'package:startrail/journal.dart';

class Memory extends Journal {
  Memory() : super(File('unused'));
  List<Orbit> data = [];
  bool fail = false;
  @override
  Future<List<Orbit>> read() async => data;
  @override
  Future<void> save(List<Orbit> list) async {
    if (fail) throw const FileSystemException();
    data = list;
  }
}

void main() {
  final now = DateTime(2026, 8, 1, 14);
  test('validates bounds and preserves past entries on undo', () {
    final o = Orbit('灯塔', Kind.reading, 4).advance(1, '一', now);
    expect(() => o.advance(4, '', now), throwsFormatException);
    expect(() => o.advance(0, '', now), throwsFormatException);
    expect(() => o.change(goal: 0), throwsFormatException);
    expect(
      () => o.change(archived: true).advance(1, '', now),
      throwsFormatException,
    );
    expect(() => Orbit('  ', Kind.project, 1), throwsFormatException);
    final full = o.advance(3, '二', now);
    expect(full.open, false);
    expect(full.undo().done, 1);
    expect(full.undo().log.single.note, '一');
  });
  test('today prioritizes neglected activities with a three item cap', () {
    final a = Orbit('a', Kind.project, 3);
    final b = a.change(name: 'b');
    final c = a.change(name: 'c');
    final d = a.change(name: 'd');
    expect(suggestions([a.advance(1, '', now), b, c, d], now), [b, c, d]);
    expect(
      suggestions([a.change(archived: true), b.advance(3, '', now)], now),
      isEmpty,
    );
  });
  test('reopen after interrupted write, reject corrupt journal', () async {
    final dir = await Directory.systemTemp.createTemp('startrail-fixture');
    addTearDown(() => dir.delete(recursive: true));
    final f = File('${dir.path}/state.json');
    final o = Orbit(
      '阅读',
      Kind.reading,
      20,
    ).advance(7, '月亮🌙', now).change(archived: true);
    await Journal(f).save([o]);
    await File('${f.path}.pending').writeAsString('{');
    final restored = (await Journal(f).read()).single;
    expect(restored.done, 7);
    expect(restored.archived, true);
    expect(restored.log.single.note, '月亮🌙');
    expect(restored.log.single.when, now);
    await f.writeAsString('{}');
    await expectLater(Journal(f).read(), throwsFormatException);
    expect(await f.readAsString(), '{}');
  });
  testWidgets('narrow dark home create, finish, review, undo and restore', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 720);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final store = Memory();
    await t.pumpWidget(Startrail(open: () async => store));
    await t.pumpAndSettle();
    Future<void> tap(Finder f) async {
      await t.ensureVisible(f.first);
      await t.pumpAndSettle();
      await t.tap(f.first);
      await t.pumpAndSettle();
    }

    await tap(find.byTooltip('新建轨道'));
    await t.enterText(find.byType(TextFormField).first, '灯塔');
    await t.enterText(find.byType(TextFormField).last, '2');
    await tap(find.text('开启轨道'));
    expect(store.data.single.goal, 2);
    await tap(find.text('推进'));
    await t.enterText(find.byType(TextFormField).first, '2');
    await t.enterText(find.byType(TextFormField).last, '新的航线');
    await tap(find.text('点亮一颗星'));
    expect(store.data.single.done, 2);
    await tap(find.text('足迹'));
    expect(find.text('新的航线'), findsOneWidget);
    await tap(find.text('轨道'));
    await tap(find.byTooltip('管理灯塔'));
    await tap(find.text('撤回上次推进'));
    await tap(find.text('确认撤回'));
    expect(store.data.single.done, 0);
    await tap(find.byTooltip('管理灯塔'));
    await tap(find.text('归档'));
    expect(store.data.single.archived, true);
    await tap(find.byTooltip('管理灯塔'));
    await tap(find.text('恢复'));
    expect(store.data.single.open, true);
    await tap(find.byTooltip('管理灯塔'));
    await tap(find.text('编辑'));
    await t.enterText(find.byType(TextFormField).first, '灯塔计划');
    await tap(find.text('保存修改'));
    expect(store.data.single.name, '灯塔计划');
    store.fail = true;
    await tap(find.text('推进'));
    await tap(find.text('点亮一颗星'));
    expect(store.data.single.done, 0);
    expect(find.textContaining('保存失败'), findsOneWidget);
  });
  testWidgets('large text and narrow cards', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 740);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    t.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final store = Memory()..data = [Orbit('沿着风向寻找下一座灯塔', Kind.daily, 999999)];
    await t.pumpWidget(Startrail(open: () async => store));
    await t.pumpAndSettle();
    expect(find.text('推进'), findsOneWidget);
  });
}
