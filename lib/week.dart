import 'package:flutter/material.dart';
import 'journal.dart';
import 'sky.dart';

// UTC represents the calendar label only. Never subtract elapsed hours
// from local midnight, since a local day may have 23 or 25 hours.
DateTime _label(DateTime instant) {
  final d = localInstant(instant);
  return DateTime.utc(d.year, d.month, d.day);
}

class Week {
  final Map<DateTime, int> days;
  final totals = {for (final k in Kind.values) k: 0};
  Week(List<Orbit> all, DateTime now) : days = _dates(_label(now)) {
    for (final o in all) {
      for (final e in o.log) {
        final key = _label(e.when);
        if (!days.containsKey(key)) continue;
        days[key] = days[key]! + 1;
        totals[o.kind] = totals[o.kind]! + e.amount;
      }
    }
  }
  static Map<DateTime, int> _dates(DateTime end) => {
    for (int n = 6; n >= 0; n--) end.subtract(Duration(days: n)): 0,
  };
}

class WeekCard extends StatelessWidget {
  const WeekCard({super.key, required this.all, required this.now});
  final List<Orbit> all;
  final DateTime now;
  @override
  Widget build(BuildContext context) {
    final week = Week(all, now);
    final days = week.days;
    final scale = MediaQuery.textScalerOf(context).scale(13);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: panel,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '全部轨道 · 近 7 天每日推进次数',
            style: TextStyle(color: gold, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, box) {
              final width = (box.maxWidth - 1) / 7;
              final compact =
                  width >= scale * 2.5 && days.values.every((n) => n < 100);
              return Wrap(
                spacing: compact ? 0 : 8,
                runSpacing: 8,
                children: [
                  for (final d in days.keys)
                    Semantics(
                      container: true,
                      excludeSemantics: true,
                      label: '${d.year}年${d.month}月${d.day}日，推进 ${days[d]} 次',
                      child: SizedBox(
                        width: compact ? width : null,
                        child: Flex(
                          direction: compact ? Axis.vertical : Axis.horizontal,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              fit: FlexFit.loose,
                              child: Text(
                                d == days.keys.last
                                    ? '今天'
                                    : compact
                                    ? '${d.day}日'
                                    : '${d.month}/${d.day}',
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: muted,
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(4),
                              child: Icon(
                                days[d] == 0
                                    ? Icons.star_border_rounded
                                    : Icons.star_rounded,
                                color: days[d] == 0 ? muted : gold,
                                size: 19,
                              ),
                            ),
                            Flexible(
                              fit: FlexFit.loose,
                              child: Text(
                                '${days[d]}',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          const Divider(height: 26),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              for (final k in Kind.values)
                Text(
                  '${k.label} ${week.totals[k]} ${k.unit}',
                  style: TextStyle(color: tones[k.index]),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
