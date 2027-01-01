import 'package:flutter_test/flutter_test.dart';
import 'package:schoolboom/game/config.dart';
import 'package:schoolboom/game/engine.dart';

void run(Engine g, double seconds) {
  for (var i = 0; i < seconds * 60; i++) {
    g.step(1 / 60);
  }
}

void main() {
  test('철거공은 누른 곳을 한 번만 친다', () {
    final g = Engine(stages.first, seed: 1)..select(Tool.ball);
    g.pointerDown(600, ground - 200);
    run(g, .1);
    expect(g.dead, 0, reason: '날아오는 중에는 아직 부서지지 않는다');
    run(g, .4);
    expect(g.dead, greaterThan(15));
    expect(g.solidAt(600, ground - 200), isFalse);
    // 누르고 있어도 다시 치지 않는다
    run(g, 3);
    final once = g.dead;
    run(g, 2);
    expect(g.dead, once);
  });

  test('대기시간이 지나면 다시 칠 수 있다', () {
    final g = Engine(stages.first, seed: 1)..select(Tool.ball);
    void tap() => g
      ..pointerDown(450, ground - 250)
      ..pointerUp();
    tap();
    run(g, .2);
    tap();
    expect(g.entities.whereType<Wrecker>().length, 1);
    run(g, 1);
    tap();
    expect(g.entities.whereType<Wrecker>().length, 1);
    expect(g.cooldowns[Tool.ball.index], greaterThan(.9));
  });
}
