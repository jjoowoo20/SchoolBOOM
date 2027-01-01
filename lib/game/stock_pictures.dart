import 'dart:math';

import 'package:flutter/material.dart';

import '../ui/theme.dart';

/// 워크샵에 들어 있는 기본 그림. 600 x 600 크기로 그린다.
enum StockPicture {
  exam('0점 시험지'),
  clock('알람시계'),
  monday('월요일 달력'),
  homework('숙제 더미'),
  melon('수박'),
  robot('로봇');

  const StockPicture(this.label);
  final String label;
  static const double size = 600;

  void paint(Canvas c) => switch (this) {
    exam => _exam(c),
    clock => _clock(c),
    monday => _monday(c),
    homework => _homework(c),
    melon => _melon(c),
    robot => _robot(c),
  };
}

Paint _f(int c) => Paint()..color = Color(c);
Paint _s(int c, double w) => _f(c)
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

void _box(
  Canvas c,
  double x,
  double y,
  double w,
  double h,
  int color, [
  double r = 0,
]) => c.drawRRect(
  RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
  _f(color),
);

void _text(Canvas c, String s, double x, double y, double size, int color) {
  final tp = TextPainter(
    text: TextSpan(text: s, style: display(size, Color(color))),
    textDirection: TextDirection.ltr,
  )..layout();
  tp.paint(c, Offset(x - tp.width / 2, y - tp.height / 2));
  tp.dispose();
}

void _exam(Canvas c) {
  _box(c, 70, 0, 460, 600, 0xFFFFFDF4);
  c.drawRect(const Rect.fromLTWH(74, 4, 452, 592), _s(0xFF8A8F98, 8));
  _text(c, '수학 시험', 230, 70, 56, 0xFF2B2A28);
  _box(c, 110, 115, 380, 6, 0xFF2B2A28);
  for (var i = 0; i < 4; i++) {
    final y = 175.0 + i * 105;
    _text(c, '${i + 1}.', 130, y, 40, 0xFF2B2A28);
    _box(c, 165, y - 16, 230, 12, 0xFFB9BEC6, 6);
    _box(c, 165, y + 10, 160.0 + i * 15, 12, 0xFFB9BEC6, 6);
    // 틀렸다는 빗금
    c.drawLine(Offset(108, y + 38), Offset(178, y - 42), _s(0xFFE0402B, 11));
  }
  c.drawOval(const Rect.fromLTWH(375, 22, 84, 120), _s(0xFFE0402B, 18));
  c.drawLine(
    const Offset(345, 162),
    const Offset(500, 152),
    _s(0xFFE0402B, 10),
  );
  c.drawLine(
    const Offset(350, 180),
    const Offset(495, 171),
    _s(0xFFE0402B, 10),
  );
}

void _clock(Canvas c) {
  for (final side in [-1, 1]) {
    c.drawLine(
      Offset(300 + side * 130, 500),
      Offset(300 + side * 185, 590),
      _s(0xFF4A4A55, 34),
    );
    c.drawCircle(Offset(300 + side * 150, 105), 88, _f(0xFFFFB52E));
    c.drawCircle(Offset(300 + side * 150, 105), 14, _f(0xFF8A5427));
  }
  _box(c, 286, 30, 28, 90, 0xFF4A4A55, 8);
  _box(c, 250, 8, 100, 34, 0xFF4A4A55, 14);
  c.drawCircle(const Offset(300, 335), 235, _f(0xFFE0402B));
  c.drawCircle(const Offset(300, 335), 190, _f(0xFFFFFDF4));
  for (var i = 0; i < 12; i++) {
    final d = Offset.fromDirection(i * pi / 6);
    c.drawLine(
      const Offset(300, 335) + d * 172,
      const Offset(300, 335) + d * (i % 3 == 0 ? 138 : 155),
      _s(0xFF2B2A28, i % 3 == 0 ? 14 : 8),
    );
  }
  c.drawLine(
    const Offset(300, 335),
    const Offset(225, 260),
    _s(0xFF2B2A28, 20),
  );
  c.drawLine(
    const Offset(300, 335),
    const Offset(300, 205),
    _s(0xFF2B2A28, 13),
  );
  c.drawCircle(const Offset(300, 335), 18, _f(0xFFE0402B));
}

void _monday(Canvas c) {
  _box(c, 40, 50, 520, 550, 0xFFFFFDF4, 26);
  _box(c, 40, 50, 520, 160, 0xFFE0402B, 26);
  _box(c, 40, 150, 520, 60, 0xFFE0402B);
  for (final x in [150.0, 300.0, 450.0]) {
    _box(c, x - 14, 0, 28, 105, 0xFF4A4A55, 14);
  }
  _text(c, '월요일', 300, 155, 74, 0xFFFFFFFF);
  _text(c, '1', 200, 370, 250, 0xFF2B2A28);
  // 우는 얼굴
  c.drawCircle(const Offset(405, 385), 92, _f(0xFFFFD84D));
  c.drawCircle(const Offset(373, 365), 13, _f(0xFF2B2A28));
  c.drawCircle(const Offset(437, 365), 13, _f(0xFF2B2A28));
  c.drawArc(
    const Rect.fromLTWH(365, 410, 80, 60),
    pi,
    pi,
    false,
    _s(0xFF2B2A28, 11),
  );
  _box(c, 364, 384, 18, 58, 0xFF4DA3E0, 9);
  _box(c, 428, 384, 18, 58, 0xFF4DA3E0, 9);
  for (var i = 0; i < 5; i++) {
    _box(c, 90.0 + i * 88, 525, 60, 34, 0xFFC9CED4, 6);
  }
}

void _homework(Canvas c) {
  const books = [
    (70.0, 500.0, 460.0, 0xFF2F7D3B, '국어'),
    (100.0, 405.0, 420.0, 0xFFE0402B, '수학'),
    (60.0, 310.0, 440.0, 0xFF1F4FA3, '영어'),
    (115.0, 215.0, 410.0, 0xFFFF9D2E, '과학'),
    (80.0, 120.0, 430.0, 0xFF5B2F8A, '사회'),
  ];
  for (final (x, y, w, color, name) in books) {
    _box(c, x, y, w, 95, color, 10);
    _box(c, x + w - 74, y + 13, 74, 69, 0xFFFFFDF4);
    for (var i = 1; i < 4; i++) {
      _box(c, x + w - 74, y + 13 + i * 17, 74, 3, 0xFFC9CED4);
    }
    _text(c, name, x + 130, y + 47, 50, 0xFFFFFFFF);
  }
  c.save();
  c.translate(290, 70);
  c.rotate(-.07);
  _box(c, -130, -52, 260, 104, 0xFFFFD84D, 8);
  _text(c, '내일까지!', 0, 0, 52, 0xFFE0402B);
  c.restore();
}

void _melon(Canvas c) {
  void slice(double r, int color) => c.drawArc(
    Rect.fromCircle(center: const Offset(300, 120), radius: r),
    0,
    pi,
    true,
    _f(color),
  );
  slice(298, 0xFF2F7D3B);
  slice(262, 0xFFB5E08A);
  slice(240, 0xFFE0402B);
  for (final (x, y) in const [
    (160.0, 175.0),
    (255.0, 165.0),
    (345.0, 165.0),
    (440.0, 175.0),
    (210.0, 245.0),
    (300.0, 250.0),
    (390.0, 245.0),
    (260.0, 318.0),
    (340.0, 318.0),
  ]) {
    c.drawOval(
      Rect.fromCenter(center: Offset(x, y), width: 22, height: 34),
      _f(0xFF1B1420),
    );
  }
}

void _robot(Canvas c) {
  _box(c, 288, 20, 24, 90, 0xFF4A4A55);
  c.drawCircle(const Offset(300, 28), 28, _f(0xFFE0402B));
  _box(c, 110, 100, 380, 250, 0xFF4DA3E0, 34);
  _box(c, 76, 180, 40, 90, 0xFF1F4FA3, 12);
  _box(c, 484, 180, 40, 90, 0xFF1F4FA3, 12);
  for (final x in [210.0, 390.0]) {
    c.drawCircle(Offset(x, 200), 52, _f(0xFFFFFFFF));
    c.drawCircle(Offset(x + 8, 206), 24, _f(0xFF1B1420));
  }
  _box(c, 190, 282, 220, 40, 0xFF1B1420, 10);
  for (var i = 0; i < 5; i++) {
    _box(c, 200.0 + i * 42, 288, 30, 28, 0xFFFFFFFF, 4);
  }
  _box(c, 160, 365, 280, 190, 0xFFC9CED4, 20);
  _box(c, 200, 400, 200, 80, 0xFF4A4A55, 10);
  c.drawCircle(const Offset(240, 440), 20, _f(0xFFE0402B));
  c.drawCircle(const Offset(300, 440), 20, _f(0xFFFFD84D));
  c.drawCircle(const Offset(360, 440), 20, _f(0xFF6DB85F));
  _box(c, 70, 370, 72, 150, 0xFF4DA3E0, 28);
  _box(c, 458, 370, 72, 150, 0xFF4DA3E0, 28);
  _box(c, 180, 550, 90, 50, 0xFF1F4FA3, 8);
  _box(c, 330, 550, 90, 50, 0xFF1F4FA3, 8);
}
