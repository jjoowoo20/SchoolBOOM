import 'package:flutter_test/flutter_test.dart';
import 'package:schoolboom/game/config.dart';
import 'package:schoolboom/game/engine.dart';
import 'package:schoolboom/game/story.dart';

Stage withHazards({int bots = 0, Boss? boss}) => Stage(
  name: '시험용',
  desc: '',
  time: 60,
  tough: 2,
  theme: SkyTheme.day,
  blocks: stages.first.blocks,
  rooms: const [],
  bots: bots,
  boss: boss,
);

void run(Engine g, double seconds) {
  for (var i = 0; i < seconds * 60; i++) {
    g.step(1 / 60);
  }
}

int alive(Engine g) =>
    g.grid.where((c) => c != null).length +
    g.chunks.fold(0, (n, c) => n + c.cells.length);

void main() {
  test('수리 로봇이 부서진 곳을 고치고, 고친 칸으로는 점수를 못 번다', () {
    final g = Engine(withHazards(bots: 1), seed: 1);
    g.blast(600, ground - 60, 60, 999);
    run(g, 3);
    final broken = g.dead;
    expect(broken, greaterThan(20));
    run(g, 14);
    expect(g.dead, lessThan(broken - 5));
    expect(alive(g) + g.dead, g.total);

    final score = g.score;
    final fixed = [
      for (var i = 0; i < g.grid.length; i++)
        if (g.grid[i]?.repaired ?? false) i,
    ];
    expect(fixed, isNotEmpty);
    g.hazards.bots.clear();
    for (final i in fixed) {
      g.blast((i % cols + .5) * cell, (i ~/ cols + .5) * cell, 1, 999);
    }
    // 바로 옆 칸이 조금 부서질 수는 있어도 고친 칸의 점수는 없다
    expect(g.score - score, lessThan(fixed.length * 10));
  });

  test('수리 로봇은 때리면 떨어지고 나중에 다시 온다', () {
    final g = Engine(withHazards(bots: 1), seed: 2);
    run(g, 5);
    final b = g.hazards.bots.single;
    g.blast(b.x, b.y, 20, 999);
    expect(g.hazards.bots, isEmpty);
    run(g, Hazards.respawn + 1);
    expect(g.hazards.bots.length, 1);
  });

  test('방어막은 깨질 때까지 피해를 막고, 나중에 다시 켜진다', () {
    final g = Engine(withHazards(boss: const Boss(shield: true)), seed: 3);
    g.blast(600, ground - 100, 40, 5);
    expect(g.dead, 0);
    expect(g.hazards.shieldUp, isTrue);
    g.blast(600, ground - 100, 60, 999);
    expect(g.hazards.shieldUp, isFalse);
    expect(g.dead, 0, reason: '방어막을 깬 공격은 방어막까지만');
    g.blast(600, ground - 100, 60, 999);
    expect(g.dead, greaterThan(0));
    run(g, Hazards.shieldDown + .5);
    expect(g.hazards.shieldUp, isTrue);
  });

  test('압수된 도구는 못 쓰지만 다른 도구는 쓸 수 있고, 곧 돌려받는다', () {
    final g = Engine(withHazards(boss: const Boss(seize: true)), seed: 4);
    while (!g.hazards.seized(Tool.hammer)) {
      g.step(1 / 60);
    }
    g.pointerDown(600, ground - 100);
    run(g, .5);
    expect(g.dead, 0);
    g
      ..pointerUp()
      ..select(Tool.bomb)
      ..pointerDown(600, ground - 100)
      ..pointerUp();
    run(g, 2);
    expect(g.dead, greaterThan(0));
    run(g, Hazards.seizeTime);
    expect(g.hazards.seized(Tool.hammer), isFalse);
  });

  test('보스는 다섯 챕터마다 나온다', () {
    for (final c in chapters) {
      expect(c.stage.boss != null, c.number % 5 == 0, reason: '${c.number}');
    }
  });
}
