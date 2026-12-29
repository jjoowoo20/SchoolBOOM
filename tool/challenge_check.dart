// 챌린지가 깰 수 있는지, 너무 쉽지는 않은지 자동 플레이로 확인한다.
// dart run tool/challenge_check.dart
// ignore_for_file: avoid_print
import 'dart:math';

import 'package:schoolboom/game/challenge.dart';
import 'package:schoolboom/game/config.dart';
import 'package:schoolboom/game/engine.dart';

Engine attempt(Challenge c, int seed) {
  final rng = Random(seed);
  final g = Engine(
    c.stage,
    seed: seed,
    goal: c.goal,
    trial: c.trial,
    levels: c.levels,
  )..detail = .25;
  final tools = c.trial.tools.toList();
  // 판마다 노리는 높이와 서두르는 정도를 다르게 해본다
  final low = rng.nextDouble(), every = c.trial.uses == null ? 20 : 70;
  var hold = 0;
  double sweep = 0;
  for (var t = 0; g.phase == Phase.play; t++) {
    if (hold > 0) {
      hold--;
      if (g.tool == Tool.laser || g.tool == Tool.ball) {
        g.pointerMove(g.px + sweep, g.py);
        // 지켜야 하는 건물에 닿기 전에 멈춘다
        if (g.trial?.guard != null && _nearGuard(g, g.px, g.py, 40)) hold = 0;
      }
      if (hold == 0) g.pointerUp();
    } else if (t % every == 0) {
      final cells = [
        for (var i = 0; i < g.grid.length; i++)
          if (g.grid[i] case final e? when !g.guarded(e)) i,
      ];
      final ready = tools
          .where((k) => g.cooldowns[k.index] <= 0 && !g.hazards.seized(k))
          .toList();
      if (cells.isNotEmpty && ready.isNotEmpty) {
        final k = ready[rng.nextInt(ready.length)];
        var i = cells[rng.nextInt(cells.length)];
        if (rng.nextDouble() < low) {
          i =
              cells[(cells.length * (.75 + rng.nextDouble() * .25))
                  .floor()
                  .clamp(0, cells.length - 1)];
        }
        var x = i % cols * cell, y = i ~/ cols * cell;
        final bots = g.hazards.bots;
        if (c.trial.kills != null && bots.isNotEmpty && rng.nextInt(3) > 0) {
          x = bots.first.x;
          y = bots.first.y;
        }
        final r = (k.aimRadius == 0 ? 40.0 : k.aimRadius * 1.3) + 10;
        if (g.trial?.guard == null || !_nearGuard(g, x, y, r)) {
          g
            ..select(k)
            ..pointerDown(x, y);
          hold = k == Tool.laser
              ? 130
              : (k == Tool.ball ? 90 : (k == Tool.hammer ? 18 : 1));
          sweep = k == Tool.laser
              ? (rng.nextBool() ? 4 : -4)
              : (rng.nextBool() ? 14 : -14);
        }
      }
    }
    g.step(1 / 60);
  }
  return g;
}

bool _nearGuard(Engine g, double x, double y, double r) {
  for (var i = 0; i < g.grid.length; i++) {
    final e = g.grid[i];
    if (e == null || !g.guarded(e)) continue;
    final dx = (i % cols + .5) * cell - x, dy = (i ~/ cols + .5) * cell - y;
    if (dx * dx + dy * dy < r * r) return true;
  }
  return false;
}

void main() {
  for (final c in challenges) {
    final runs = [for (var s = 0; s < 24; s++) attempt(c, s)];
    final won = runs.where((g) => g.passed).toList();
    final pct = [for (final g in runs) g.percent]..sort();
    final streak = [for (final g in runs) g.bestStreak]..sort();
    final left = [for (final g in won) g.time.round()]..sort();
    print(
      '${c.number} ${c.title}: 성공 ${won.length}/24, 파괴율 ${pct[12]}~${pct.last}% '
      '(목표 ${c.goal}), 연쇄 ${streak[12]}~${streak.last}, '
      '격추 ${runs.map((g) => g.hazards.kills).reduce(max)}, '
      '지킴 실패 ${runs.where((g) => g.failReason.contains('부서')).length}, '
      '남은 시간 ${left.isEmpty ? '-' : left[left.length ~/ 2]}/${c.stage.time.round()}',
    );
  }
}
