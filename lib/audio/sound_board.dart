// 효과음 재생.
//
// 소리 파일(assets/sfx/*.wav)은 tool/make_sfx.py가 코드로 합성한 것이다(저작권 걱정 없음).
// 화면은 SoundBoard.instance.play(Sfx.hammer)처럼 부르기만 하면 된다.
//
// - 설정에서 효과음을 끄면 아무 소리도 내지 않는다.
// - 소리가 안 나는 환경(테스트, 플러그인 오류)에서는 조용히 넘어간다. 소리 때문에
//   게임이 멈추면 안 되기 때문이다.
// - 짧은 소리를 빨리 내려고 안드로이드의 '저지연(lowLatency)' 재생을 쓰고,
//   같은 소리를 연달아 낼 수 있게 소리마다 플레이어를 2개씩 돌려 쓴다.
// - 다른 앱의 음악을 끊지 않도록(같이 들리도록) 설정한다.

import 'dart:async';
import 'dart:io' show Platform;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import '../settings/app_settings.dart';

/// 게임에서 쓰는 효과음. 이름은 assets/sfx/의 파일 이름과 같다.
enum Sfx {
  hammer('hammer'),
  hammerPerfect('hammer_perfect'),
  hammerMiss('hammer_miss'),
  success('success'),
  down('down'),
  destroy('destroy'),
  coin('coin'),
  tap('tap');

  const Sfx(this.file);

  /// 확장자를 뺀 파일 이름.
  final String file;

  /// AssetSource에 넘기는 경로(assets/는 빼고 쓴다).
  String get assetPath => 'sfx/$file.wav';
}

class SoundBoard {
  SoundBoard._();

  static final SoundBoard instance = SoundBoard._();

  /// 소리마다 돌려 쓰는 플레이어 수.
  static const int playersPerSound = 2;

  final Map<Sfx, List<AudioPlayer>> _players = {};
  final Map<Sfx, int> _next = {};
  bool _ready = false;
  bool _broken = false; // 플러그인 오류가 한 번 나면 더 시도하지 않는다.

  /// flutter test 안에서 돌고 있는지(테스트에는 소리 장치가 없다).
  static bool get _inTest =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  /// 앱을 시작할 때 한 번 불러서 소리를 미리 읽어 둔다. 첫 망치질 소리가 늦지 않게.
  Future<void> preload() async {
    if (_ready || _broken || _inTest) return;
    try {
      await AudioPlayer.global.setAudioContext(
        AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers)
            .build(),
      );
      for (final sfx in Sfx.values) {
        final list = <AudioPlayer>[];
        for (var i = 0; i < playersPerSound; i++) {
          final p = AudioPlayer();
          await p.setPlayerMode(PlayerMode.lowLatency);
          await p.setReleaseMode(ReleaseMode.stop);
          await p.setSource(AssetSource(sfx.assetPath));
          list.add(p);
        }
        _players[sfx] = list;
        _next[sfx] = 0;
      }
      _ready = true;
    } catch (e) {
      _broken = true;
      debugPrint('효과음 준비 실패, 소리 없이 계속: $e');
    }
  }

  /// [sfx]를 한 번 낸다. 기다리지 않고 바로 돌아온다.
  void play(Sfx sfx) {
    if (!AppSettings.instance.soundOn || !_ready || _broken) return;
    final list = _players[sfx];
    if (list == null || list.isEmpty) return;
    final i = _next[sfx]!;
    _next[sfx] = (i + 1) % list.length;
    final player = list[i];
    // 같은 플레이어가 아직 울리고 있으면 멈추고 처음부터 다시 낸다.
    unawaited(
      player.stop().then((_) => player.resume()).catchError((Object e) {
        debugPrint('효과음 재생 실패: $e');
      }),
    );
  }
}
