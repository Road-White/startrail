import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'editor.dart';
import 'journal.dart';
import 'backup.dart';
import 'markdown_export.dart';
import 'sky.dart';
import 'focus.dart';
import 'week.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    Startrail(
      focus: FocusStore(
        () async => File(
          '${(await getApplicationSupportDirectory()).path}/focus-v1.txt',
        ),
      ),
      open: () async => Journal(
        File('${(await getApplicationSupportDirectory()).path}/startrail.json'),
      ),
    ),
  );
}

class Startrail extends StatelessWidget {
  const Startrail({
    super.key,
    required this.open,
    this.focus,
    this.now = DateTime.now,
  });
  final FocusStore? focus;
  final DateTime Function() now;
  final Future<Journal> Function() open;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: '星轨',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: night,
      colorScheme: const ColorScheme.dark(
        primary: gold,
        onPrimary: night,
        surface: panel,
        onSurface: Colors.white,
        secondary: Color(0xffb0a1ff),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: night,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 52),
          textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
      ),
    ),
    home: Home(open: open, focus: focus, now: now),
  );
}

class Home extends StatefulWidget {
  const Home({
    super.key,
    required this.open,
    this.focus,
    this.now = DateTime.now,
  });
  final FocusStore? focus;
  final DateTime Function() now;
  final Future<Journal> Function() open;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  Timer? _calendarTimer;
  late (int, int, int, Duration, String) _calendar;

  (int, int, int, Duration, String) _key(DateTime d) =>
      (d.year, d.month, d.day, d.timeZoneOffset, d.timeZoneName);

  void _checkCalendar() {
    _calendarTimer?.cancel();
    final now = widget.now().toLocal();
    final key = _key(now);
    if (key != _calendar) {
      setState(() => _calendar = key);
    }
    // Also notice clock or zone changes while the app stays in front.
    const interval = Duration(minutes: 5);
    final delay = nextLocalMidnight(now).difference(now);
    _calendarTimer = Timer(
      Duration(
        milliseconds: delay.inMilliseconds.clamp(1, interval.inMilliseconds),
      ),
      _checkCalendar,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkCalendar();
    } else {
      _calendarTimer?.cancel();
    }
  }

  late Journal store;
  FocusClock? clock;
  List<Orbit> all = [];
  bool busy = true, failed = false;
  int page = 0;
  Kind? filter;
  final search = TextEditingController();
  @override
  void dispose() {
    _calendarTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    clock?.dispose();
    search.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _calendar = _key(widget.now().toLocal());
    WidgetsBinding.instance.addObserver(this);
    if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      _checkCalendar();
    }
    if (widget.focus != null) {
      clock = FocusClock(widget.focus!, widget.now)..reload();
    }
    load();
  }

  Future<void> load() async {
    try {
      store = await widget.open();
      all = await store.read();
      failed = false;
    } catch (_) {
      failed = true;
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> save(
    List<Orbit> next,
    String message, {
    bool reset = false,
    bool restoring = false,
  }) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (restoring) {
        check(!failed && all.isEmpty);
        await store.restoreEmpty(next);
      } else {
        await store.save(next);
      }
      if (!mounted) return;
      setState(() {
        all = next;
        if (reset) {
          page = 0;
          filter = null;
        }
      });
    } catch (_) {
      message = restoring ? '无法恢复，请检查存储是否为空且可写' : '保存失败，原记录未改变';
    }
    if (mounted) {
      setState(() => busy = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 2),
            content: Text(message),
          ),
        );
    }
  }

  Future<void> edit([Orbit? o, bool progress = false, Kind? suggested]) async {
    final result = await showModalBottomSheet<Orbit>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => Editor(orbit: o, progress: progress, initial: suggested),
    );
    if (!mounted || result == null) return;
    await save(
      o == null
          ? [result, ...all]
          : [for (final item in all) item == o ? result : item],
      progress
          ? (result.done == result.goal ? '轨道已圆满，所有星光都会留下' : '已点亮一颗星')
          : '轨道已保存',
      reset: o == null,
    );
  }

  Future<void> action(Orbit o, String key) async {
    if (key == 'edit') return edit(o);
    if (key == 'markdown') {
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => MarkdownPreview(text: orbitMarkdown(o)),
        ),
      );
      return;
    }
    if (key == 'undo') {
      final e = o.log.last;
      final confirm = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('撤回最近一次推进？'),
          content: SingleChildScrollView(
            child: Text('${o.name}  ·  +${e.amount} ${o.kind.unit}\n${e.note}'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('确认撤回'),
            ),
          ],
        ),
      );
      if (!mounted || confirm != true) return;
    }
    final result = key == 'undo' ? o.undo() : o.change(archived: !o.archived);
    await save(
      [for (final item in all) item == o ? result : item],
      key == 'undo'
          ? '已撤回'
          : result.archived
          ? '已归档，可在轨道页恢复'
          : '已恢复',
    );
  }

  Widget heading(String title) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 12),
    child: Text(
      title,
      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
    ),
  );
  String date(DateTime d) =>
      '${d.year}.${d.month.toString().padLeft(2, '0')}.${d.day.toString().padLeft(2, '0')}';
  Widget card(Orbit o) {
    final tone = tones[o.kind.index];
    final ratio = o.done / o.goal;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 12, 6, 16),
      decoration: BoxDecoration(
        color: panel,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: tone.withValues(alpha: .16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox.square(
                dimension: 46,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: ratio,
                        color: tone,
                        backgroundColor: night,
                        strokeCap: StrokeCap.round,
                        semanticsLabel: o.name,
                      ),
                    ),
                    Icon(symbols[o.kind.index], color: tone, size: 21),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      o.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 17,
                      ),
                    ),
                    Text(
                      '${o.kind.label}  ·  ${o.done} / ${o.goal} ${o.kind.unit}',
                      style: const TextStyle(color: muted),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: '管理${o.name}',
                onSelected: (k) => action(o, k),
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'edit', child: Text('编辑')),
                  const PopupMenuItem(
                    value: 'markdown',
                    child: Text('导出 Markdown'),
                  ),
                  if (o.log.isNotEmpty)
                    const PopupMenuItem(value: 'undo', child: Text('撤回上次推进')),
                  PopupMenuItem(
                    value: 'archive',
                    child: Text(o.archived ? '恢复' : '归档'),
                  ),
                ],
              ),
            ],
          ),
          if (o.open)
            Padding(
              padding: const EdgeInsets.only(top: 8, right: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      o.log.isEmpty
                          ? '从第一${o.kind.unit}开始'
                          : '再走 ${o.goal - o.done} ${o.kind.unit} 到达',
                      style: const TextStyle(color: muted),
                    ),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: tone,
                      backgroundColor: tone.withValues(alpha: .09),
                    ),
                    onPressed: () => edit(o, true),
                    icon: const Icon(Icons.auto_awesome, size: 17),
                    label: const Text('推进'),
                  ),
                ],
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                o.archived ? '已归档' : '✦  已完成',
                style: TextStyle(color: tone),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (failed) {
      return Scaffold(
        body: Center(
          child: TextButton(
            onPressed: busy
                ? null
                : () {
                    setState(() => busy = true);
                    load();
                  },
            child: const Text('读取失败，已保留原文件。点此重试'),
          ),
        ),
      );
    }
    final now = widget.now().toLocal();
    final picks = suggestions(all, now);
    final query = page == 2 ? searchKey(search.text) : '';
    final events = <(Orbit, Spark)>[];
    for (final o in all) {
      final byName = query.isEmpty || searchKey(o.name).contains(query);
      for (final e in o.log) {
        if (byName || searchKey(e.note).contains(query)) events.add((o, e));
      }
    }
    if (page == 2) events.sort((a, b) => b.$2.when.compareTo(a.$2.when));
    final today = events.where((e) => sameDay(e.$2.when, now)).length;
    final visible = all
        .where((o) => filter == null || filter == o.kind)
        .toList();
    final list = <Widget>[
      Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'STARTRAIL   /   ${date(now)}',
                  style: const TextStyle(
                    color: muted,
                    fontSize: 11,
                    letterSpacing: 1.6,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  ['星轨', '我的轨道', '星光足迹'][page],
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          if (page == 1)
            IconButton(
              tooltip: '备份与恢复',
              icon: const Icon(Icons.settings_backup_restore_rounded),
              onPressed: busy
                  ? null
                  : () async {
                      final data = await Navigator.push<List<Orbit>>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => BackupPage(orbits: all),
                        ),
                      );
                      if (data != null && mounted) {
                        await save(
                          data,
                          '已恢复全部轨道',
                          reset: true,
                          restoring: true,
                        );
                      }
                    },
            ),
          IconButton.filled(
            tooltip: '新建轨道',
            onPressed: () => edit(),
            icon: const Icon(Icons.add_rounded, size: 28),
          ),
        ],
      ),
      const SizedBox(height: 16),
      if (page == 0) ...[
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            gradient: const LinearGradient(
              colors: [Color(0xff303461), Color(0xff181c3c)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Column(
            children: [
              SizedBox(
                height: 178,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CustomPaint(painter: Sky(picks)),
                    if (clock != null)
                      Align(
                        alignment: Alignment.topLeft,
                        child: FocusButton(clock!),
                      ),
                  ],
                ),
              ),
              Text(
                '今日点亮  $today  颗星',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 19,
                  color: gold,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
                child: Text(
                  '累计 ${events.length} 次推进   ·   ${all.where((o) => o.done == o.goal).length} 条轨道已完成',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: muted),
                ),
              ),
            ],
          ),
        ),
        heading(picks.isEmpty ? '选择一次小探索' : '今日航向'),
        for (final o in picks) card(o),
        if (picks.isEmpty)
          for (final k in Kind.values)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(symbols[k.index], color: tones[k.index]),
              title: Text(['读一本想读的书', '把灵感做成作品', '记录一段散步旅程'][k.index]),
              trailing: const Icon(Icons.add),
              onTap: () => edit(null, false, k),
            ),
      ] else if (page == 1) ...[
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final k in [null, ...Kind.values])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    showCheckmark: false,
                    label: Text(k?.label ?? '全部'),
                    selected: filter == k,
                    onSelected: (_) => setState(() => filter = k),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (visible.isEmpty) heading('这里还没有轨道'),
        for (final o in visible) card(o),
      ] else ...[
        WeekCard(all: all, now: now),
        const SizedBox(height: 16),
        TextField(
          controller: search,
          onChanged: (_) => setState(() {}),
          textInputAction: TextInputAction.search,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
            fillColor: panel,
            hintText: '轨道名或笔记',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: '清除搜索',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => setState(search.clear),
                  ),
          ),
        ),
        const SizedBox(height: 12),
        if (query.isNotEmpty)
          Semantics(
            liveRegion: true,
            child: heading(
              events.isEmpty ? '没有匹配的足迹' : '找到 ${events.length} 条足迹',
            ),
          )
        else if (events.isEmpty)
          heading('推进一次，留下第一道星光'),
      ],
    ];
    return Scaffold(
      body: SafeArea(
        child: AbsorbPointer(
          absorbing: busy,
          child: ListView.builder(
            key: ValueKey(page),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            itemCount: list.length + (page == 2 ? events.length : 0),
            itemBuilder: (context, i) {
              if (i < list.length) return list[i];
              final (o, e) = events[i - list.length];
              final color = tones[o.kind.index];
              final local = localInstant(e.when);
              return Container(
                padding: const EdgeInsets.fromLTRB(14, 8, 0, 20),
                decoration: BoxDecoration(
                  border: Border(
                    left: BorderSide(color: color.withValues(alpha: .4)),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '★  ${date(local)}   ${TimeOfDay.fromDateTime(local).format(context)}',
                      style: TextStyle(color: color),
                    ),
                    Text(
                      '${o.name}   +${e.amount} ${o.kind.unit}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (e.note.isNotEmpty)
                      Text(e.note, style: const TextStyle(color: muted)),
                  ],
                ),
              );
            },
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: night,
        indicatorColor: const Color(0xff433b65),
        selectedIndex: page,
        onDestinationSelected: (i) => setState(() => page = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.auto_awesome), label: '今日'),
          NavigationDestination(icon: Icon(Icons.donut_large), label: '轨道'),
          NavigationDestination(icon: Icon(Icons.timeline), label: '足迹'),
        ],
      ),
    );
  }
}
