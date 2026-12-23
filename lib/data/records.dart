import 'package:shared_preferences/shared_preferences.dart';

import '../game/config.dart';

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

  int best(int stage) => _get('best$stage', 0);

  /// 새 기록이면 저장하고 true.
  bool submit(int stage, int score) {
    if (score <= best(stage)) return false;
    _set('best$stage', score);
    return true;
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

  bool get muted => _prefs?.getBool('muted') ?? false;
  set muted(bool v) => _prefs?.setBool('muted', v);
}
