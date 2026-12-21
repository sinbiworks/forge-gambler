// 웹(PC 브라우저)에서 쓰는 저장소: 브라우저의 localStorage.
//
// localStorage는 브라우저가 사이트마다 따로 주는 작은 저장 공간이다(보통 5MB).
// 브라우저를 껐다 켜도 남아 있어서, 웹에서도 이어하기와 명성 기록이 유지된다.
// 다만 같은 PC·같은 브라우저 안에서만 이어진다(폰 앱 저장과는 따로다).
//
// 추가 패키지 없이 Dart에 들어 있는 dart:js_interop로 브라우저 기능을 부른다.
// 고르는 규칙은 platform_save_store.dart 참고.

import 'dart:js_interop';

import 'save_store.dart';

/// 브라우저의 window.localStorage.
@JS('localStorage')
external _Storage get _localStorage;

/// localStorage에서 쓰는 세 가지 기능만 Dart로 이어 둔다.
extension type _Storage._(JSObject _) implements JSObject {
  external String? getItem(String key);
  external void setItem(String key, String value);
  external void removeItem(String key);
}

/// 이 기기에서 쓸 저장소를 만든다.
SaveStore createPlatformSaveStore() => LocalStorageSaveStore();

/// localStorage에 `forge_gambler.이름` 칸으로 저장한다.
/// 같은 주소(github.io)의 다른 사이트 값과 섞이지 않게 앞에 게임 이름을 붙인다.
/// 저장 공간이 꽉 찼거나 막혀 있으면(사생활 보호 모드 등) 오류가 나는데,
/// 부르는 쪽(AutoSave)이 오류를 삼키고 게임은 계속된다.
class LocalStorageSaveStore implements SaveStore {
  static const String prefix = 'forge_gambler.';

  @override
  Future<String?> read(String key) async => _localStorage.getItem(prefix + key);

  @override
  Future<void> write(String key, String value) async =>
      _localStorage.setItem(prefix + key, value);

  @override
  Future<void> delete(String key) async =>
      _localStorage.removeItem(prefix + key);
}
