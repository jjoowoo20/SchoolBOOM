import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../ui/theme.dart';
import 'config.dart';
import 'engine.dart' show shade;
import 'school.dart';

const double artScale = 2;
const double tile = cell * artScale; // 그림에서 한 칸의 크기
const int crackTiles = 6;

/// 학교 전체를 한 장으로 그린 그림. 게임에서는 칸마다 잘라서 쓴다.
/// 맨 아랫줄에는 금 간 무늬가 [crackTiles]개 들어 있다.
class SchoolArt {
  SchoolArt._(this.stage, this.image);
  final Stage stage;
  final ui.Image image;

  static Future<SchoolArt> paint(Stage stage) async {
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec)..scale(artScale);
    _paintSchool(canvas, School.build(stage));
    _paintCracks(canvas);
    final pic = rec.endRecording();
    final image = await pic.toImage(
      (worldW * artScale).round(),
      ((ground + cell) * artScale).round(),
    );
    pic.dispose();
    return SchoolArt._(stage, image);
  }
}

Paint _fill(Color c) => Paint()..color = c;

void _rect(Canvas c, num x, num y, num w, num h, Color color) => c.drawRect(
  Rect.fromLTWH(x * cell, y * cell, w * cell, h * cell),
  _fill(color),
);

void _label(Canvas c, String s, Offset center, TextStyle style, double maxW) {
  final tp = TextPainter(
    text: TextSpan(text: s, style: style),
    textDirection: TextDirection.ltr,
  )..layout();
  c.save();
  c.translate(center.dx, center.dy);
  if (tp.width > maxW) c.scale(maxW / tp.width);
  tp.paint(c, Offset(-tp.width / 2, -tp.height / 2));
  c.restore();
  tp.dispose();
}

void _paintCracks(Canvas c) {
  final rng = Random(3);
  final p = Paint()
    ..color = const Color(0x99191209)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.1;
  double r(double a, double b) => a + rng.nextDouble() * (b - a);
  for (var i = 0; i < crackTiles; i++) {
    final x = i * cell;
    c.drawPath(
      Path()
        ..moveTo(x + r(2, 10), ground + .6)
        ..lineTo(x + r(3, 9), ground + r(4, 8))
        ..lineTo(x + r(1.5, 10.5), ground + 11.4),
      p,
    );
  }
}

void _paintSchool(Canvas c, School s) {
  final st = s.stage, night = st.theme == SkyTheme.night;
  final rng = Random(9);
  const shadow = Color(0x29000000);

  for (final b in st.blocks) {
    final top = rows - b.floors * floorH;
    final wall = Color(b.wall), trim = Color(b.trim);
    _rect(c, b.x, top, b.w, b.floors * floorH, wall);
    final brick = _fill(const Color(0x0E000000));
    for (var y = top * cell; y < ground; y += 6) {
      for (
        var x = b.x * cell + (y ~/ 6).isOddOffset;
        x < (b.x + b.w) * cell - 5;
        x += 12
      ) {
        if (rng.nextDouble() < .55) {
          c.drawRect(Rect.fromLTWH(x, y, 11, 5), brick);
        }
      }
    }
    _rect(c, b.x, top - 1, b.w, 1, trim);
    c.drawRect(
      Rect.fromLTWH(b.x * cell, (top - 1) * cell, b.w * cell, 3),
      _fill(const Color(0x4DFFFFFF)),
    );
    for (var f = 0; f < b.floors; f++) {
      if (b.gym && f == b.floors - 1) continue;
      final y0 = rows - (f + 1) * floorH;
      _rect(c, b.x, y0, b.w, 1, Color(shade(b.wall, -.18)));
      c.drawRect(
        Rect.fromLTWH(b.x * cell, (y0 + 1) * cell, b.w * cell, 3),
        _fill(shadow),
      );
    }
  }

  for (final w in s.windows) {
    _rect(c, w.x, w.y, 7, 3, const Color(0xFFFDFAF0));
    for (var i = 0; i < 3; i++) {
      final x = w.x * cell + 3 + i * 27, y = w.y * cell + 3;
      c.drawRect(Rect.fromLTWH(x, y, 24, 30), _fill(Color(w.pane)));
      c.drawPath(
        Path()..addPolygon([
          Offset(x + 4, y + 30),
          Offset(x + 14, y),
          Offset(x + 20, y),
          Offset(x + 10, y + 30),
        ], true),
        _fill(const Color(0x59FFFFFF)),
      );
      if (w.curtains[i] > 0) {
        c.drawRect(
          Rect.fromLTWH(x, y, 24, w.curtains[i]),
          _fill(night ? const Color(0x66141E32) : const Color(0xBFFFFFFF)),
        );
      }
    }
    c.drawRect(
      Rect.fromLTWH(w.x * cell, (w.y + 3) * cell, 84, 3),
      _fill(const Color(0x33000000)),
    );
    if (w.room case final room?) {
      final y = (w.y - 1) * cell;
      c.drawRect(
        Rect.fromLTWH(w.x * cell + 16, y - 1, 52, 15),
        _fill(Palette.ink),
      );
      _label(
        c,
        room.label,
        Offset(w.x * cell + 42, y + 6.5),
        const TextStyle(
          fontSize: 11,
          height: 1,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
        48,
      );
    }
  }

  for (final b in st.blocks) {
    final top = rows - b.floors * floorH, trim = Color(b.trim);
    _rect(c, b.x, top, 1, b.floors * floorH, trim);
    _rect(c, b.x + b.w - 1, top, 1, b.floors * floorH, trim);
    final cx = (b.x + b.w / 2) * cell;
    if (b.gym) {
      final dome = Rect.fromCenter(
        center: Offset(cx, top * cell),
        width: b.w * cell,
        height: 12 * cell,
      );
      c.drawArc(dome, pi, pi, true, _fill(trim));
      final rib = Paint()
        ..color = const Color(0x40FFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      for (var i = 1; i < 6; i++) {
        c.drawArc(
          Rect.fromCenter(
            center: dome.center,
            width: dome.width * i / 6,
            height: dome.height,
          ),
          pi,
          pi,
          false,
          rib,
        );
      }
      _label(
        c,
        '체육관',
        Offset(cx, (top - 2.3) * cell),
        display(22, Colors.white),
        120,
      );
    }
    if (!b.main) continue;
    c.drawPath(
      Path()..addPolygon([
        Offset(b.x * cell, (top - 1) * cell),
        Offset(cx, (top - 6) * cell),
        Offset((b.x + b.w) * cell, (top - 1) * cell),
      ], true),
      _fill(trim),
    );
    // 시계
    final o = Offset(cx, (top + 1) * cell - 14);
    c.drawCircle(o, 25, _fill(Palette.ink));
    c.drawCircle(o, 21, _fill(const Color(0xFFFFFDF4)));
    final hand = Paint()
      ..color = Palette.ink
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3.4;
    c.drawLine(o, o + const Offset(9, 7), hand);
    c.drawLine(o, o + const Offset(0, -15), hand..strokeWidth = 2.4);
    // 현관과 간판
    final dx = b.x + (b.w - 7) ~/ 2;
    _rect(c, dx, rows - 4, 7, 4, const Color(0xFF3D4A52));
    for (var i = 0; i < 2; i++) {
      c.drawRect(
        Rect.fromLTWH(dx * cell + 4 + i * 39, (rows - 4) * cell + 4, 36, 44),
        _fill(night ? const Color(0xFFFFE39A) : const Color(0xFF9FD6EA)),
      );
    }
    c.drawRect(
      Rect.fromLTWH(b.x * cell + 2, (rows - 6) * cell + 1, b.w * cell - 4, 21),
      _fill(Palette.board),
    );
    _label(
      c,
      st.name,
      Offset(cx, (rows - 6) * cell + 11.5),
      display(17, Colors.white),
      b.w * cell - 12,
    );
  }
}

extension on int {
  double get isOddOffset => isOdd ? 6 : 0; // 벽돌을 한 줄씩 엇갈리게
}
