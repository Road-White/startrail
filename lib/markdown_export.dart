import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'journal.dart';
import 'sky.dart';

String orbitMarkdown(Orbit o) {
  final title = o.name
      .replaceAll(RegExp(r'[\r\n]+'), ' ')
      .replaceAllMapped(RegExp(r'[!-/:-@\[-\x60{-~]'), (m) => '\\${m[0]}');
  final status = o.archived
      ? '已归档'
      : o.open
      ? '进行中'
      : '已完成';
  final out = StringBuffer()
    ..writeln('# $title')
    ..writeln()
    ..writeln('${o.kind.label} · ${o.done}/${o.goal} ${o.kind.unit} · $status')
    ..writeln()
    ..writeln('## 推进记录（UTC）');
  if (o.log.isEmpty) out.writeln('\n暂无推进记录');
  for (final e in o.log) {
    out.writeln(
      '\n### ${e.when.toUtc().toIso8601String()} · +${e.amount} ${o.kind.unit}',
    );
    if (e.note.isEmpty) continue;
    // Indent literal notes so links, HTML and fences stay inert.
    out.writeln();
    for (final line in e.note.split(RegExp(r'\r\n?|\n'))) {
      out.writeln('    $line');
    }
  }
  return out.toString();
}

class MarkdownPreview extends StatefulWidget {
  const MarkdownPreview({super.key, required this.text});
  final String text;
  @override
  State<MarkdownPreview> createState() => _MarkdownPreviewState();
}

class _MarkdownPreviewState extends State<MarkdownPreview> {
  bool busy = false;
  String? result;
  Future<void> copy() async {
    if (busy) return;
    setState(() {
      busy = true;
      result = null;
    });
    String message;
    try {
      await Clipboard.setData(ClipboardData(text: widget.text));
      message = '已复制到剪贴板';
    } catch (_) {
      message = '复制失败，请重试';
    }
    if (mounted) {
      setState(() {
        busy = false;
        result = message;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(leading: CloseButton(), title: const Text('导出预览')),
    body: SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text('仅导出当前轨道。复制后，系统可能会将剪贴板同步到其他设备。'),
                const SizedBox(height: 16),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: panel,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      widget.text,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        height: 1.55,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (result != null)
            Semantics(
              liveRegion: true,
              child: Text(
                result!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: gold),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton(
              onPressed: busy ? null : copy,
              child: const Text('复制 Markdown', textAlign: TextAlign.center),
            ),
          ),
        ],
      ),
    ),
  );
}
