import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game/challenge.dart';
import '../game/config.dart';
import '../game/custom_school.dart';
import '../game/story.dart';

/// 최고 점수, 코인, 도구 레벨, 소리 설정.
/// 저장이 안 되는 환경에서는 앱이 켜져 있는 동안만 기억한다.
class Records {
  Records(this._prefs);
  final SharedPreferences? _prefs;
  final _memory = <String, int>{};

  static Future<Records> load() async {
    try {
      return Records(await SharedPreferences.getInstance());
    } catch (_) {
      return Records(null);
    }
  }

  int _get(String key, int fallback) =>
      _memory[key] ?? _prefs?.getInt(key) ?? fallback;

  void _set(String key, int value) {
    _memory[key] = value;
    _prefs?.setInt(key, value);
  }

  /// [id]는 기본 학교면 '0'~'2', 직접 만든 학교면 'c번호'.
  int best(String id) => _get('best$id', 0);

  /// 새 기록이면 저장하고 true.
  bool submit(String id, int score) {
    if (score <= best(id)) return false;
    _set('best$id', score);
    return true;
  }

  /// 스토리에서 받은 별(0이면 아직 통과하지 못함).
  int chapterStars(int n) => _get('chapter$n', 0);
  bool chapterOpen(int n) => n == 1 || chapterStars(n - 1) > 0;
  int get totalStars => [
    for (final c in chapters) chapterStars(c.number),
  ].fold(0, (a, b) => a + b);

  /// 통과를 기록하고 보너스 코인을 돌려준다. 보너스는 처음 통과할 때만 나온다.
  int clearChapter(int n, int stars) {
    final first = chapterStars(n) == 0;
    if (stars > chapterStars(n)) _set('chapter$n', stars);
    return first ? chapterBonus(n) : 0;
  }

  int challengeStars(int n) => _get('challenge$n', 0);
  int get challengesDone =>
      challenges.where((c) => challengeStars(c.number) > 0).length;

  /// 한 곳에서 막혀도 다른 걸 해볼 수 있게 세 개까지 앞서 열어준다.
  bool challengeOpen(int n) => n <= challengesDone + 3;

  int clearChallenge(int n, int stars) {
    final first = challengeStars(n) == 0;
    if (stars > challengeStars(n)) _set('challenge$n', stars);
    return first ? challengeBonus(n) : 0;
  }

  int get coins => _get('coins', 0);
  void addCoins(int n) => _set('coins', coins + n);

  /// 0이면 잠김.
  int level(Tool t) => _get(
    'level_${t.name}',
    t.unlockCost == 0 ? 1 : 0,
  ).clamp(t.unlockCost == 0 ? 1 : 0, maxToolLevel);

  Map<Tool, int> get levels => {for (final t in Tool.values) t: level(t)};

  bool canBuy(Tool t) {
    final cost = t.costFrom(level(t));
    return cost != null && coins >= cost;
  }

  /// 해금하거나 한 단계 강화한다. 코인이 모자라거나 최고 레벨이면 false.
  bool buy(Tool t) {
    if (!canBuy(t)) return false;
    final now = level(t);
    _set('coins', coins - t.costFrom(now)!);
    _set('level_${t.name}', now + 1);
    return true;
  }

  /// 직접 만든 학교들. 읽지 못하는 것은 건너뛴다.
  late final List<CustomSchool> _customs = _readCustoms();
  List<CustomSchool> get customs => List.unmodifiable(_customs);

  List<CustomSchool> _readCustoms() {
    final list = <CustomSchool>[];
    for (final s in _prefs?.getStringList('customs') ?? const <String>[]) {
      try {
        list.add(CustomSchool.fromJson(jsonDecode(s) as Map<String, dynamic>));
      } catch (e) {
        debugPrint('저장된 학교를 읽지 못했어요: $e');
      }
    }
    return list;
  }

  int get nextCustomId => _get('customId', 0) + 1;

  /// 새로 저장하거나 같은 번호의 학교를 바꾼다. 학교가 달라지면 최고 점수도 새로 잰다.
  void saveCustom(CustomSchool c) {
    final i = _customs.indexWhere((o) => o.id == c.id);
    if (i < 0) {
      if (_customs.length >= CustomSchool.maxSaved) return;
      _customs.add(c);
      _set('customId', c.id);
    } else {
      _customs[i] = c;
      _set('bestc${c.id}', 0);
    }
    _writeCustoms();
  }

  void deleteCustom(int id) {
    _customs.removeWhere((c) => c.id == id);
    _set('bestc$id', 0);
    _writeCustoms();
  }

  void _writeCustoms() => _prefs?.setStringList('customs', [
    for (final c in _customs) jsonEncode(c.toJson()),
  ]);

  bool get muted => _prefs?.getBool('muted') ?? false;
  set muted(bool v) => _prefs?.setBool('muted', v);
}
