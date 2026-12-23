// 효과음과 배경음악 재생.
//
// 소리 파일(assets/sfx/*.wav, assets/music/*.wav)은 tool/make_sfx.py가 코드로 합성한 것이다
// (저작권 걱정 없음). 화면은 SoundBoard.instance.play(Sfx.hammer)처럼 부르기만 하면 된다.
//
// - 설정에서 효과음을 끄면 효과음을, 배경음악을 끄면 음악을 내지 않는다(22단계에서 나눔).
// - 소리가 안 나는 환경(테스트, 플러그인 오류)에서는 조용히 넘어간다. 소리 때문에
//   게임이 멈추면 안 되기 때문이다.
// - 짧은 소리를 빨리 내려고 안드로이드의 '저지연(lowLatency)' 재생을 쓰고,
//   같은 소리를 연달아 낼 수 있게 자주 나는 소리는 플레이어를 2개씩 돌려 쓴다.
// - 다른 앱의 음악을 끊지 않도록(같이 들리도록) 설정한다.
// - 배경음악은 플레이어 하나로 끝없이 반복하고, 앱이 뒤로 가면 멈췄다가 돌아오면 다시 튼다.

import 'dart:async';
import 'dart:io' show Platform;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../settings/app_settings.dart';

/// 게임에서 쓰는 효과음. 이름은 assets/sfx/의 파일 이름과 같다.
enum Sfx {
  hammer('hammer', players: 2),
  hammerPerfect('hammer_perfect', players: 2),
  hammerMiss('hammer_miss', players: 2),
  success('success'),
  down('down'),
  destroy('destroy'),
  coin('coin', players: 2),
  tap('tap', players: 2),

  // 22단계: 단계가 오를수록 한 칸씩 높아지는 성공음(+1~+10).
  success1('success_1'),
  success2('success_2'),
  success3('success_3'),
  success4('success_4'),
  success5('success_5'),
  success6('success_6'),
  success7('success_7'),
  success8('success_8'),
  success9('success_9'),
  success10('success_10'),

  /// +7 이상을 두드릴 때 깔리는 심장 박동.
  heartbeat('heartbeat'),

  /// 왕실 주문이 찾아올 때, 판을 깼을 때.
  fanfare('fanfare'),

  /// 판에 실패했을 때.
  fail('fail'),

  /// 아침 사건 카드가 나올 때.
  card('card');

  const Sfx(this.file, {this.players = 1});

  /// 확장자를 뺀 파일 이름.
  final String file;

  /// 돌려 쓰는 플레이어 수(빨리 연달아 나는 소리만 2개).
  final int players;

  /// AssetSource에 넘기는 경로(assets/는 빼고 쓴다).
  String get assetPath => 'sfx/$file.wav';

  /// +[level]로 올랐을 때의 성공음. 범위를 벗어나면 가까운 끝(+1, +10)으로.
  /// 무한 모드의 +11 이상은 +10 소리를 그대로 쓴다.
  static Sfx successFor(int level) => _successes[level.clamp(1, 10) - 1];

  static const List<Sfx> _successes = [
    success1,
    success2,
    success3,
    success4,
    success5,
    success6,
    success7,
    success8,
    success9,
    success10,
  ];
}

/// 배경음악(22단계). 기획안: 잔잔한 대장간 루프 1곡, 왕실 주문용 긴장감 있는 곡 1곡.
enum Bgm {
  forge('forge_calm'),
  royal('royal_tense');

  const Bgm(this.file);
  final String file;
  String get assetPath => 'music/$file.wav';
}

class SoundBoard {
  SoundBoard._();

  static final SoundBoard instance = SoundBoard._();

  final Map<Sfx, List<AudioPlayer>> _players = {};
  final Map<Sfx, int> _next = {};
  bool _ready = false;
  bool _broken = false; // 플러그인 오류가 한 번 나면 더 시도하지 않는다.

  // ── 배경음악 ──
  AudioPlayer? _music;

  /// 지금 화면이 원하는 곡. null이면 조용히.
  Bgm? _wanted;

  /// 실제로 틀어 둔 곡(같은 곡을 다시 틀지 않게).
  Bgm? _playing;

  /// 마지막으로 틀었던 곡(멈췄다가 같은 곡이면 이어서 튼다).
  Bgm? _loaded;
  bool _appPaused = false;
  AppLifecycleListener? _lifecycle;

  /// 화면이 원하는 곡(테스트에서 확인용).
  @visibleForTesting
  Bgm? get wantedMusic => _wanted;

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
        for (var i = 0; i < sfx.players; i++) {
          final p = AudioPlayer();
          await p.setPlayerMode(PlayerMode.lowLatency);
          await p.setReleaseMode(ReleaseMode.stop);
          await p.setSource(AssetSource(sfx.assetPath));
          list.add(p);
        }
        _players[sfx] = list;
        _next[sfx] = 0;
      }
      // 배경음악은 길어서 보통 재생(mediaPlayer)으로 반복한다.
      final music = AudioPlayer();
      await music.setReleaseMode(ReleaseMode.loop);
      await music.setVolume(0.45); // 효과음이 묻히지 않게 작게
      _music = music;
      AppSettings.instance.addListener(_syncMusic);
      _lifecycle = AppLifecycleListener(
        onHide: () {
          _appPaused = true;
          _syncMusic();
        },
        onShow: () {
          _appPaused = false;
          _syncMusic();
        },
      );
      _ready = true;
      _syncMusic(); // 준비되기 전에 화면이 부탁한 곡이 있으면 지금 튼다.
    } catch (e) {
      _broken = true;
      debugPrint('소리 준비 실패, 소리 없이 계속: $e');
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

  /// 화면이 바라는 배경음악을 정한다. null이면 음악을 끈다.
  /// 같은 곡이면 처음부터 다시 틀지 않고 이어서 흐른다.
  void music(Bgm? bgm) {
    _wanted = bgm;
    _syncMusic();
  }

  /// 원하는 곡, 설정, 앱이 앞에 있는지를 보고 음악을 맞춘다.
  void _syncMusic() {
    final player = _music;
    if (!_ready || _broken || player == null) return;
    final target = AppSettings.instance.musicOn && !_appPaused ? _wanted : null;
    if (target == _playing) return;
    _playing = target;
    unawaited(() async {
      try {
        if (target == null) {
          await player.pause();
        } else if (target == _loaded) {
          await player.resume(); // 같은 곡: 멈춘 자리에서 이어서
        } else {
          _loaded = target;
          await player.stop();
          await player.play(AssetSource(target.assetPath));
        }
      } catch (e) {
        debugPrint('배경음악 재생 실패: $e');
      }
    }());
  }

  /// 테스트에서 상태를 되돌린다.
  @visibleForTesting
  void resetForTest() {
    _wanted = null;
    _playing = null;
    _loaded = null;
    _lifecycle?.dispose();
    _lifecycle = null;
  }
}
