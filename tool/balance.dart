// 스토리 난이도를 재는 자동 플레이.
// dart run tool/balance.dart
// 1챕터부터 코인을 벌고 도구를 사면서 끝까지 가본다.
// ignore_for_file: avoid_print
import 'dart:math';

import 'package:schoolboom/game/config.dart';
import 'package:schoolboom/game/engine.dart';
import 'package:schoolboom/game/story.dart';

/// 큰 도구를 2.5초마다 쓰고 사이사이 망치질하는, 아주 잘하지는 않는 플레이어.
Engine play(Stage s, int? goal, Map<Tool, int> levels, int seed) {
  final rng = Random(seed);
  final g = Engine(s, seed: seed, levels: levels, goal: goal)..detail = .25;
  final order = [
    Tool.hole,
    Tool.dino,
    Tool.meteor,
    Tool.acid,
    Tool.quake,
    Tool.fist,
    Tool.tornado,
    Tool.laser,
    Tool.paw,
    Tool.bowling,
    Tool.lunch,
    Tool.chalk,
    Tool.bomb,
    Tool.ball,
  ].where(g.unlocked).toList();
  // 약점인 도구를 먼저 쓴다
  int rank(Tool t) => -affinity(s.build, t);
  final sorted = [
    for (final r in [-1, 0, 1]) ...order.where((t) => rank(t) == r),
  ];
  order
    ..clear()
    ..addAll(sorted);
  var sweep = 0;
  for (var t = 0; g.phase == Phase.play; t++) {
    if (sweep > 0) {
      // 레이저는 누른 채로 옆으로 긋는다
      sweep--;
      g.pointerMove(g.px + 4, g.py);
    } else if (t % 10 == 0) {
      g.pointerUp();
      final cells = [
        for (var i = 0; i < g.grid.length; i++)
          if (g.grid[i] != null) i,
      ];
      final ready = order
          .where((k) => g.cooldowns[k.index] <= 0 && !g.hazards.seized(k))
          .toList();
      if (cells.isNotEmpty) {
        final i = cells[rng.nextInt(cells.length)];
        final big = t % 150 == 0 && ready.isNotEmpty;
        // 망치질의 절반쯤은 수리 로봇을 노린다
        final bots = g.hazards.bots;
        if (!big && bots.isNotEmpty && rng.nextBool()) {
          g
            ..select(Tool.hammer)
            ..pointerDown(bots.first.x, bots.first.y);
          g.step(1 / 60);
          continue;
        }
        if (big || t % 150 > 50) {
          g
            ..select(big ? ready.first : Tool.hammer)
            ..pointerDown(i % cols * cell, i ~/ cols * cell);
          if (big && ready.first == Tool.laser) {
            g.pointerMove(s.left * cell + rng.nextInt(200), g.py);
            sweep = 140;
          }
        }
      }
    }
    g.step(1 / 60);
  }
  return g;
}

/// 새 도구를 먼저 사고, 살 도구가 남았으면 강화에는 조금만 쓴다.
int shop(Map<Tool, int> lv, int coins) {
  while (true) {
    int cost(Tool t) => t.costFrom(lv[t]!) ?? 1 << 30;
    final locked = Tool.values.where((t) => lv[t] == 0).toList()
      ..sort((a, b) => cost(a).compareTo(cost(b)));
    if (locked.isNotEmpty && cost(locked.first) <= coins) {
      coins -= cost(locked.first);
      lv[locked.first] = 1;
      continue;
    }
    final up = Tool.values.where((t) => lv[t]! > 0).toList()
      ..sort((a, b) => cost(a).compareTo(cost(b)));
    final limit = locked.isEmpty ? coins : coins * .35;
    if (cost(up.first) > limit) return coins;
    coins -= cost(up.first);
    lv[up.first] = lv[up.first]! + 1;
  }
}

Stage withTime(Stage s, double time) => Stage(
  name: s.name,
  desc: s.desc,
  time: time,
  tough: s.tough,
  theme: s.theme,
  blocks: s.blocks,
  rooms: s.rooms,
  build: s.build,
  bots: s.bots,
  boss: s.boss,
);

void main() {
  final lv = {for (final t in Tool.values) t: t.unlockCost == 0 ? 1 : 0};
  String levels() => lv.values.join();
  var coins = 0, earned = 0, seed = 0;
  for (final c in chapters) {
    final before = levels();
    // 시간이 넉넉하면 얼마나 걸리는지
    final need = [
      for (var k = 0; k < 5; k++)
        (() {
          final g = play(withTime(c.stage, 150), c.goal, lv, 900 + k);
          return g.passed ? 150 - g.time : 999.0;
        })(),
    ]..sort();
    var tries = 0;
    Engine g;
    do {
      tries++;
      g = play(c.stage, c.goal, lv, seed++);
      final got =
          coinsFor(g.finalScore) + (g.passed ? chapterBonus(c.number) : 0);
      coins = shop(lv, coins + got);
      earned += got;
    } while (!g.passed && tries < 12);
    print(
      '${c.number}\t${c.stage.build.label}\t단단함 ${c.stage.tough}\t'
      '걸리는 시간 ${need[2].toStringAsFixed(0)} / ${c.stage.time.round()}\t'
      '시도 $tries\t별 ${g.stars}\t도구 $before\t누적 코인 $earned',
    );
  }
  for (final s in stages) {
    for (final l in [1, 3, 5]) {
      final g = play(s, null, {for (final t in Tool.values) t: l}, 1);
      print('${s.name}\t전부 $l레벨\t${g.percent}%\t남은 시간 ${g.time.round()}');
    }
    final start = {for (final t in Tool.values) t: t.unlockCost == 0 ? 1 : 0};
    final g = play(s, null, start, 1);
    print('${s.name}\t처음 도구\t${g.percent}%\t코인 ${coinsFor(g.finalScore)}');
  }
}
