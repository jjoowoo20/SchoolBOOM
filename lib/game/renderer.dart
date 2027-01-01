import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../ui/theme.dart';
import 'config.dart';
import 'engine.dart';
import 'school.dart';
import 'school_art.dart';

class _Sky {
  const _Sky(
    this.top,
    this.bottom,
    this.hill,
    this.apt,
    this.ground,
    this.edge,
    this.tree,
    this.sun,
  );
  final Color top, bottom, hill, apt, ground, edge, tree, sun;
}

const _skies = {
  SkyTheme.day: _Sky(
    Color(0xFF4DB4DC),
    Color(0xFFBFE8EA),
    Color(0xFF7FB98A),
    Color(0xFFA9D3D6),
    Color(0xFFD9B77C),
    Color(0xFFBD9558),
    Color(0xFF4C9463),
    Color(0xFFFFF3B8),
  ),
  SkyTheme.dusk: _Sky(
    Color(0xFF5A4A86),
    Color(0xFFFF9E6B),
    Color(0xFF7A5B7D),
    Color(0xFFB9748A),
    Color(0xFFB98A62),
    Color(0xFF936545),
    Color(0xFF4D5A5C),
    Color(0xFFFFE08A),
  ),
  SkyTheme.night: _Sky(
    Color(0xFF101B3C),
    Color(0xFF3D5785),
    Color(0xFF1F3050),
    Color(0xFF2B3F66),
    Color(0xFF6C6D78),
    Color(0xFF4E4F5C),
    Color(0xFF1C3A40),
    Color(0xFFF4EFD4),
  ),
};

/// 화면 좌표와 게임 좌표를 잇는다.
class Viewport {
  Viewport(this.size, Stage st, double topInset) {
    final x0 = st.left * cell, x1 = st.right * cell;
    final hud = topInset + (size.height < 400 ? 44 : 100);
    final needW = x1 - x0 + (size.width < 700 ? 40 : 220);
    final needH = ground - st.top * cell + 66;
    scale = min(
      min(size.width / needW, max(80, size.height - hud) / needH),
      1.7,
    );
    // 세로로 긴 화면에서는 땅을 올려서 학교를 가운데 쪽에 둔다
    final spare = max(0.0, size.height - hud - needH * scale);
    ox = size.width / 2 - (x0 + x1) / 2 * scale;
    oy = size.height - 26 * scale - spare * .35 - ground * scale;
  }
  final Size size;
  late final double scale, ox, oy;

  Offset toWorld(Offset p) => Offset((p.dx - ox) / scale, (p.dy - oy) / scale);
}

/// 매 프레임 게임 상태를 그린다. 캐시한 이미지와 버퍼를 들고 있으므로 [dispose]가 필요하다.
class WorldRenderer {
  WorldRenderer(this.art) {
    _sprites = _makeSprites();
  }
  final SchoolArt art;
  final _rng = Random();
  late final ui.Image _sprites;
  ui.Image? _bg;
  Viewport? _bgFor;
  bool calm = false; // 움직임 줄이기
  bool showAim = false; // 마우스일 때만 조준 원 표시

  static const _maxSprites = cols * rows;
  final _xf = Float32List(_maxSprites * 4), _src = Float32List(_maxSprites * 4);
  final _cxf = Float32List(_maxSprites * 4),
      _csrc = Float32List(_maxSprites * 4);
  int _n = 0, _cn = 0;
  final _labels = <FloatText, (TextPainter, TextPainter)>{};

  void dispose() {
    _sprites.dispose();
    _bg?.dispose();
    for (final (a, b) in _labels.values) {
      a.dispose();
      b.dispose();
    }
  }

  // 먼지, 시험지 두 종류, 책상을 한 장에 모아 한 번에 그린다
  static const _puffAt = Rect.fromLTWH(0, 0, 64, 64);
  static const _paperAt = Rect.fromLTWH(66, 0, 32, 40);
  static const _zeroAt = Rect.fromLTWH(100, 0, 32, 40);
  static const _deskAt = Rect.fromLTWH(134, 0, 60, 48);
  static const _spriteScale = 2.0;

  static ui.Image _makeSprites() {
    final rec = ui.PictureRecorder(), c = Canvas(rec);
    c.drawCircle(
      const Offset(32, 32),
      32,
      Paint()
        ..shader = ui.Gradient.radial(
          const Offset(32, 32),
          32,
          const [Color(0xFFE2D6C2), Color(0x99D6C8B2), Color(0x00D2C4AE)],
          [.1, .6, 1],
        ),
    );
    void at(Rect r, void Function() draw) {
      c.save();
      c.translate(r.center.dx, r.center.dy);
      c.scale(_spriteScale);
      draw();
      c.restore();
    }

    final red = _s(0xFFE0402B, 1.6)..strokeCap = StrokeCap.butt;
    for (final zero in [false, true]) {
      at(zero ? _zeroAt : _paperAt, () {
        c.drawRect(const Rect.fromLTWH(-7, -9, 14, 18), _f(0xFFFFFDF4));
        final line = _f(0xFFB5B0A2);
        c.drawRect(const Rect.fromLTWH(-5, -2, 10, 1.4), line);
        c.drawRect(const Rect.fromLTWH(-5, 2, 10, 1.4), line);
        c.drawRect(const Rect.fromLTWH(-5, 6, 7, 1.4), line);
        if (zero) {
          c.drawCircle(const Offset(3, -5), 2.6, red);
        } else {
          c.drawLine(const Offset(-1, -8), const Offset(5, -2), red);
        }
      });
    }
    at(_deskAt, () {
      final steel = _s(0xFF5F6B75, 2.6)..strokeCap = StrokeCap.butt;
      c.drawLine(const Offset(-11, -4), const Offset(-11, 11), steel);
      c.drawLine(const Offset(11, -4), const Offset(11, 11), steel);
      c.drawRect(const Rect.fromLTWH(-14, -9, 28, 5), _f(0xFFC8935A));
    });
    final pic = rec.endRecording(), img = pic.toImageSync(196, 64);
    pic.dispose();
    return img;
  }

  // 매 프레임 새로 만들지 않고 돌려 쓰는 버퍼. 모자라면 두 배로 늘린다.
  var _qPos = Float32List(1024 * 12), _qCol = Int32List(1024 * 6);
  var _sXf = Float32List(512 * 4), _sSrc = Float32List(512 * 4);
  var _sCol = Int32List(512);
  int _qn = 0, _sn = 0;

  static int _alpha(int argb, double a) =>
      (a * 255).round() << 24 | argb & 0xFFFFFF;

  void _quad(Particle p, double w, double h, double alpha) {
    if (_qn * 6 >= _qCol.length) {
      _qPos = Float32List(_qPos.length * 2)..setAll(0, _qPos);
      _qCol = Int32List(_qCol.length * 2)..setAll(0, _qCol);
    }
    final cs = cos(p.rot), sn = sin(p.rot);
    final ax = w * cs, ay = w * sn, bx = -h * sn, by = h * cs;
    final x0 = p.x - ax - bx, y0 = p.y - ay - by;
    final x1 = p.x + ax - bx, y1 = p.y + ay - by;
    final x2 = p.x + ax + bx, y2 = p.y + ay + by;
    final x3 = p.x - ax + bx, y3 = p.y - ay + by;
    final o = _qn * 12, v = _qPos;
    v[o] = v[o + 6] = x0;
    v[o + 1] = v[o + 7] = y0;
    v[o + 2] = x1;
    v[o + 3] = y1;
    v[o + 4] = v[o + 8] = x2;
    v[o + 5] = v[o + 9] = y2;
    v[o + 10] = x3;
    v[o + 11] = y3;
    _qCol.fillRange(_qn * 6, _qn * 6 + 6, _alpha(p.color, alpha));
    _qn++;
  }

  void _stamp(
    Rect src,
    double x,
    double y,
    double scale,
    double rot,
    double alpha,
  ) {
    if (_sn >= _sCol.length) {
      _sXf = Float32List(_sXf.length * 2)..setAll(0, _sXf);
      _sSrc = Float32List(_sSrc.length * 2)..setAll(0, _sSrc);
      _sCol = Int32List(_sCol.length * 2)..setAll(0, _sCol);
    }
    final o = _sn * 4, cs = cos(rot) * scale, sn = sin(rot) * scale;
    final hw = src.width / 2, hh = src.height / 2;
    _sXf[o] = cs;
    _sXf[o + 1] = sn;
    _sXf[o + 2] = x - cs * hw + sn * hh;
    _sXf[o + 3] = y - sn * hw - cs * hh;
    _sSrc[o] = src.left;
    _sSrc[o + 1] = src.top;
    _sSrc[o + 2] = src.right;
    _sSrc[o + 3] = src.bottom;
    _sCol[_sn++] = _alpha(0xFFFFFF, alpha);
  }

  double _r(double a, double b) => a + _rng.nextDouble() * (b - a);

  void paint(Canvas c, Engine g, Viewport v, double dpr) {
    if (!identical(_bgFor, v)) {
      _bg?.dispose();
      _bg = _paintBackground(v, dpr);
      _bgFor = v;
    }
    final full = Offset.zero & v.size;
    c.save();
    c.clipRect(full);
    c.drawImageRect(
      _bg!,
      Rect.fromLTWH(0, 0, _bg!.width.toDouble(), _bg!.height.toDouble()),
      full,
      Paint(),
    );
    c.save();
    final sh = g.shake * (calm ? .15 : 1) * v.scale;
    c.translate(v.ox + _r(-sh, sh), v.oy + _r(-sh, sh));
    c.scale(v.scale);

    _paintCells(c, g);
    for (final e in g.entities) {
      c.save();
      _paintEntity(c, e, g.sky);
      c.restore();
    }
    _paintHeap(c, g);
    if (g.stage.boss != null) _paintFace(c, g);
    _paintParticles(c, g);
    for (final b in g.hazards.bots) {
      _paintBot(c, b);
    }
    if (g.hazards.shieldUp) _paintShield(c, g);
    if (g.phase == Phase.play) _paintTool(c, g);
    _paintTexts(c, g, v);
    c.restore();
    if (g.flash > .02 && !calm) {
      c.drawRect(
        full,
        Paint()..color = Color.fromRGBO(255, 244, 214, min(1, g.flash) * .75),
      );
    }
    c.restore();
  }

  // ───────── 학교 칸들 ─────────
  void _sprite(Cell e, double x, double y) {
    var i = _n++ * 4;
    _xf[i] = 1 / artScale;
    _xf[i + 1] = 0;
    _xf[i + 2] = x;
    _xf[i + 3] = y;
    _src[i] = e.sx * tile;
    _src[i + 1] = e.sy * tile;
    _src[i + 2] = (e.sx + 1) * tile;
    _src[i + 3] = (e.sy + 1) * tile;
    if (!e.cracked) return;
    i = _cn++ * 4;
    final k = (e.sx * 7 + e.sy * 13) % crackTiles;
    _cxf[i] = 1 / artScale;
    _cxf[i + 1] = 0;
    _cxf[i + 2] = x;
    _cxf[i + 3] = y;
    _csrc[i] = k * tile;
    _csrc[i + 1] = rows * tile;
    _csrc[i + 2] = (k + 1) * tile;
    _csrc[i + 3] = (rows + 1) * tile;
  }

  void _paintCells(Canvas c, Engine g) {
    _n = _cn = 0;
    for (var i = 0; i < g.grid.length; i++) {
      final e = g.grid[i];
      if (e != null) _sprite(e, i % cols * cell, i ~/ cols * cell);
    }
    for (final ch in g.chunks) {
      final w = min(1.5, ch.vy / 260), jx = _r(-w, w);
      for (final e in ch.cells.values) {
        _sprite(e, e.x * cell + jx, e.y * cell + ch.off);
      }
    }
    // 칸 사이에 실금이 보이지 않게 안티앨리어싱을 끈다
    final p = Paint()
      ..isAntiAlias = false
      ..filterQuality = FilterQuality.low;
    void draw(Float32List xf, Float32List src, int n) {
      if (n == 0) return;
      c.drawRawAtlas(
        art.image,
        Float32List.sublistView(xf, 0, n * 4),
        Float32List.sublistView(src, 0, n * 4),
        null,
        null,
        null,
        p,
      );
    }

    draw(_xf, _src, _n);
    draw(_cxf, _csrc, _cn);
  }

  void _paintHeap(Canvas c, Engine g) {
    final path = Path()..moveTo(-20, ground + 2);
    for (var i = 0; i <= cols; i++) {
      var s = 0.0;
      for (var j = max(0, i - 3); j <= min(cols - 1, i + 2); j++) {
        s += g.heap[j];
      }
      path.lineTo(i * cell, ground + 2 - s / 6 * g.jitter[i]);
    }
    path
      ..lineTo(worldW + 20, ground + 2)
      ..close();
    c.drawPath(path, Paint()..color = const Color(0xFF8F8372));
  }

  void _paintParticles(Canvas c, Engine g) {
    _qn = _sn = 0;
    for (final p in g.parts) {
      final a = min(1.0, p.life * 2.5);
      switch (p.kind) {
        case Bit.shard:
          _quad(p, p.w / 2, p.h / 2, a);
        case Bit.spark:
          final z = (3 + p.life * 7) / 2;
          _quad(p, z, z, a);
        case Bit.paper:
          _stamp(
            p.zero ? _zeroAt : _paperAt,
            p.x,
            p.y,
            1 / _spriteScale,
            p.rot,
            a,
          );
        case Bit.desk:
          _stamp(_deskAt, p.x, p.y, 1 / _spriteScale, p.rot, a);
      }
    }
    for (final d in g.dusts) {
      _stamp(
        _puffAt,
        d.x,
        d.y,
        d.r / 32,
        0,
        d.alpha * (d.life * 1.6).clamp(0, 1),
      );
    }
    if (_qn > 0) {
      final v = ui.Vertices.raw(
        ui.VertexMode.triangles,
        Float32List.sublistView(_qPos, 0, _qn * 12),
        colors: Int32List.sublistView(_qCol, 0, _qn * 6),
      );
      c.drawVertices(v, BlendMode.dst, Paint());
      v.dispose();
    }
    if (_sn > 0) {
      c.drawRawAtlas(
        _sprites,
        Float32List.sublistView(_sXf, 0, _sn * 4),
        Float32List.sublistView(_sSrc, 0, _sn * 4),
        Int32List.sublistView(_sCol, 0, _sn),
        BlendMode.modulate,
        null,
        Paint()..filterQuality = FilterQuality.low,
      );
    }
  }

  // ───────── 움직이는 것들 ─────────
  static Paint _f(int argb) => Paint()..color = Color(argb);
  static Paint _s(int argb, double w) => Paint()
    ..color = Color(argb)
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = w;

  void _paintEntity(Canvas c, Entity e, double sky) {
    switch (e) {
      case Delayed() || Quake():
        break;
      case Boom():
        final q = 1 - pow(1 - e.t, 3).toDouble(), a = max(0.0, 1 - e.t);
        final o = Offset(e.x, e.y);
        c.drawCircle(
          o,
          e.r * q,
          Paint()..color = Color(e.color).withValues(alpha: a),
        );
        c.drawCircle(
          o,
          e.r * q * .62 * (1 - e.t * .6),
          Paint()..color = Color.fromRGBO(255, 246, 214, a),
        );
        c.drawCircle(
          o,
          e.r * (.4 + q),
          _s(0xFFFFFFFF, 7 * a)..color = Color.fromRGBO(255, 255, 255, a),
        );
      case Bomb():
        c.translate(e.x, e.y);
        c.scale(1 + max(0, .4 - e.fuse) * .8);
        final red = e.fuse < .5 && e.fuse * 14 % 2 < 1;
        c.drawCircle(Offset.zero, 15, _f(red ? 0xFFE0402B : 0xFF30343A));
        c.drawCircle(const Offset(-5, -5), 3.6, _f(0xFF767D86));
        c.drawPath(
          Path()
            ..moveTo(7, -13)
            ..quadraticBezierTo(10, -23, 19, -21),
          _s(0xFFB9793F, 3),
        );
        c.drawCircle(const Offset(19, -21), _r(3, 7), _f(0xFFFFD84D));
      case Chalk():
        c.translate(e.x, e.y);
        c.rotate(atan2(e.vy, e.vx));
        c.drawRect(Rect.fromLTWH(-17 - _r(6, 18), -3, 14, 6), _f(0xFFFF9D2E));
        c.drawRect(const Rect.fromLTWH(-17, -5, 34, 10), _f(e.color));
        c.drawRect(const Rect.fromLTWH(-17, 1, 34, 4), _f(0x26000000));
      case Paw():
        _paintPaw(c, e);
      case Fist():
        _paintFist(c, e);
      case Dino():
        _paintDino(c, e);
      case BlackHole():
        _paintHole(c, e);
      case BowlingBall():
        const r = BowlingBall.radius;
        c.translate(e.x, ground - r);
        c.rotate(e.rot);
        c.drawCircle(Offset.zero, r, _f(0xFF1C2F6B));
        c.drawCircle(const Offset(-12, -14), r * .45, _f(0x33FFFFFF));
        c.drawArc(
          Rect.fromCircle(center: Offset.zero, radius: r * .78),
          .4,
          1.6,
          false,
          _s(0x55FFFFFF, 5),
        );
        c.drawCircle(const Offset(8, -20), 6, _f(0xFF0A1230));
        c.drawCircle(const Offset(22, -10), 6, _f(0xFF0A1230));
        c.drawCircle(const Offset(10, -2), 6.5, _f(0xFF0A1230));
      case AcidCloud():
        _paintCloud(c, e);
      case Lunch():
        c.translate(e.x, e.y);
        c.rotate(e.t * 9);
        _paintDish(c, e.dish);
      case Wrecker():
        final o = Offset(e.x, e.y), hook = Offset(e.tx, e.ty - Wrecker.cable);
        final rope = _s(0xFF3A3F45, 4.5);
        if (e.hit) {
          // 치고 돌아갈 때는 서서히 위로 걷힌다
          c.translate(0, -pow(e.t / Wrecker.back, 3) * 900);
        } else {
          for (var i = 1; i < 4; i++) {
            final a = e.angle - e.dir * i * .09;
            c.drawCircle(
              Offset(
                e.tx + sin(a) * Wrecker.cable,
                e.ty - Wrecker.cable + cos(a) * Wrecker.cable,
              ),
              Wrecker.radius,
              Paint()..color = Color.fromRGBO(75, 83, 91, .28 - i * .07),
            );
          }
        }
        c.drawLine(hook - const Offset(0, 2000), hook, rope);
        c.drawLine(hook, o, rope);
        c.drawCircle(o, Wrecker.radius, _f(0xFF3B434B));
        c.drawCircle(o, Wrecker.radius - 3, _f(0xFF59646E));
        c.drawCircle(o - const Offset(10, 10), 8, _f(0xFFA9B5BF));
      case Tornado():
        for (var i = 0; i < 26; i++) {
          final h = i / 25,
              y = ground - h * (ground - sky + 40),
              w = 14 + h * 100;
          c.drawArc(
            Rect.fromCenter(
              center: Offset(e.xAt(y), y),
              width: w * 2,
              height: 14 + h * 26,
            ),
            e.t * 13 + i * .7,
            4.2,
            false,
            _s(i % 3 != 0 ? 0x80C4CDCC : 0x8C6E7A7E, 9 + h * 12),
          );
        }
      case Meteor():
        _dashedCircle(c, Offset(e.tx, e.ty), 60, _s(0xD9E0402B, 4));
        c.translate(e.x, e.y);
        c.rotate(atan2(e.ty - e.y, e.tx - e.x));
        for (final (l, w, col) in const [
          (230.0, 44.0, 0xFFFF7A2E),
          (150.0, 32.0, 0xFFFFD84D),
        ]) {
          c.drawPath(
            Path()..addPolygon([
              Offset(0, -w),
              Offset(-l * _r(.85, 1.1), 0),
              Offset(0, w),
            ], true),
            _f(col),
          );
        }
        c.rotate(e.t * 5);
        c.drawPath(
          Path()..addPolygon([
            for (var i = 0; i < 9; i++)
              Offset.fromDirection(i / 9 * 2 * pi, i.isOdd ? 42 : 49),
          ], true),
          _f(0xFF7A5442),
        );
        final pit = _f(0xFF523527);
        c.drawCircle(const Offset(-14, -10), 10, pit);
        c.drawCircle(const Offset(16, 6), 8, pit);
        c.drawCircle(const Offset(-4, 20), 6, pit);
    }
  }

  /// 시계탑에 붙은 보스의 얼굴. 그 자리가 부서지면 사라진다.
  void _paintFace(Canvas c, Engine g) {
    final main = g.stage.blocks.firstWhere((b) => b.main);
    final top = rows - main.floors * floorH, mid = main.x + main.w ~/ 2;
    final hurt = g.goal == null ? 0.0 : g.percent / g.goal!;
    bool there(int dx, int dy) => g.grid[(top + dy) * cols + mid + dx] != null;
    final cx = (main.x + main.w / 2) * cell, y = (top + 5) * cell;
    final white = _f(0xFFFFFDF4), black = _f(0xFF1B1420);
    for (final side in [-1, 1]) {
      if (!there(side * 3, 5)) continue;
      final o = Offset(cx + side * 34, y);
      c.drawCircle(o, 24, black);
      c.drawCircle(o, 21, white);
      final look = Offset(g.px, g.py) - o;
      final d = max(1.0, look.distance);
      c.drawCircle(o + look / d * 9, 9, _f(0xFFE0402B));
      c.drawCircle(o + look / d * 10, 4.5, black);
      // 화날수록 눈썹이 가파르다
      c.drawLine(
        o + Offset(side * 26, -24 - hurt * 10),
        o + Offset(-side * 18, -16 + hurt * 8),
        _s(0xFF1B1420, 9),
      );
    }
    if (!there(0, 10)) return;
    final open = 12 + (g.hazards.angry ? 12 : 0) + sin(g.clock * 5) * 3;
    final mouth = Rect.fromCenter(
      center: Offset(cx, y + 58),
      width: 86,
      height: open * 2,
    );
    c.drawRRect(
      RRect.fromRectAndRadius(mouth, const Radius.circular(10)),
      black,
    );
    final teeth = Path();
    for (var i = 0; i < 6; i++) {
      final x = mouth.left + 5 + i * 13;
      teeth
        ..addPolygon([
          Offset(x, mouth.top + 1),
          Offset(x + 11, mouth.top + 1),
          Offset(x + 5.5, mouth.top + 11),
        ], true)
        ..addPolygon([
          Offset(x, mouth.bottom - 1),
          Offset(x + 11, mouth.bottom - 1),
          Offset(x + 5.5, mouth.bottom - 11),
        ], true);
    }
    c.drawPath(teeth, white);
  }

  void _paintBot(Canvas c, RepairBot b) {
    if (b.welding) {
      final glow = Paint()..color = const Color(0x667FE8FF);
      c.drawCircle(Offset(b.workX, b.workY), _r(9, 16), glow);
      c.drawLine(
        Offset(b.x, b.y + 14),
        Offset(b.workX, b.workY),
        _s(0xFFB9F4FF, _r(1.5, 4)),
      );
    }
    c.save();
    c.translate(b.x, b.y);
    c.scale(1.25);
    final spin = 20 * cos(b.t * 40).abs() + 4;
    c.drawLine(const Offset(0, -26), const Offset(0, -16), _s(0xFF46555F, 3));
    c.drawLine(Offset(-spin, -27), Offset(spin, -27), _s(0xCCDDE6EB, 4));
    c.drawLine(const Offset(-15, 4), const Offset(-24, 12), _s(0xFF6F8291, 5));
    c.drawLine(const Offset(15, 4), const Offset(24, 12), _s(0xFF6F8291, 5));
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-17, -13, 34, 29),
        const Radius.circular(9),
      ),
      _f(b.flash > 0 ? 0xFFFFFFFF : 0xFFDDE6EB),
    );
    // 안전모와 얼굴
    c.drawArc(
      const Rect.fromLTWH(-18, -24, 36, 26),
      pi,
      pi,
      true,
      _f(0xFFFFB52E),
    );
    c.drawRect(const Rect.fromLTWH(-21, -12, 42, 4), _f(0xFFE0922B));
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-12, -5, 24, 12),
        const Radius.circular(5),
      ),
      _f(0xFF22313A),
    );
    c.drawCircle(const Offset(-5, 1), 3, _f(0xFF7FE8FF));
    c.drawCircle(const Offset(5, 1), 3, _f(0xFF7FE8FF));
    c.restore();
    final life = b.hp / b.maxHp;
    if (life < 1) {
      c.drawRect(Rect.fromLTWH(b.x - 22, b.y - 48, 44, 5), _f(0x99000000));
      c.drawRect(
        Rect.fromLTWH(b.x - 22, b.y - 48, 44 * max(0, life), 5),
        _f(0xFFFF7A63),
      );
    }
  }

  void _paintShield(Canvas c, Engine g) {
    final h = g.hazards, dome = h.dome, left = h.shield / h.shieldMax;
    c.save();
    c.clipRect(Rect.fromLTRB(-2000, -3000, worldW + 2000, ground));
    final oval = Rect.fromLTRB(dome.$1, dome.$2, dome.$3, dome.$4);
    c.drawOval(
      oval,
      Paint()..color = Color.fromRGBO(120, 220, 255, .12 + h.shieldFlash * .3),
    );
    c.drawOval(
      oval,
      _s(0xFF9BE9FF, 3 + left * 4)
        ..color = Color.fromRGBO(155, 233, 255, .45 + left * .5),
    );
    // 약해질수록 금이 는다
    final crack = _s(0xCCFFFFFF, 2.5);
    final n = ((1 - left) * 9).floor();
    for (var i = 0; i < n; i++) {
      final a = pi + pi * (i + .7) / 10;
      final o = Offset(
        oval.center.dx + cos(a) * oval.width / 2,
        oval.center.dy + sin(a) * oval.height / 2,
      );
      final inward = (oval.center - o) / 9;
      c.drawPath(
        Path()
          ..moveTo(o.dx, o.dy)
          ..relativeLineTo(inward.dx + 9, inward.dy)
          ..relativeLineTo(inward.dx - 16, inward.dy + 6)
          ..relativeLineTo(inward.dx + 6, inward.dy),
        crack,
      );
    }
    c.restore();
  }

  void _paintCloud(Canvas c, AcidCloud e) {
    c.translate(e.x, e.y);
    final grow = min(1.0, e.t * 3) * min(1.0, (AcidCloud.life - e.t) * 3);
    // 빗줄기
    final rain = Path();
    for (var i = 0; i < 26; i++) {
      final x = (i / 25 * 2 - 1) * AcidCloud.half;
      final y = 30 + (e.t * 900 + i * 137) % (ground - e.y - 30);
      rain
        ..moveTo(x, y)
        ..lineTo(x - 3, y + 26);
    }
    c.drawPath(rain, _s(0xB39BE34A, 3.5));
    c.scale(max(.01, grow));
    final dark = _f(0xFF5E7A35), light = _f(0xFF86A84C);
    for (final (x, y, r) in const [
      (-105.0, 8.0, 36.0),
      (-55.0, -18.0, 50.0),
      (10.0, -30.0, 58.0),
      (70.0, -12.0, 46.0),
      (112.0, 10.0, 32.0),
    ]) {
      c.drawCircle(Offset(x, y + 8), r, dark);
    }
    for (final (x, y, r) in const [
      (-105.0, 4.0, 32.0),
      (-55.0, -24.0, 45.0),
      (10.0, -37.0, 52.0),
      (70.0, -18.0, 41.0),
      (112.0, 6.0, 28.0),
    ]) {
      c.drawCircle(Offset(x, y), r, light);
    }
    final ink = _f(0xFF22301A);
    c.drawCircle(const Offset(-22, -14), 7, ink);
    c.drawCircle(const Offset(30, -14), 7, ink);
    c.drawLine(
      const Offset(-36, -30),
      const Offset(-12, -24),
      _s(0xFF22301A, 5),
    );
    c.drawLine(const Offset(44, -30), const Offset(20, -24), _s(0xFF22301A, 5));
    c.drawArc(
      const Rect.fromLTWH(-12, 0, 32, 18),
      pi,
      pi,
      false,
      _s(0xFF22301A, 5),
    );
  }

  void _paintDish(Canvas c, Dish d) {
    RRect box(double l, double t, double w, double h, double r) =>
        RRect.fromRectAndRadius(Rect.fromLTWH(l, t, w, h), Radius.circular(r));
    switch (d) {
      case Dish.rice:
        c.drawCircle(const Offset(0, -4), 15, _f(0xFFFFFDF4));
        c.drawArc(
          const Rect.fromLTWH(-19, -19, 38, 38),
          0,
          pi,
          true,
          _f(0xFF9FB3BF),
        );
      case Dish.egg:
        c.drawOval(const Rect.fromLTWH(-20, -14, 40, 28), _f(0xFFFFFDF4));
        c.drawCircle(const Offset(2, -1), 9, _f(0xFFFFB52E));
      case Dish.chicken:
        c.drawLine(const Offset(6, 6), const Offset(20, 20), _s(0xFFFFF4E2, 7));
        c.drawCircle(const Offset(-4, -4), 16, _f(0xFFB9682B));
        c.drawCircle(const Offset(-9, -9), 6, _f(0xFFE08A3C));
      case Dish.milk:
        c.drawRRect(box(-12, -12, 24, 32, 3), _f(0xFFF4FAFF));
        c.drawPath(
          Path()..addPolygon(const [
            Offset(-12, -12),
            Offset(0, -24),
            Offset(12, -12),
          ], true),
          _f(0xFF4DA3E0),
        );
        c.drawRect(const Rect.fromLTWH(-12, 0, 24, 9), _f(0xFF4DA3E0));
      case Dish.soup:
        c.drawArc(
          const Rect.fromLTWH(-20, -22, 40, 42),
          0,
          pi,
          true,
          _f(0xFF5F6B75),
        );
        c.drawOval(const Rect.fromLTWH(-20, -7, 40, 12), _f(0xFFE0A03C));
        c.drawRect(const Rect.fromLTWH(-6, -5, 7, 7), _f(0xFFFFFDF4));
      case Dish.kimchi:
        c.drawRRect(box(-17, -12, 34, 24, 8), _f(0xFFE0402B));
        c.drawRRect(box(-11, -8, 10, 16, 4), _f(0xFFFFC9A8));
        c.drawRRect(box(3, -8, 9, 16, 4), _f(0xFF9BC45A));
    }
  }

  void _paintFist(Canvas c, Fist e) {
    c.translate(e.x, e.y);
    c.scale(e.dir.toDouble(), 1); // 오른쪽을 보고 그린 뒤 뒤집는다
    final arm = _f(0xFF6F8291), joint = _f(0xFF46555F);
    c.drawRect(const Rect.fromLTWH(-1500, -24, 1450, 48), arm);
    for (var i = 1; i < 18; i++) {
      c.drawRect(Rect.fromLTWH(-50 - i * 80, -30, 16, 60), joint);
    }
    if (!e.landed) {
      final flame = Path()
        ..addPolygon([
          const Offset(-60, -34),
          Offset(-60 - _r(50, 90), -48),
          const Offset(-60, -20),
          Offset(-60 - _r(50, 90), 48),
          const Offset(-60, 34),
        ], true);
      c.drawPath(flame, _f(0xFFFF9D2E));
    }
    RRect box(double l, double t, double w, double h, double r) =>
        RRect.fromRectAndRadius(Rect.fromLTWH(l, t, w, h), Radius.circular(r));
    c.drawRRect(box(-66, -40, 34, 80, 8), _f(0xFFE0402B)); // 손목
    c.drawRRect(box(-38, -46, 74, 92, 14), _f(0xFFB9C6CF));
    for (var i = 0; i < 4; i++) {
      c.drawRRect(box(22, -46 + i * 23, 34, 21, 8), _f(0xFFDDE6EB));
    }
    c.drawRRect(box(-18, 20, 52, 22, 10), _f(0xFF93A5B1)); // 엄지
    c.drawCircle(const Offset(-8, -14), 11, _f(0xFFFFD84D));
  }

  void _paintDino(Canvas c, Dino e) {
    c.translate(e.x, ground);
    c.scale(e.dir.toDouble(), 1);
    final phase = e.t / Dino.stride * pi, bob = sin(phase * 2) * 5;
    final skin = _f(0xFF5FA653), dark = _f(0xFF47833E);
    final belly = _f(0xFFD5E8A8);
    void leg(double x, double swing, Paint p) {
      final lift = max(0.0, swing) * 22;
      c.drawPath(
        Path()..addPolygon([
          Offset(x - 22, -92 + bob),
          Offset(x + 24, -92 + bob),
          Offset(x + 16 + swing * 24, -8 - lift),
          Offset(x + 40 + swing * 24, -lift),
          Offset(x - 12 + swing * 24, -lift),
        ], true),
        p,
      );
    }

    leg(14, sin(phase + pi), dark);
    // 꼬리
    c.drawPath(
      Path()
        ..moveTo(-20, -140 + bob)
        ..quadraticBezierTo(-110, -120 + bob, -170, -70 + sin(phase) * 18)
        ..quadraticBezierTo(-100, -66 + bob, -14, -74 + bob)
        ..close(),
      skin,
    );
    c.drawOval(Rect.fromLTWH(-48, -162 + bob, 112, 100), skin);
    c.drawOval(Rect.fromLTWH(-6, -140 + bob, 62, 74), belly);
    // 목과 머리
    c.drawPath(
      Path()..addPolygon([
        Offset(10, -150 + bob),
        Offset(48, -206 + bob),
        Offset(82, -196 + bob),
        Offset(60, -110 + bob),
      ], true),
      skin,
    );
    final bite = (1 + sin(e.t * 16)) * .16;
    c.save();
    c.translate(56, -196 + bob);
    c.save();
    c.rotate(bite);
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-6, 4, 76, 18),
        const Radius.circular(8),
      ),
      dark,
    );
    c.restore();
    c.rotate(-bite * .6);
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-20, -34, 100, 40),
        const Radius.circular(15),
      ),
      skin,
    );
    final teeth = Path();
    for (var i = 0; i < 5; i++) {
      final x = 24.0 + i * 11;
      teeth.addPolygon([
        Offset(x, 5),
        Offset(x + 9, 5),
        Offset(x + 4.5, 14),
      ], true);
    }
    c.drawPath(teeth, _f(0xFFFFFDF4));
    c.drawCircle(const Offset(18, -18), 8, _f(0xFFFFFDF4));
    c.drawCircle(const Offset(21, -18), 4, _f(0xFF2B2A28));
    c.restore();
    // 짧은 팔과 등지느러미
    c.drawLine(
      Offset(48, -122 + bob),
      Offset(72, -112 + bob + sin(e.t * 12) * 5),
      _s(0xFF47833E, 10),
    );
    final spikes = Path();
    for (var i = 0; i < 5; i++) {
      final x = -44.0 + i * 18, y = -146 - sin(i / 4 * pi) * 16 + bob;
      spikes.addPolygon([
        Offset(x, y + 6),
        Offset(x + 9, y - 14),
        Offset(x + 18, y + 4),
      ], true);
    }
    c.drawPath(spikes, _f(0xFFFF9D2E));
    leg(-12, sin(phase), skin);
  }

  void _paintHole(Canvas c, BlackHole e) {
    c.translate(e.x, e.y);
    c.scale(e.size);
    c.drawCircle(
      Offset.zero,
      120,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset.zero,
          120,
          const [Color(0xCC1A0B2E), Color(0x99703BC0), Color(0x00703BC0)],
          const [.25, .6, 1],
        ),
    );
    for (var i = 0; i < 9; i++) {
      final r = 40.0 + i * 8;
      c.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: r),
        -e.t * (9 - i * .6) + i * 1.3,
        1.7,
        false,
        _s(i.isOdd ? 0xCCE3C2FF : 0xCCB86BFF, 4.5 - i * .35),
      );
    }
    c.drawCircle(Offset.zero, 34, _f(0xFF07030F));
    c.drawCircle(Offset.zero, 35, _s(0xFFF4E4FF, 3));
  }

  void _paintPaw(Canvas c, Paw e) {
    c.translate(e.x, e.y);
    // 세로로 긴 화면에서도 팔이 끊겨 보이지 않을 만큼 길게
    c.drawRect(const Rect.fromLTWH(-52, -1800, 104, 1770), _f(0xFFF2A14B));
    final stripes = Path();
    for (var i = 1; i < 20; i++) {
      final y = -i * 82.0;
      stripes
        ..addPolygon([
          Offset(-52, y - 60),
          Offset(-8, y - 48),
          Offset(-52, y - 36),
        ], true)
        ..addPolygon([
          Offset(52, y - 80),
          Offset(8, y - 68),
          Offset(52, y - 56),
        ], true);
    }
    c.drawPath(stripes, _f(0xFFD27F2C));
    final fur = _f(0xFFFFF4E2), pad = _f(0xFFFF8FA3);
    c.drawOval(
      Rect.fromCenter(center: const Offset(0, -10), width: 160, height: 136),
      fur,
    );
    const toes = [-54.0, -19.0, 19.0, 54.0];
    for (final x in toes) {
      c.drawCircle(Offset(x, 38 - x.abs() * .28), 26, fur);
    }
    c.drawOval(
      Rect.fromCenter(center: const Offset(0, -14), width: 70, height: 54),
      pad,
    );
    for (final x in toes) {
      c.drawCircle(Offset(x, 36 - x.abs() * .28), 12, pad);
    }
  }

  void _dashedCircle(Canvas c, Offset o, double r, Paint p) {
    final n = max(8, (2 * pi * r / 17).round()), step = 2 * pi / n;
    final rect = Rect.fromCircle(center: o, radius: r);
    p.strokeCap = StrokeCap.butt;
    for (var i = 0; i < n; i++) {
      c.drawArc(rect, i * step, step * .56, false, p);
    }
  }

  void _paintTool(Canvas c, Engine g) {
    if (g.hammerT case final t?) {
      c.save();
      c.translate(g.hammerX + 48, g.hammerY + 34);
      c.rotate(-.1 + (1 - min(1, t * 3)) * .9);
      c.drawRect(const Rect.fromLTWH(-44, -30, 78, 11), _f(0xFFB9793F));
      c.drawRect(const Rect.fromLTWH(-64, -58, 28, 62), _f(0xFF8D99A3));
      c.drawRect(const Rect.fromLTWH(-64, -8, 28, 12), _f(0xFF5F6B75));
      c.restore();
    }
    if (g.tool == Tool.laser) {
      final u = Offset(g.ufoX, g.ufoY);
      if (g.laserOn) {
        for (final (w, col) in const [
          (20.0, 0x596FF2C4),
          (10.0, 0xFF6FF2C4),
          (4.0, 0xFFFFFFFF),
        ]) {
          c.drawLine(
            u + const Offset(0, 14),
            Offset(g.px, g.py),
            _s(col, w * _r(.8, 1.15)),
          );
        }
      }
      c.drawCircle(u - const Offset(0, 5), 25, _f(0xFF7FD4FF));
      c.drawOval(
        Rect.fromCenter(center: u, width: 116, height: 32),
        _f(0xFF8D99A3),
      );
      for (var i = -2; i < 3; i++) {
        final on = ((g.clock * 6).floor() + i).isOdd;
        c.drawCircle(
          u + Offset(i * 20, 3),
          4,
          _f(on ? 0xFFFFD84D : 0xFFE0402B),
        );
      }
      final bar = Rect.fromLTWH(u.dx - 40, u.dy + 22, 80, 7);
      c.drawRect(bar, _f(0x80000000));
      c.drawRect(
        Rect.fromLTWH(bar.left, bar.top, 80 * max(0, g.laserEnergy), 7),
        _f(0xFF6FF2C4),
      );
    } else if (showAim && g.tool.aimRadius > 0) {
      final wait = g.cooldowns[g.tool.index] > 0;
      _dashedCircle(
        c,
        Offset(g.px, g.py),
        g.tool.aimRadius * g.reach(g.tool),
        _s(wait ? 0x4DFFFFFF : 0xD9FFFFFF, 2.5),
      );
    }
  }

  void _paintTexts(Canvas c, Engine g, Viewport v) {
    _labels.removeWhere((t, p) {
      if (g.texts.contains(t)) return false;
      p.$1.dispose();
      p.$2.dispose();
      return true;
    });
    TextPainter make(FloatText t, Paint p) {
      final base = display(t.size);
      return TextPainter(
        text: TextSpan(
          text: t.text,
          style: TextStyle(
            fontFamily: base.fontFamily,
            fontFamilyFallback: base.fontFamilyFallback,
            fontSize: t.size,
            height: 1.1,
            foreground: p,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
    }

    for (final t in g.texts) {
      final (stroke, fill) = _labels[t] ??= (
        make(
          t,
          Paint()
            ..color = Palette.ink
            ..style = PaintingStyle.stroke
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = t.size * .17,
        ),
        make(t, Paint()..color = Color(t.color)),
      );
      // 화면이 작으면 글씨를 키우되 화면 폭을 넘지 않게 한다
      final screenW = v.size.width / v.scale;
      final z = min(
        (1.5 - .5 * min(1, t.t * 7)) * (.8 / v.scale).clamp(1, 1.6),
        (screenW - 24) / fill.width,
      );
      final half = fill.width * z / 2 + 10, lo = -v.ox / v.scale + half;
      final hi = (v.size.width - v.ox) / v.scale - half;
      c.save();
      c.translate(lo > hi ? (lo + hi) / 2 : t.x.clamp(lo, hi), t.y - t.t * 30);
      c.scale(z * (t.t > .9 ? max(0, (1.1 - t.t) / .2) : 1)); // 끝날 때 줄어든다
      final o = Offset(-fill.width / 2, -fill.height / 2);
      stroke.paint(c, o);
      fill.paint(c, o);
      c.restore();
    }
  }

  // ───────── 배경 ─────────
  ui.Image _paintBackground(Viewport v, double dpr) {
    final W = v.size.width, H = v.size.height;
    final rec = ui.PictureRecorder(), c = Canvas(rec)..scale(dpr);
    final theme = art.stage.theme, k = _skies[theme]!;
    final gy = v.oy + ground * v.scale, night = theme == SkyTheme.night;
    final rng = Random(7);
    double r(double a, double b) => a + rng.nextDouble() * (b - a);

    c.drawRect(
      Rect.fromLTWH(0, 0, W, H),
      Paint()
        ..shader = ui.Gradient.linear(Offset.zero, Offset(0, gy), [
          k.top,
          k.bottom,
        ]),
    );
    if (night) {
      for (var i = 0; i < 90; i++) {
        c.drawRect(
          Rect.fromLTWH(r(0, W), r(0, gy * .7), 2, 2),
          Paint()..color = Color.fromRGBO(255, 255, 255, r(.3, .9)),
        );
      }
    }
    c.drawCircle(
      Offset(W * .82, gy * (theme == SkyTheme.dusk ? .62 : .3)),
      min(42, W * .08),
      Paint()..color = k.sun,
    );
    void blob(
      Color color,
      List<(double, double, double)> circles, [
      Rect? box,
    ]) {
      var path = Path();
      for (final (x, y, q) in circles) {
        path = Path.combine(
          PathOperation.union,
          path,
          Path()..addOval(Rect.fromCircle(center: Offset(x, y), radius: q)),
        );
      }
      if (box != null) {
        path = Path.combine(PathOperation.union, path, Path()..addRect(box));
      }
      c.drawPath(path, Paint()..color = color);
    }

    if (!night) {
      for (var i = 0; i < 6; i++) {
        final x = r(0, W), y = gy * r(.12, .52), q = r(14, 30);
        blob(const Color(0x8CFFFFFF), [
          (x, y, q),
          (x + q * 1.2, y - q * .4, q * 1.2),
          (x + q * 2.6, y, q),
        ], Rect.fromLTWH(x, y, q * 2.6, q));
      }
    }
    final u = max(.55, v.scale);
    final apt = Paint()..color = k.apt;
    final win = Paint()
      ..color = night ? const Color(0x73FFE18C) : const Color(0x47FFFFFF);
    for (var x = -20.0; x < W;) {
      final w = r(46, 86) * u, h = r(110, 260) * u;
      c.drawRect(Rect.fromLTWH(x, gy - h, w, h), apt);
      for (var yy = gy - h + 10 * u; yy < gy - 10; yy += 14 * u) {
        for (var xx = x + 7 * u; xx < x + w - 8 * u; xx += 12 * u) {
          if (rng.nextDouble() < .6) {
            c.drawRect(Rect.fromLTWH(xx, yy, 6 * u, 6 * u), win);
          }
        }
      }
      x += w + r(0, 46) * u;
    }
    final hill = Path()..moveTo(0, gy);
    for (var x = 0.0; x <= W + 20; x += 20) {
      hill.lineTo(
        x,
        gy - (46 + sin(x * .006 + 1) * 24 + sin(x * .017) * 9) * u,
      );
    }
    hill
      ..lineTo(W + 20, gy)
      ..close();
    c.drawPath(hill, Paint()..color = k.hill);
    for (var x = 10.0; x < W; x += r(58, 108) * u) {
      final q = r(17, 30) * u;
      c.drawRect(
        Rect.fromLTWH(x - 3 * u, gy - 34 * u, 6 * u, 34 * u),
        Paint()..color = const Color(0xFF5B4330),
      );
      blob(k.tree, [
        (x, gy - 40 * u, q),
        (x - q * .7, gy - 30 * u, q * .75),
        (x + q * .7, gy - 30 * u, q * .75),
      ]);
    }
    c.drawRect(Rect.fromLTWH(0, gy, W, H - gy), Paint()..color = k.ground);
    c.drawRect(Rect.fromLTWH(0, gy, W, 5), Paint()..color = k.edge);
    c.drawOval(
      Rect.fromCenter(
        center: Offset(W / 2, gy + 90 * u),
        width: W * .84,
        height: 124 * u,
      ),
      _s(0x80FFFFFF, 3),
    );
    final pic = rec.endRecording();
    final img = pic.toImageSync((W * dpr).ceil(), (H * dpr).ceil());
    pic.dispose();
    return img;
  }
}
