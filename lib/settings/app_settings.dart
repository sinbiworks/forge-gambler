// 앱 설정: 효과음, 배경음악(22단계), 진동을 켜고 끄기.
//
// 값을 바꾸면 자동 저장(lib/save/auto_save.dart, 14단계)이 기기에 저장하고,
// 앱을 켤 때 읽어 온다. 설정 화면이 값을 바꾸면 듣고 있는 화면이 다시 그려진다.

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class AppSettings extends ChangeNotifier {
  AppSettings._();

  /// 앱 전체가 함께 쓰는 설정 하나.
  static final AppSettings instance = AppSettings._();

  bool _soundOn = true;
  bool _musicOn = true;
  bool _vibrationOn = true;

  /// 효과음을 낼지.
  bool get soundOn => _soundOn;
  set soundOn(bool value) {
    if (value == _soundOn) return;
    _soundOn = value;
    notifyListeners();
  }

  /// 배경음악을 틀지(22단계). 효과음과 따로 끈다.
  bool get musicOn => _musicOn;
  set musicOn(bool value) {
    if (value == _musicOn) return;
    _musicOn = value;
    notifyListeners();
  }

  /// 망치질·결과에 진동을 줄지.
  bool get vibrationOn => _vibrationOn;
  set vibrationOn(bool value) {
    if (value == _vibrationOn) return;
    _vibrationOn = value;
    notifyListeners();
  }

  /// 저장용 값(자동 저장).
  Map<String, Object?> toSave() => {
    'soundOn': _soundOn,
    'musicOn': _musicOn,
    'vibrationOn': _vibrationOn,
  };

  /// 저장해 둔 값을 읽어 온다. 모르는 값은 처음 값(켜짐)으로 둔다.
  void loadSave(Map<String, Object?> json) {
    _soundOn = json['soundOn'] as bool? ?? true;
    _musicOn = json['musicOn'] as bool? ?? true;
    _vibrationOn = json['vibrationOn'] as bool? ?? true;
    notifyListeners();
  }

  /// 테스트에서 처음 값으로 되돌릴 때 쓴다.
  @visibleForTesting
  void reset() {
    _soundOn = true;
    _musicOn = true;
    _vibrationOn = true;
    notifyListeners();
  }
}

/// 진동 세기. 설정에서 진동을 끄면 아무것도 하지 않는다.
enum Buzz {
  light,
  medium,
  heavy;

  /// 이 세기로 한 번 진동한다.
  void play() {
    if (!AppSettings.instance.vibrationOn) return;
    switch (this) {
      case Buzz.light:
        HapticFeedback.lightImpact();
      case Buzz.medium:
        HapticFeedback.mediumImpact();
      case Buzz.heavy:
        HapticFeedback.heavyImpact();
    }
  }
}
