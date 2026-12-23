import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:schoolboom/data/records.dart';
import 'package:schoolboom/game/config.dart';
import 'package:schoolboom/game/custom_school.dart';
import 'package:schoolboom/game/engine.dart';
import 'package:schoolboom/game/school.dart';
import 'package:shared_preferences/shared_preferences.dart';

const smallest = CustomSchool(
  id: 1,
  leftRooms: 0,
  rightRooms: 0,
  centerFloors: CustomSchool.minCenterFloors,
);
const biggest = CustomSchool(
  id: 2,
  leftFloors: CustomSchool.maxWingFloors,
  leftRooms: CustomSchool.maxWingRooms,
  centerFloors: CustomSchool.maxCenterFloors,
  rightFloors: CustomSchool.maxWingFloors,
  rightRooms: CustomSchool.maxWingRooms,
  gym: true,
  science: 3,
  staff: 3,
);

void main() {
  test('가장 작은 학교와 큰 학교 모두 화면 안에 들어가고 무너지지 않는다', () {
    for (final c in [smallest, const CustomSchool(id: 3), biggest]) {
      final stage = c.toStage();
      expect(stage.left, greaterThanOrEqualTo(0));
      expect(stage.right, lessThanOrEqualTo(cols));
      expect(stage.top, greaterThanOrEqualTo(0));
      final g = Engine(stage, seed: 1);
      for (var i = 0; i < 120; i++) {
        g.step(1 / 60);
      }
      expect(g.dead, 0);
      expect(g.chunks, isEmpty);
    }
  });

  test('고른 만큼 특별한 교실이 생긴다', () {
    final rooms = School.build(biggest.toStage()).rooms;
    expect(rooms.where((r) => r.kind == RoomKind.science).length, 3);
    expect(rooms.where((r) => r.kind == RoomKind.staff).length, 3);
  });

  test('저장했다가 다시 읽어도 똑같다', () {
    final again = CustomSchool.fromJson(
      jsonDecode(jsonEncode(biggest.toJson())) as Map<String, dynamic>,
    );
    expect(again.toJson(), biggest.toJson());
  });

  test('이름은 공백을 정리하고 길이를 제한한다', () {
    expect(CustomSchool.cleanName('   '), '우리학교');
    expect(CustomSchool.cleanName(' 가  나 '), '가 나');
    expect(CustomSchool.cleanName('가' * 30).length, 10);
  });

  test('깨진 저장 값은 건너뛰고 나머지는 읽는다', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({
      'customs': ['{이상한 값', '{"id":1}', jsonEncode(biggest.toJson())],
    });
    final r = await Records.load();
    expect(r.customs.map((c) => c.id), [2]);
  });

  test('개수 제한을 지키고, 고치면 최고 점수를 새로 잰다', () {
    final r = Records(null);
    for (var i = 0; i < CustomSchool.maxSaved + 2; i++) {
      r.saveCustom(CustomSchool(id: r.nextCustomId));
    }
    expect(r.customs.length, CustomSchool.maxSaved);
    r.submit('c1', 500);
    r.saveCustom(r.customs.first.copyWith(name: '새이름'));
    expect(r.customs.first.name, '새이름');
    expect(r.best('c1'), 0);
    r.deleteCustom(1);
    expect(r.customs.any((c) => c.id == 1), isFalse);
  });

  test('효과를 줄여도 점수와 부서지는 양은 비슷하다', () {
    int dead(double detail) {
      var sum = 0;
      for (var seed = 0; seed < 5; seed++) {
        final g = Engine(stages.last, seed: seed)
          ..detail = detail
          ..select(Tool.meteor)
          ..pointerDown(600, ground - 200);
        for (var i = 0; i < 300; i++) {
          g.step(1 / 60);
        }
        sum += g.dead;
      }
      return sum;
    }

    final full = dead(1), low = dead(.25);
    expect((full - low).abs() / full, lessThan(.15));
  });
}
