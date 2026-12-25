import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:schoolboom/game/config.dart';
import 'package:schoolboom/game/engine.dart';

const dt = 1 / 60;

int alive(Engine g) =>
    g.grid.where((c) => c != null).length +
    g.chunks.fold(0, (n, c) => n + c.cells.length);

void run(Engine g, double seconds) {
  for (var i = 0; i < seconds * 60; i++) {
    g.step(dt);
  }
}

void main() {
  for (final stage in stages) {
    group(stage.name, () {
      test('가만히 두면 무너지지 않는다', () {
        final g = Engine(stage, seed: 1)
          ..select(Tool.hammer)
          ..blast(-500, -500, 1, 1);
        run(g, 3);
        expect(g.dead, 0);
        expect(g.chunks, isEmpty);
      });

      test('모든 도구가 학교를 부수고, 칸 수가 새지 않는다', () {
        for (final tool in Tool.values) {
          final g = Engine(stage, seed: 2)..select(tool);
          final x0 = tool == Tool.tornado ? 300.0 : 600.0;
          g.pointerDown(x0, 440);
          for (var i = 0; i < 180; i++) {
            if (tool == Tool.ball) {
              g.pointerMove(600 + sin(i / 14) * 330, 400);
            } else if (tool == Tool.laser) {
              g.pointerMove(300 + i * 3, 480);
            }
            g.step(dt);
          }
          g.pointerUp();
          run(g, 4);
          expect(g.dead, greaterThan(0), reason: tool.label);
          expect(alive(g) + g.dead, g.total, reason: tool.label);
        }
      });

      test('밑동을 자르면 내려앉고 결국 멈춘다', () {
        final g = Engine(stage, seed: 3);
        for (var x = 0.0; x < worldW; x += 8) {
          g.blast(x, 500, 14, 999);
        }
        g.step(dt);
        expect(g.chunks, isNotEmpty);
        run(g, 6);
        expect(g.chunks, isEmpty, reason: '덩어리가 끝없이 떨어지면 안 된다');
        expect(alive(g) + g.dead, g.total);
      });

      test('도구를 4레벨로 키우면 제한 시간 안에 다 부술 수 있다', () {
        final rng = Random(4);
        final levels = {for (final t in Tool.values) t: 4};
        final g = Engine(stage, levels: levels, seed: 4);
        const order = [
          Tool.meteor,
          Tool.quake,
          Tool.tornado,
          Tool.laser,
          Tool.paw,
          Tool.chalk,
          Tool.bomb,
        ];
        for (var t = 0; g.phase == Phase.play && t < 6000; t++) {
          if (t % 10 == 0) {
            g.pointerUp();
            final cells = [
              for (var i = 0; i < g.grid.length; i++)
                if (g.grid[i] != null) i,
            ];
            final ready = order.where((k) => g.cooldowns[k.index] <= 0);
            if (cells.isNotEmpty) {
              final i = cells[rng.nextInt(cells.length)];
              final big = t % 240 == 0 && ready.isNotEmpty;
              if (big || t % 240 > 50) {
                g
                  ..select(big ? ready.first : Tool.hammer)
                  ..pointerDown(i % cols * cell, i ~/ cols * cell);
              }
            }
          }
          g.step(dt);
        }
        expect(g.percent, 100);
        expect(g.time, greaterThan(1));
        run(g, 3);
        expect(g.phase, Phase.result);
        expect(g.bonus, greaterThan(0));
        final fixed = g.score;
        g.explode(600, 500, 200, 99);
        run(g, 1);
        expect(g.score, fixed, reason: '성적표가 나온 뒤에는 점수가 그대로여야 한다');
      });
    });
  }

  test('시간이 끝나면 성적표로 넘어간다', () {
    final g = Engine(stages.first, seed: 5)..time = .1;
    run(g, 3);
    expect(g.phase, Phase.result);
    expect(gradeFor(g.percent).grade, '가');
  });

  test('자유 모드는 시간이 줄지 않는다', () {
    final g = Engine(stages.first, free: true, seed: 6);
    run(g, 2);
    expect(g.time, stages.first.time);
    expect(g.phase, Phase.play);
  });
}
