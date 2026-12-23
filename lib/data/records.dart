import 'package:shared_preferences/shared_preferences.dart';

/// 최고 점수와 소리 설정. 저장이 안 되는 환경에서도 게임은 계속된다.
class Records {
  Records(this._prefs);
  final SharedPreferences? _prefs;

  static Future<Records> load() async {
    try {
      return Records(await SharedPreferences.getInstance());
    } catch (_) {
      return Records(null);
    }
  }

  int best(int stage) => _prefs?.getInt('best$stage') ?? 0;

  /// 새 기록이면 저장하고 true.
  bool submit(int stage, int score) {
    if (score <= best(stage)) return false;
    _prefs?.setInt('best$stage', score);
    return true;
  }

  bool get muted => _prefs?.getBool('muted') ?? false;
  set muted(bool v) => _prefs?.setBool('muted', v);
}
