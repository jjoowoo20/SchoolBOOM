import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../ui/theme.dart';
import 'config.dart';
import 'engine.dart' show shade;
import 'school.dart';
import 'workshop.dart';

const double artScale = 2;
const double tile = cell * artScale; // 그림에서 한 칸의 크기
const int crackTiles = 6;

/// 학교 전체를 한 장으로 그린 그림. 게임에서는 칸마다 잘라서 쓴다.
/// 맨 아랫줄에는 금 간 무늬가 [crackTiles]개 들어 있다.
class SchoolArt {
  SchoolArt._(this.stage, this.image);
  final Stage stage;
  final ui.Image image;

  void dispose() => image.dispose();

  /// 목록과 미리보기에 쓰는 작은 그림. 메모리를 아끼려고 따로 그린다.
  static Future<SchoolArt> thumbnail(Stage stage) => paint(stage, scale: .6);

  static Future<SchoolArt> paint(
    Stage stage, {
    double scale = artScale,
    WorkshopPicture? picture,
  }) async {
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec)..scale(scale);
    if (picture != null && picture.sharp) {
      _paintSharp(canvas, stage, picture);
    } else if (stage.picture case final p?) {
      _paintPicture(canvas, stage, p);
    } else {
      _paintSchool(canvas, School.build(stage));
    }
    _paintCracks(canvas);
    final pic = rec.endRecording();
    final image = await pic.toImage(
      (worldW * scale).round(),
      ((ground + cell) * scale).round(),
    );
    pic.dispose();
    return SchoolArt._(stage, image);
  }
}

/// 색이 단순한 그림은 원래 모양 그대로 그린다.
void _paintSharp(Canvas c, Stage st, WorkshopPicture picture) {
  final p = picture.mask, top = rows - p.h;
  for (final i in p.planks) {
    final x = st.left + i % p.w, y = top + i ~/ p.w;
    _rect(c, x, y, 1, 1, const Color(PictureMask.plankColor));
    if (y.isEven) _rect(c, x, y, 1, .12, const Color(0x40402000));
  }
  c.drawImageRect(
    picture.image!,
    picture.crop,
    Rect.fromLTWH(st.left * cell, top * cell, p.w * cell, p.h * cell),
    Paint()..filterQuality = FilterQuality.medium,
  );
}

/// 도트 그림. 점마다 블록처럼 밝고 어두운 모서리를 준다.
void _paintPicture(Canvas c, Stage st, PictureMask p) {
  final top = rows - p.h, n = p.dot, edge = n * .09;
  for (var y = 0; y < p.h; y += n) {
    for (var x = 0; x < p.w; x += n) {
      final color = p.colors[y * p.w + x];
      if (color == 0) continue;
      final gx = st.left + x, gy = top + y;
      _rect(c, gx, gy, n, n, Color(color));
      _rect(c, gx, gy, n, edge, const Color(0x40FFFFFF));
      _rect(c, gx, gy, edge, n, const Color(0x26FFFFFF));
      _rect(c, gx, gy + n - edge, n, edge, const Color(0x33000000));
      _rect(c, gx + n - edge, gy, edge, n, const Color(0x1F000000));
    }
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

/// 소재마다 다른 벽 무늬.
void _texture(Canvas c, Build build, Block b, int top, Random rng) {
  final x0 = b.x * cell, x1 = (b.x + b.w) * cell, y0 = top * cell;
  final dark = _fill(const Color(0x0E000000));
  final line = Paint()..strokeWidth = 1.4;
  c.save();
  c.clipRect(Rect.fromLTRB(x0, y0, x1, ground));
  switch (build) {
    case Build.wood: // 가로 널빤지와 옹이
      line.color = const Color(0x40402000);
      for (var y = y0; y < ground; y += 8) {
        c.drawLine(Offset(x0, y), Offset(x1, y), line);
        for (var x = x0 + rng.nextDouble() * 70; x < x1; x += 70) {
          c.drawLine(Offset(x, y), Offset(x, y + 8), line);
          if (rng.nextDouble() < .3) {
            c.drawCircle(Offset(x + 20, y + 4), 1.6, _fill(line.color));
          }
        }
      }
    case Build.brick:
      for (var y = y0; y < ground; y += 6) {
        for (var x = x0 + (y ~/ 6).isOddOffset; x < x1 - 5; x += 12) {
          if (rng.nextDouble() < .55) {
            c.drawRect(Rect.fromLTWH(x, y, 11, 5), dark);
          }
        }
      }
    case Build.stone: // 크기가 제각각인 돌
      for (var y = y0; y < ground; y += 18) {
        for (var x = x0 - rng.nextDouble() * 20; x < x1;) {
          final w = 18 + rng.nextDouble() * 22;
          c.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(x + 1, y + 1, w - 2, 16),
              const Radius.circular(5),
            ),
            _fill(Color.fromRGBO(0, 0, 0, .04 + rng.nextDouble() * .12)),
          );
          x += w;
        }
      }
    case Build.concrete: // 거푸집 이음매와 구멍
      line.color = const Color(0x24000000);
      for (var y = y0; y < ground; y += 36) {
        c.drawLine(Offset(x0, y), Offset(x1, y), line);
        for (var x = x0; x < x1; x += 48) {
          c.drawLine(Offset(x, y), Offset(x, y + 36), line);
          c.drawCircle(Offset(x + 8, y + 8), 1.7, _fill(line.color));
          c.drawCircle(Offset(x + 40, y + 28), 1.7, _fill(line.color));
        }
      }
    case Build.rebar: // 콘크리트 위로 비치는 철근 그물
      line
        ..color = const Color(0x598A4B32)
        ..strokeWidth = 2;
      for (var y = y0 + 9; y < ground; y += 18) {
        c.drawLine(Offset(x0, y), Offset(x1, y), line);
      }
      for (var x = x0 + 9; x < x1; x += 18) {
        c.drawLine(Offset(x, y0), Offset(x, ground), line);
      }
    case Build.steel: // 엇갈린 철골과 볼트
      line
        ..color = const Color(0x4D1B2730)
        ..strokeWidth = 4;
      for (var y = y0; y < ground; y += floorH * cell) {
        for (var x = x0; x < x1; x += 72) {
          c.drawLine(Offset(x, y), Offset(x + 72, y + 72), line);
          c.drawLine(Offset(x + 72, y), Offset(x, y + 72), line);
          c.drawCircle(Offset(x, y), 5, _fill(const Color(0x801B2730)));
        }
      }
    case Build.titanium: // 비스듬한 광택 판
      for (var x = x0 - (ground - y0); x < x1; x += 34) {
        c.drawPath(
          Path()..addPolygon([
            Offset(x, ground),
            Offset(x + ground - y0, y0),
            Offset(x + ground - y0 + 12, y0),
            Offset(x + 12, ground),
          ], true),
          _fill(const Color(0x2EFFFFFF)),
        );
      }
      line.color = const Color(0x4D3A3260);
      for (var y = y0; y < ground; y += 36) {
        c.drawLine(Offset(x0, y), Offset(x1, y), line);
      }
    case Build.diamond: // 반짝이는 마름모
      for (var r = 0; y0 + r * 14 < ground + 14; r++) {
        for (var x = x0 + (r.isOdd ? 14.0 : 0); x < x1 + 14; x += 28) {
          final o = Offset(x, y0 + r * 14);
          final shine = rng.nextDouble();
          c.drawPath(
            Path()..addPolygon([
              o + const Offset(0, -14),
              o + const Offset(14, 0),
              o + const Offset(0, 14),
              o + const Offset(-14, 0),
            ], true),
            _fill(Color.fromRGBO(255, 255, 255, shine * .38)),
          );
        }
      }
    case Build.dark: // 붉게 갈라진 틈과 별빛
      line
        ..color = const Color(0x8CE0468F)
        ..strokeWidth = 1.6;
      for (var x = x0 + 12; x < x1; x += 40) {
        var o = Offset(x + rng.nextDouble() * 16, y0);
        while (o.dy < ground) {
          final next = o + Offset(rng.nextDouble() * 22 - 11, 14);
          c.drawLine(o, next, line);
          o = next;
        }
      }
      for (var i = 0; i < b.w * b.floors ~/ 2; i++) {
        c.drawCircle(
          Offset(
            x0 + rng.nextDouble() * (x1 - x0),
            y0 + rng.nextDouble() * (ground - y0),
          ),
          1.3,
          _fill(const Color(0xB3E9D8FF)),
        );
      }
    case Build.alloy: // 빛나는 육각 판
      line.color = const Color(0x5980F0FF);
      for (var r = 0; y0 + r * 21 < ground + 24; r++) {
        for (var x = x0 + (r.isOdd ? 12.0 : 0); x < x1 + 24; x += 24) {
          final o = Offset(x, y0 + r * 21);
          c.drawPath(
            Path()..addPolygon([
              for (var k = 0; k < 6; k++)
                o + Offset.fromDirection(pi / 6 + k * pi / 3, 13.5),
            ], true),
            line..style = PaintingStyle.stroke,
          );
        }
      }
  }
  c.restore();
}

void _paintSchool(Canvas c, School s) {
  final st = s.stage, night = st.theme == SkyTheme.night;
  final rng = Random(9);
  const shadow = Color(0x29000000);

  for (final b in st.blocks) {
    final top = rows - b.floors * floorH;
    final wall = Color(b.wall), trim = Color(b.trim);
    _rect(c, b.x, top, b.w, b.floors * floorH, wall);
    _texture(c, st.build, b, top, rng);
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
        display(12, Colors.white),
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
      st.sign,
      Offset(cx, (rows - 6) * cell + 11.5),
      display(17, Colors.white),
      b.w * cell - 12,
    );
  }
}

extension on int {
  double get isOddOffset => isOdd ? 6 : 0; // 벽돌을 한 줄씩 엇갈리게
}
