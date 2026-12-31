import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:startrail/journal.dart';
import 'package:startrail/main.dart';

void main() {
  testWidgets('reading progress and note survive a fresh app and journal', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('startrail-reading-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/startrail.json');
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Future<void> launch() async {
      await tester.pumpWidget(Startrail(open: () async => Journal(file)));
      await tester.pumpAndSettle();
    }

    // Widget test time is virtual. Yield to actual file I/O until the
    // requested UI state arrives, with a bound even if a write fails.
    Future<void> waitFor(String label) async {
      for (var i = 0; i < 100; i++) {
        if (find.textContaining(label).hitTestable().evaluate().isNotEmpty) {
          break;
        }
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      expect(find.textContaining(label).hitTestable(), findsOneWidget);
    }

    Future<void> tap(String text) async {
      final target = find.text(text);
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    const title = '读懂一个概念';
    const note = '读完一小节并用自己的话记一句理解：队列先进先出。';
    final fields = find.byType(TextFormField);
    await launch();
    await waitFor("读一本想读的书");
    expect(file.existsSync(), isFalse);
    expect(find.text(title), findsNothing);
    await tap('读一本想读的书');
    await tester.enterText(fields.first, title);
    await tester.enterText(fields.last, '12');
    await tap('开启轨道');
    await waitFor('0 / 12 页');
    await tap('推进');
    await tester.enterText(fields.first, '3');
    await tester.enterText(fields.last, note);
    await tap('点亮一颗星');
    await waitFor('3 / 12 页');
    expect(file.existsSync(), isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await launch();
    await waitFor('3 / 12 页');
    expect(find.text(title), findsOneWidget);
    expect(find.textContaining('累计 1 次推进'), findsOneWidget);
    await tap('足迹');
    expect(find.text(note), findsOneWidget);
    expect(find.textContaining('+3 页'), findsOneWidget);
  });
}
