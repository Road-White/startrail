import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'sky.dart';

class FocusStore {
  FocusStore(this.open);
  final Future<File> Function() open;

  Future<DateTime?> read() async {
    final file = await open();
    final String text;
    try {
      text = await file.readAsString();
    } on PathNotFoundException {
      return null;
    }
    if (text == 'idle') return null;
    final end = DateTime.parse(text);
    if (!end.isUtc || end.toIso8601String() != text) {
      throw const FormatException();
    }
    return end;
  }

  Future<void> save(DateTime? end) async {
    final file = await open();
    await file.parent.create(recursive: true);
    final pending = File('${file.path}.pending');
    await pending.writeAsString(
      end?.toUtc().toIso8601String() ?? 'idle',
      flush: true,
    );
    await pending.rename(file.path);
  }
}

const durations = [10, 25, 45];

class FocusClock extends ChangeNotifier with WidgetsBindingObserver {
  FocusClock(this.store, this.now) {
    WidgetsBinding.instance.addObserver(this);
  }
  final FocusStore store;
  final DateTime Function() now;
  DateTime? _end;
  Timer? _timer;
  bool _disposed = false;
  bool busy = false, unreadable = false;
  String? error;
  int? seconds;
  String get display {
    final s = seconds;
    if (s == null) return '专注星钟';
    if (s == 0) return '时间到';
    return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
  }

  void _refresh() {
    if (_disposed) return;
    _timer?.cancel();
    final left = _end?.difference(now()).inMicroseconds;
    seconds = left == null
        ? null
        : left <= 0
        ? 0
        : (left + 999999) ~/ 1000000;
    if ((seconds ?? 0) > 0 &&
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      _timer = Timer(const Duration(seconds: 1), _refresh);
    }
    notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refresh();
    } else {
      _timer?.cancel();
    }
  }

  Future<void> reload() => _apply(store.read, true);
  Future<void> start(int minutes) async {
    if (_end != null || unreadable || !durations.contains(minutes)) return;
    await _write(now().toUtc().add(Duration(minutes: minutes)));
  }

  Future<void> clear() async {
    if (_end != null && !unreadable) await _write(null);
  }

  Future<void> _write(DateTime? end) => _apply(() async {
    await store.save(end);
    return end;
  }, false);

  Future<void> _apply(Future<DateTime?> Function() change, bool reading) async {
    if (busy || _disposed) return;
    busy = true;
    error = null;
    notifyListeners();
    try {
      _end = await change();
      unreadable = false;
    } catch (_) {
      unreadable = reading;
      error = reading ? '无法读取星钟，已保留原文件。' : '保存失败，星钟状态未改变，请重试。';
    } finally {
      busy = false;
      _refresh();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

class FocusButton extends StatelessWidget {
  const FocusButton(this.clock, {super.key});
  final FocusClock clock;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: clock,
    builder: (context, _) => TextButton.icon(
      icon: const Icon(Icons.timer_outlined, size: 20),
      label: Text(clock.unreadable ? '星钟异常' : clock.display),
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => FocusPage(clock)),
      ),
    ),
  );
}

class FocusPage extends StatelessWidget {
  const FocusPage(this.clock, {super.key});
  final FocusClock clock;

  Future<void> cancel(BuildContext context) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        scrollable: true,
        title: const Text('取消本次专注？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('继续专注'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('确认取消'),
          ),
        ],
      ),
    );
    if (yes == true && context.mounted && (clock.seconds ?? 0) > 0) {
      await clock.clear();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('专注星钟')),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: clock,
        builder: (context, _) {
          final s = clock.seconds;
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: panel,
                  borderRadius: BorderRadius.circular(26),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.auto_awesome_rounded,
                      color: gold,
                      size: 38,
                    ),
                    const SizedBox(height: 16),
                    if (!clock.unreadable)
                      Semantics(
                        liveRegion: s == 0,
                        child: Text(
                          s == null ? '留一点时间给自己' : clock.display,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: gold,
                            fontWeight: FontWeight.bold,
                            fontSize: s == null ? 20 : 36,
                          ),
                        ),
                      ),
                    if (s == 0) const Text('休息一下吧。想记下收获时，可以回到轨道手动推进。'),
                    if (clock.error != null)
                      Semantics(liveRegion: true, child: Text(clock.error!)),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              if (clock.unreadable)
                FilledButton(
                  onPressed: clock.busy ? null : clock.reload,
                  child: const Text('重新读取'),
                )
              else if (s == null)
                for (final minutes in durations)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: FilledButton.tonal(
                      onPressed: clock.busy ? null : () => clock.start(minutes),
                      child: Text('开始 $minutes 分钟'),
                    ),
                  )
              else if (s > 0)
                OutlinedButton(
                  onPressed: clock.busy ? null : () => cancel(context),
                  child: const Text('取消专注'),
                )
              else
                FilledButton(
                  onPressed: clock.busy ? null : clock.clear,
                  child: const Text('结束本次专注'),
                ),
              const SizedBox(height: 18),
              const Text(
                '仅在应用内显示时间到，不发送后台通知，也不会自动记录推进。离开或重启后仍按原截止时间计算，调整系统时间会影响倒计时。',
                style: TextStyle(color: muted),
              ),
            ],
          );
        },
      ),
    ),
  );
}
