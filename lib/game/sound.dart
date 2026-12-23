import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import 'config.dart';

/// 효과음 재생. 같은 소리가 한꺼번에 쏟아지지 않게 간격과 동시 재생 수를 제한한다.
class SoundBoard {
  SoundBoard({this.muted = false});
  bool muted;

  static const _maxPlayers = 3;
  static const _gapMs = {
    Sfx.crack: 60,
    Sfx.glass: 80,
    Sfx.boom: 70,
    Sfx.bigBoom: 120,
    Sfx.rumble: 220,
    Sfx.laser: 110,
    Sfx.whoosh: 110,
    Sfx.meow: 300,
    Sfx.bell: 1000,
    Sfx.click: 40,
  };

  final _pools = <Sfx, AudioPool>{};
  final _last = <Sfx, int>{};
  final _clock = Stopwatch()..start();

  Future<void> load() async {
    try {
      // 듣던 음악을 끊지 않는다
      await AudioPlayer.global.setAudioContext(
        AudioContextConfig(
          focus: AudioContextConfigFocus.mixWithOthers,
        ).build(),
      );
    } catch (e) {
      debugPrint('오디오 설정 실패: $e');
    }
    await Future.wait(
      Sfx.values.map((s) async {
        try {
          _pools[s] = await AudioPool.createFromAsset(
            path: 'sfx/${s.name}.wav',
            maxPlayers: _maxPlayers,
          );
        } catch (e) {
          debugPrint('효과음 ${s.name} 불러오기 실패: $e');
        }
      }),
    );
  }

  void play(Sfx s, [double volume = 1]) {
    final pool = _pools[s];
    if (muted || pool == null) return;
    final now = _clock.elapsedMilliseconds;
    if (now - (_last[s] ?? -9999) < _gapMs[s]!) return;
    _last[s] = now;
    pool
        .start(volume: volume)
        .then<void>((_) {}, onError: (Object e) => debugPrint('효과음 재생 실패: $e'));
  }
}
