import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import 'config.dart';

/// 효과음 재생. 게임 중에는 재생기를 새로 만들지 않도록 미리 준비해 돌려 쓰고,
/// 소리가 한꺼번에 쏟아져 끊기지 않게 간격을 제한한다.
class SoundBoard {
  SoundBoard({this.muted = false});
  bool muted;

  static const _anyGapMs = 25; // 종류와 상관없이 소리 사이의 최소 간격
  static const _specs = {
    // 소리: (같은 소리끼리의 최소 간격 ms, 재생기 수)
    Sfx.crack: (70, 3),
    Sfx.glass: (90, 2),
    Sfx.boom: (90, 3),
    Sfx.bigBoom: (150, 2),
    Sfx.rumble: (240, 2),
    Sfx.laser: (130, 2),
    Sfx.whoosh: (130, 2),
    Sfx.meow: (300, 1),
    Sfx.roar: (600, 1),
    Sfx.bell: (1000, 1),
    Sfx.click: (50, 1),
  };

  final _players = <Sfx, List<AudioPlayer>>{};
  final _turn = <Sfx, int>{}, _last = <Sfx, int>{};
  final _clock = Stopwatch()..start();
  int _lastAny = -9999;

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
    for (final MapEntry(key: s, value: (_, count)) in _specs.entries) {
      try {
        final list = <AudioPlayer>[];
        for (var i = 0; i < count; i++) {
          final p = AudioPlayer();
          await p.setPlayerMode(PlayerMode.lowLatency);
          await p.setReleaseMode(ReleaseMode.stop);
          await p.setSource(AssetSource('sfx/${s.name}.wav'));
          list.add(p);
        }
        _players[s] = list;
      } catch (e) {
        debugPrint('효과음 ${s.name} 불러오기 실패: $e');
      }
    }
  }

  void play(Sfx s, [double volume = 1]) {
    final list = _players[s];
    if (muted || list == null) return;
    final now = _clock.elapsedMilliseconds;
    if (now - _lastAny < _anyGapMs) return;
    if (now - (_last[s] ?? -9999) < _specs[s]!.$1) return;
    _lastAny = _last[s] = now;
    final turn = _turn[s] = ((_turn[s] ?? -1) + 1) % list.length;
    _restart(list[turn], volume);
  }

  Future<void> _restart(AudioPlayer p, double volume) async {
    try {
      await p.stop();
      if (p.volume != volume) await p.setVolume(volume);
      await p.resume();
    } catch (e) {
      debugPrint('효과음 재생 실패: $e');
    }
  }
}
