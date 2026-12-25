import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:schoolboom/data/records.dart';
import 'package:schoolboom/game/config.dart';
import 'package:schoolboom/game/engine.dart';
import 'package:schoolboom/game/story.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('처음에는 망치, 철거공, 폭탄만 쓸 수 있다', () {
    final r = Records(null);
    expect(Tool.values.where((t) => r.level(t) > 0), [
      Tool.hammer,
      Tool.ball,
      Tool.bomb,
    ]);
  });

  test('코인이 모자라면 못 사고, 사면 값만큼 줄어든다', () {
    final r = Records(null)..addCoins(Tool.chalk.unlockCost - 1);
    expect(r.buy(Tool.chalk), isFalse);
    expect(r.level(Tool.chalk), 0);
    r.addCoins(1);
    expect(r.buy(Tool.chalk), isTrue);
    expect(r.level(Tool.chalk), 1);
    expect(r.coins, 0);
  });

  test('최고 레벨에서 멈추고 코인이 더 빠지지 않는다', () {
    final r = Records(null)..addCoins(1000000);
    while (r.buy(Tool.hammer)) {}
    expect(r.level(Tool.hammer), maxToolLevel);
    final left = r.coins;
    expect(r.buy(Tool.hammer), isFalse);
    expect(r.coins, left);
  });

  test('앱을 다시 켜도 코인과 레벨이 남아 있다', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    (await Records.load())
      ..addCoins(1000)
      ..buy(Tool.chalk);
    final again = await Records.load();
    expect(again.level(Tool.chalk), 1);
    expect(again.coins, 1000 - Tool.chalk.unlockCost);
  });

  test('잠긴 도구는 고를 수 없다', () {
    final g = Engine(stages.first, levels: const {Tool.meteor: 0});
    g.select(Tool.meteor);
    expect(g.tool, Tool.hammer);
  });

  test('강화하면 더 많이 부수고 대기시간이 짧아진다', () {
    for (final t in Tool.values.where((t) => t.cooldown > 0)) {
      int destroyed(int level) {
        var sum = 0;
        for (var seed = 0; seed < 4; seed++) {
          final g = Engine(stages.last, levels: {t: level}, seed: seed)
            ..select(t)
            ..pointerDown(t == Tool.tornado ? 300 : 500, 440);
          for (var i = 0; i < 420; i++) {
            if (t == Tool.laser && i < 300) g.pointerMove(300 + i * 2, 440);
            g.step(1 / 60);
          }
          sum += g.dead;
        }
        return sum;
      }

      expect(destroyed(5), greaterThan(destroyed(1)), reason: t.label);
      final strong = Engine(stages.first, levels: {t: 5});
      expect(strong.maxCooldown(t), lessThan(t.cooldown));
    }
  });

  test('초반에는 코인을 조금씩만 준다', () {
    // 1챕터를 통과해도 바로 새 도구를 살 수는 없다
    final cheapest = Tool.values
        .map((t) => t.unlockCost)
        .where((c) => c > 0)
        .reduce(min);
    expect(coinsFor(30000) + chapterBonus(1), lessThan(cheapest));
    expect(chapterBonus(50), greaterThan(chapterBonus(1) * 10));
  });
}
