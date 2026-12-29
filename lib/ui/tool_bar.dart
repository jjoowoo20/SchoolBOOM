import 'dart:math';

import 'package:flutter/material.dart';

import '../game/config.dart';
import '../game/engine.dart';
import 'theme.dart';

/// 분필 받침대 모양의 도구함.
class ToolShelf extends StatelessWidget {
  const ToolShelf({
    super.key,
    required this.engine,
    required this.frame,
    required this.selected,
    required this.onSelect,
  });
  final Engine engine;
  final Listenable frame;
  final Tool selected;
  final ValueChanged<Tool> onSelect;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    // 챌린지에서는 빌려준 도구만 보여준다
    final tools = engine.trial == null
        ? Tool.values
        : Tool.values.where(engine.unlocked).toList();
    final narrow = size.width < 620;
    final perRow = narrow ? 5 : max(8, tools.length);
    final height = size.height < 480
        ? 50.0
        : (!narrow ? 74.0 : (tools.length > 10 ? 52.0 : 60.0));
    Widget button(Tool t) => Expanded(
      child: _ToolButton(
        tool: t,
        height: height,
        engine: engine,
        frame: frame,
        selected: t == selected,
        onTap: () => onSelect(t),
      ),
    );
    return Container(
      decoration: const BoxDecoration(
        color: Palette.wood,
        border: Border(top: BorderSide(color: Palette.woodDark, width: 6)),
      ),
      padding: const EdgeInsets.all(7),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1260),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                for (var i = 0; i < tools.length; i += perRow)
                  Row(
                    spacing: 6,
                    children: [
                      for (var k = i; k < i + perRow; k++)
                        k < tools.length ? button(tools[k]) : const Spacer(),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.tool,
    required this.height,
    required this.engine,
    required this.frame,
    required this.selected,
    required this.onTap,
  });
  final Tool tool;
  final double height;
  final Engine engine;
  final Listenable frame;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: engine.unlocked(tool) ? tool.label : '${tool.label} (잠김)',
    excludeSemantics: true,
    onTap: onTap,
    child: GestureDetector(
      onTapDown: (_) => onTap(), // 급한 게임이라 누르는 순간 바꾼다
      child: Container(
        height: height,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: selected ? Palette.chalk : Palette.board,
          borderRadius: BorderRadius.circular(10),
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: selected ? Border.all(color: Palette.yellow, width: 3) : null,
        ),
        child: CustomPaint(
          painter: _AffinityPainter(affinity(engine.stage.build, tool)),
          foregroundPainter: _CooldownPainter(engine, tool, frame),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (engine.unlocked(tool))
                ToolIcon(tool, size: height * .48)
              else
                Stack(
                  alignment: Alignment.center,
                  children: [
                    Opacity(
                      opacity: .25,
                      child: ToolIcon(tool, size: height * .48),
                    ),
                    Icon(
                      Icons.lock_rounded,
                      size: height * .34,
                      color: Palette.chalk,
                    ),
                  ],
                ),
              const SizedBox(height: 2),
              FittedBox(
                child: Text(
                  tool.label,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                    color: selected ? Palette.ink : Palette.chalk,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// 버튼 모서리의 상성 표시. 초록 위 화살표는 약점, 빨간 아래 화살표는 저항.
class _AffinityPainter extends CustomPainter {
  _AffinityPainter(this.value);
  final int value;

  @override
  void paint(Canvas canvas, Size size) {
    if (value == 0) return;
    final x = size.width - 13,
        y = value > 0 ? 6.0 : 15.0,
        d = value > 0 ? 9 : -9;
    canvas.drawPath(
      Path()..addPolygon([
        Offset(x, y),
        Offset(x + 6.5, y + d),
        Offset(x - 6.5, y + d),
      ], true),
      Paint()
        ..color = value > 0 ? const Color(0xFF4CC96B) : const Color(0xFFF0583F),
    );
  }

  @override
  bool shouldRepaint(_AffinityPainter old) => old.value != value;
}

class _CooldownPainter extends CustomPainter {
  _CooldownPainter(this.engine, this.tool, Listenable frame)
    : super(repaint: frame);
  final Engine engine;
  final Tool tool;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height * engine.cooldownRatio(tool);
    if (h <= 0) return;
    canvas.drawRect(
      Rect.fromLTWH(0, size.height - h, size.width, h),
      Paint()
        ..color = engine.hazards.seized(tool)
            ? const Color(0xD9B3261A)
            : const Color(0xB3080E0C),
    );
  }

  @override
  bool shouldRepaint(_CooldownPainter old) => old.engine != engine;
}

class ToolIcon extends StatelessWidget {
  const ToolIcon(this.tool, {super.key, required this.size});
  final Tool tool;
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _IconPainter(tool));
}

/// 32x32 기준으로 그린 도구 그림.
class _IconPainter extends CustomPainter {
  _IconPainter(this.tool);
  final Tool tool;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 32);
    Paint f(int c) => Paint()..color = Color(c);
    Paint s(int c, double w) => f(c)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = w;
    void dot(double x, double y, double r, int c) =>
        canvas.drawCircle(Offset(x, y), r, f(c));
    void box(double x, double y, double w, double h, int c) => canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, w, h),
        const Radius.circular(2),
      ),
      f(c),
    );
    void poly(List<Offset> p, int c) =>
        canvas.drawPath(Path()..addPolygon(p, true), f(c));

    switch (tool) {
      case Tool.hammer:
        box(15, 12, 4, 18, 0xFFB9793F);
        box(6, 5, 22, 10, 0xFF8D99A3);
        box(6, 5, 6, 10, 0xFF5F6B75);
      case Tool.ball:
        canvas.drawLine(
          const Offset(22, 2),
          const Offset(16, 14),
          s(0xFFA9A08C, 2.5),
        );
        dot(14, 21, 9, 0xFF68727C);
        dot(11, 18, 2.6, 0xFFB4BEC7);
      case Tool.bomb:
        canvas.drawPath(
          Path()
            ..moveTo(20, 11)
            ..quadraticBezierTo(22, 5, 27, 6),
          s(0xFFB9793F, 2.5),
        );
        dot(15, 20, 10, 0xFF15181C);
        dot(12, 17, 2.4, 0xFF767D86);
        dot(28, 6, 3, 0xFFFF9D2E);
      case Tool.chalk:
        canvas.translate(16, 16);
        canvas.rotate(pi / 4);
        box(-10, -14, 6, 22, 0xFFFFD84D);
        box(-3, -10, 6, 22, 0xFFDDE6EA);
        box(4, -6, 6, 22, 0xFFFF8FA3);
      case Tool.laser:
        poly(const [Offset(16, 14), Offset(8, 31), Offset(24, 31)], 0xCC4FD9AB);
        dot(16, 9, 6.5, 0xFF7FD4FF);
        canvas.drawOval(
          Rect.fromCenter(center: const Offset(16, 12), width: 28, height: 9),
          f(0xFF8D99A3),
        );
      case Tool.paw:
        canvas.drawOval(
          Rect.fromCenter(center: const Offset(16, 21), width: 16, height: 14),
          f(0xFFFF8FA3),
        );
        dot(6, 14, 3.6, 0xFFFF8FA3);
        dot(12.5, 8, 3.8, 0xFFFF8FA3);
        dot(20, 8, 3.8, 0xFFFF8FA3);
        dot(26, 14, 3.6, 0xFFFF8FA3);
      case Tool.tornado:
        const lines = [(4, 28, 6), (7, 26, 12), (11, 23, 18), (13, 20, 24)];
        for (final (a, b, y) in lines) {
          canvas.drawLine(
            Offset(a.toDouble(), y.toDouble()),
            Offset(b.toDouble(), y.toDouble()),
            s(0xFF8FB4C4, 3.4),
          );
        }
        dot(17, 29.5, 1.8, 0xFF8FB4C4);
      case Tool.quake:
        canvas.drawPath(
          Path()..addPolygon(const [
            Offset(2, 20),
            Offset(10, 20),
            Offset(13, 10),
            Offset(18, 28),
            Offset(22, 15),
            Offset(24, 20),
            Offset(30, 20),
          ], false),
          s(0xFFF0583F, 3.2),
        );
      case Tool.fist:
        box(1, 11, 9, 11, 0xFF6F8291);
        box(9, 8, 4, 17, 0xFFE0402B);
        box(12, 6, 12, 21, 0xFFB9C6CF);
        for (var i = 0; i < 4; i++) {
          box(21, 6 + i * 5.3, 9, 4.6, 0xFFDDE6EB);
        }
        dot(17, 13, 2.6, 0xFFFFD84D);
      case Tool.dino:
        poly(const [Offset(1, 20), Offset(12, 13), Offset(12, 22)], 0xFF6DB85F);
        canvas.drawOval(const Rect.fromLTWH(7, 12, 15, 12), f(0xFF6DB85F));
        poly(const [
          Offset(15, 14),
          Offset(18, 5),
          Offset(23, 7),
          Offset(21, 18),
        ], 0xFF6DB85F);
        box(16, 3, 14, 7, 0xFF6DB85F);
        box(18, 10.5, 10, 2.5, 0xFF47833E);
        box(9, 22, 4, 8, 0xFF47833E);
        box(16, 22, 4, 8, 0xFF6DB85F);
        dot(21, 6, 1.6, 0xFFFFFDF4);
      case Tool.bowling:
        dot(16, 17, 13, 0xFF3F5FC0);
        dot(12, 12, 5, 0xFF6F8CE0);
        dot(18, 11, 1.9, 0xFF0A1230);
        dot(23, 14, 1.9, 0xFF0A1230);
        dot(18.5, 17, 2, 0xFF0A1230);
      case Tool.acid:
        dot(9, 12, 6, 0xFF86A84C);
        dot(16, 9, 7.5, 0xFF9CC25C);
        dot(23, 12, 6, 0xFF86A84C);
        box(7, 12, 18, 6, 0xFF86A84C);
        for (final (x, y) in const [(9.0, 21.0), (16.0, 23.0), (23.0, 21.0)]) {
          canvas.drawLine(
            Offset(x, y),
            Offset(x - 1.5, y + 7),
            s(0xFF9BE34A, 2.6),
          );
        }
      case Tool.lunch:
        box(2, 13, 28, 15, 0xFFB9C6CF);
        dot(9, 18, 4.2, 0xFFFFFDF4);
        dot(19, 17.5, 3.4, 0xFFFFB52E);
        box(15, 22, 11, 4, 0xFFE0402B);
        dot(9, 24.5, 2.4, 0xFF9BC45A);
        canvas.drawLine(
          const Offset(10, 9),
          const Offset(10, 4),
          s(0xFFFF9D2E, 2.4),
        );
        canvas.drawLine(
          const Offset(17, 9),
          const Offset(18, 3),
          s(0xFFFF9D2E, 2.4),
        );
        canvas.drawLine(
          const Offset(24, 9),
          const Offset(27, 5),
          s(0xFFFF9D2E, 2.4),
        );
      case Tool.hole:
        dot(16, 16, 14, 0xFF703BC0);
        canvas.drawArc(
          const Rect.fromLTWH(5, 5, 22, 22),
          0,
          2.4,
          false,
          s(0xFFE3C2FF, 2.4),
        );
        canvas.drawArc(
          const Rect.fromLTWH(5, 5, 22, 22),
          pi,
          2.4,
          false,
          s(0xFFE3C2FF, 2.4),
        );
        dot(16, 16, 7, 0xFF0B0516);
      case Tool.meteor:
        poly(const [Offset(30, 2), Offset(12, 12), Offset(20, 20)], 0xFFFF9D2E);
        poly(const [Offset(26, 2), Offset(9, 14), Offset(15, 19)], 0xFFFFD84D);
        dot(12, 20, 9, 0xFF8E6450);
        dot(9, 18, 2.4, 0xFF523527);
        dot(14, 23, 2, 0xFF523527);
    }
  }

  @override
  bool shouldRepaint(_IconPainter old) => old.tool != tool;
}
