// 저장 파일을 실제로 읽고 쓰는 곳(14단계 자동 저장).
//
// 게임 규칙(무엇을 저장할지)과 기기 저장(어디에 어떻게 쓸지)을 나눠 두었다.
// - [FileSaveStore]: 앱 전용 폴더에 JSON 파일로 쓴다(실제 앱).
// - [MemorySaveStore]: 메모리에만 둔다(테스트. 테스트 기계에는 앱 폴더가 없다).
// 다른 저장 방식(클라우드 저장 등)이 필요하면 [SaveStore]를 하나 더 만들면 된다.

import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// 이름([key]) 하나에 글자 하나를 저장하는 아주 작은 저장소.
abstract class SaveStore {
  /// 저장된 글자. 없으면 null.
  Future<String?> read(String key);

  /// [value]를 저장한다(전에 있던 값은 덮어쓴다).
  Future<void> write(String key, String value);

  /// 저장된 값을 지운다. 없어도 괜찮다.
  Future<void> delete(String key);
}

/// 메모리에만 두는 저장소. 앱을 끄면 사라진다(테스트용).
class MemorySaveStore implements SaveStore {
  final Map<String, String> _values = {};

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async => _values[key] = value;

  @override
  Future<void> delete(String key) async => _values.remove(key);
}

/// 앱 전용 폴더(다른 앱이 못 보는 곳)에 `이름.json` 파일로 쓰는 저장소.
///
/// 쓰는 도중 앱이 꺼져도 파일이 반쯤 깨지지 않게, 먼저 `.tmp` 파일에 다 쓴 뒤
/// 이름을 바꿔 끼운다(이름 바꾸기는 한 번에 일어난다).
class FileSaveStore implements SaveStore {
  FileSaveStore({Future<Directory> Function()? folder})
    : _folder = folder ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _folder;
  Directory? _dir;

  Future<File> _file(String key) async {
    final dir = _dir ??= await _folder();
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return File('${dir.path}/$key.json');
  }

  @override
  Future<String?> read(String key) async {
    final file = await _file(key);
    if (!file.existsSync()) return null;
    return file.readAsString();
  }

  @override
  Future<void> write(String key, String value) async {
    final file = await _file(key);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(value, flush: true);
    await tmp.rename(file.path);
  }

  @override
  Future<void> delete(String key) async {
    final file = await _file(key);
    if (file.existsSync()) await file.delete();
  }
}
