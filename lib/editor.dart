import 'package:flutter/material.dart';
import 'journal.dart';
import 'sky.dart';

class Editor extends StatefulWidget {
  const Editor({super.key, this.orbit, this.initial, this.progress = false});
  final Orbit? orbit;
  final Kind? initial;
  final bool progress;
  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends State<Editor> {
  late Kind kind = widget.orbit?.kind ?? widget.initial ?? Kind.reading;
  final form = GlobalKey<FormState>();
  late String name = widget.progress ? '' : widget.orbit?.name ?? '';
  late String amount = widget.progress
      ? '1'
      : widget.orbit?.goal.toString() ?? '';
  @override
  Widget build(BuildContext context) {
    final o = widget.orbit;
    final progress = widget.progress;
    final low = progress || o == null || o.done == 0 ? 1 : o.done;
    final high = progress ? o!.goal - o.done : 999999;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          22,
          0,
          22,
          MediaQuery.viewInsetsOf(context).bottom + 24,
        ),
        child: Form(
          key: form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                progress
                    ? o!.name
                    : o == null
                    ? '新建轨道'
                    : '编辑轨道',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              if (o == null)
                Wrap(
                  spacing: 8,
                  children: [
                    for (final k in Kind.values)
                      ChoiceChip(
                        label: Text(k.label),
                        selected: k == kind,
                        onSelected: (_) => setState(() => kind = k),
                      ),
                  ],
                ),
              if (progress)
                Text(
                  '已完成 ${o!.done} / ${o.goal} ${kind.unit}',
                  style: const TextStyle(color: muted),
                ),
              const SizedBox(height: 12),
              if (!progress)
                TextFormField(
                  initialValue: name,
                  decoration: const InputDecoration(labelText: '轨道名称'),
                  maxLength: 60,
                  onChanged: (v) => name = v,
                  validator: (v) => name.trim().isEmpty || name.length > 60
                      ? '请输入 1–60 个字符'
                      : null,
                ),
              TextFormField(
                initialValue: amount,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: progress ? '本次推进' : '目标总量',
                  suffixText: kind.unit,
                ),
                onChanged: (v) => amount = v,
                validator: (_) {
                  final n = int.tryParse(amount, radix: 10);
                  return n == null || n < low || n > high
                      ? '请输入 $low–$high 之间的整数'
                      : null;
                },
              ),
              if (progress) ...[
                const SizedBox(height: 16),
                TextFormField(
                  maxLines: 2,
                  maxLength: 240,
                  decoration: const InputDecoration(labelText: '此刻的发现（可选）'),
                  onChanged: (v) => name = v,
                  validator: (_) => name.length > 240 ? '请缩短笔记' : null,
                ),
              ],
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () {
                  if (!form.currentState!.validate()) return;
                  final n = int.parse(amount, radix: 10);
                  Navigator.pop(
                    context,
                    progress
                        ? o!.advance(n, name, DateTime.now())
                        : Orbit(
                            name.trim(),
                            kind,
                            n,
                            log: o?.log ?? [],
                            archived: o?.archived ?? false,
                          ),
                  );
                },
                child: Text(
                  progress
                      ? '点亮一颗星'
                      : o == null
                      ? '开启轨道'
                      : '保存修改',
                ),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('取消'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
