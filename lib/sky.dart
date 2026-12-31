import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'journal.dart';

const night = Color(0xff0c1024),
    panel = Color(0xff191e39),
    muted = Color(0xffb2bad9),
    gold = Color(0xffffca82);
const tones = [Color(0xff90dcda), Color(0xffb0a1ff), gold];
const symbols = [
  Icons.auto_stories_outlined,
  Icons.construction_rounded,
  Icons.wb_sunny_outlined,
];

class Sky extends CustomPainter {
  Sky(this.items);
  final List<Orbit> items;
  @override
  void paint(Canvas c, Size s) {
    final r = math.Random(21);
    final p = Paint();
    for (int i = 0; i < 85; i++) {
      p.color = Colors.white.withValues(alpha: .12 + r.nextDouble() * .6);
      c.drawCircle(
        Offset(s.width * r.nextDouble(), s.height * r.nextDouble()),
        r.nextDouble() + 0.3,
        p,
      );
    }
    final center = Offset(s.width * .5, s.height * .5);
    final radius = s.shortestSide * .46;
    c.save();
    c.translate(center.dx, center.dy);
    c.rotate(-.34);
    for (int i = 0; i < 3; i++) {
      final o = i < items.length ? items[i] : null;
      final color = o == null ? muted : tones[o.kind.index];
      final a = radius * (1 - i * .23), b = a * .69;
      final oval = Rect.fromCenter(
        center: Offset.zero,
        width: a * 2,
        height: b * 2,
      );
      final start = -1.2 + i * 2.3;
      final span = 2 * math.pi * (o == null ? 0 : o.done / o.goal);
      p
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = color.withValues(alpha: .35);
      c.drawOval(oval, p);
      if (o == null) continue;
      p
        ..strokeWidth = 2.5
        ..color = color;
      c.drawArc(oval, start, span, false, p);
      p.style = PaintingStyle.fill;
      Offset at(double angle) =>
          Offset(a * math.cos(angle), b * math.sin(angle));
      for (int j = 1; j <= math.min(32, o.log.length); j++) {
        c.drawCircle(at(start + span * j / math.min(32, o.log.length)), 2.4, p);
      }
      final dot = at(start + span);
      c.drawCircle(dot, 10, Paint()..color = color.withValues(alpha: .2));
      c.drawCircle(dot, 5, p);
    }
    c.drawCircle(
      Offset.zero,
      30,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x99ffbf6a), Color(0x00ffac55)],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: 30)),
    );
    final star = Path()
      ..moveTo(0, -17)
      ..quadraticBezierTo(2, -2, 13, 0)
      ..quadraticBezierTo(2, 2, 0, 17)
      ..quadraticBezierTo(-2, 2, -13, 0)
      ..quadraticBezierTo(-2, -2, 0, -17);
    c.drawPath(star, Paint()..color = gold);
    c.restore();
  }

  @override
  bool shouldRepaint(Sky old) => true;
}
