import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'journal.dart';
import 'sky.dart';

const backupLimit = 512 * 1024;
void checkSize(String text) {
  if (text.length > backupLimit || utf8.encode(text).length > backupLimit) {
    throw const FormatException('超过 512 KiB，无法处理完整备份');
  }
}

String backupText(List<Orbit> all) {
  final text = journalJson(all);
  checkSize(text);
  return text;
}

List<Orbit> parseBackup(String raw) {
  checkSize(raw);
  final text = raw.trim();
  try {
    final data = jsonDecode(text);
    check(data['version'] is int && data['version'] == 1);
    final result = [for (final o in data['orbits'] as List) Orbit.read(o)];
    // Only accept the exact wire format emitted by Startrail. This also
    // rejects duplicate keys, extra fields and dates normalized by DateTime.
    check(result.isNotEmpty && journalJson(result) == text);
    return result;
  } catch (_) {
    throw const FormatException('请粘贴星轨复制的完整原始 JSON');
  }
}

String summary(List<Orbit> items) =>
    '${items.length} 条轨道 · ${items.fold<int>(0, (n, o) => n + o.log.length)} 次推进';

class BackupPage extends StatefulWidget {
  const BackupPage({super.key, required this.orbits});
  final List<Orbit> orbits;
  @override
  State<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends State<BackupPage> {
  final input = TextEditingController();
  String? message;
  bool copying = false;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> copy() async {
    if (copying) return;
    setState(() {
      copying = true;
      message = null;
    });
    String status;
    try {
      await Clipboard.setData(ClipboardData(text: backupText(widget.orbits)));
      status = '已复制，请粘贴到安全位置并保存';
    } on FormatException catch (e) {
      status = e.message;
    } catch (_) {
      status = '复制失败，请重试';
    }
    if (mounted) {
      setState(() {
        message = status;
        copying = false;
      });
    }
  }

  Future<void> review() async {
    FocusScope.of(context).unfocus();
    final List<Orbit> data;
    try {
      data = parseBackup(input.text);
    } on FormatException catch (e) {
      setState(() => message = e.message);
      return;
    }
    setState(() => message = null);
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        scrollable: true,
        title: const Text('恢复全部轨道？'),
        content: Text('${summary(data)}\n将保存到当前空白档案。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('确认恢复'),
          ),
        ],
      ),
    );
    if (mounted && yes == true) Navigator.pop(context, data);
  }

  @override
  Widget build(BuildContext context) {
    final empty = widget.orbits.isEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('备份与恢复')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              empty ? '恢复星轨' : '完整备份',
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(color: gold),
            ),
            const SizedBox(height: 12),
            const Text('卸载可能清空记录。仅支持原始 JSON（UTF-8，最多 512 KiB）。'),
            const SizedBox(height: 20),
            if (empty) ...[
              const Text('仅可恢复到空白档案。请手动粘贴可信备份，核对数量后再确认。'),
              const SizedBox(height: 12),
              TextField(
                controller: input,
                minLines: 3,
                maxLines: 5,
                autocorrect: false,
                enableSuggestions: false,
                smartQuotesType: SmartQuotesType.disabled,
                smartDashesType: SmartDashesType.disabled,
                decoration: const InputDecoration(labelText: '备份 JSON'),
              ),
              const SizedBox(height: 16),
              FilledButton(onPressed: review, child: const Text('检查备份')),
            ] else ...[
              Text(summary(widget.orbits), style: const TextStyle(color: gold)),
              const SizedBox(height: 12),
              const Text(
                '包括归档轨道和全部笔记。仅复制明文到系统剪贴板，系统可能跨设备同步。请另行保存，剪贴板内容可能被替换。已有记录时无法恢复。',
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: copying ? null : copy,
                child: const Text('复制完整备份'),
              ),
            ],
            if (message != null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Semantics(
                  liveRegion: true,
                  child: Text(message!, style: const TextStyle(color: gold)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
