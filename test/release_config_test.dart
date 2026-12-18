import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 8단계: 비공개 테스트용 릴리스 빌드 설정 점검.
///
/// 이 기계에는 안드로이드 SDK가 없어도 돌 수 있게, 설정 파일 글자를 읽어서
/// "실수로 바뀌면 플레이 업로드가 막히는 값"을 지킨다. 실제 빌드는 GitHub Actions가 한다.
void main() {
  String read(String path) => File(path).readAsStringSync();

  group('릴리스 빌드 설정', () {
    test('앱 ID는 com.sinbiworks.forge_gambler다(플레이에 올리면 못 바꿈)', () {
      final gradle = read('android/app/build.gradle.kts');
      expect(
        gradle,
        contains('applicationId = "com.sinbiworks.forge_gambler"'),
      );
      expect(gradle, contains('namespace = "com.sinbiworks.forge_gambler"'));
    });

    test('pubspec 버전은 "x.y.z+번호" 꼴이다', () {
      final version = RegExp(
        r'^version:\s*(\S+)',
        multiLine: true,
      ).firstMatch(read('pubspec.yaml'))?.group(1);
      expect(version, isNotNull);
      expect(
        RegExp(r'^\d+\.\d+\.\d+\+\d+$').hasMatch(version!),
        isTrue,
        reason: version,
      );
    });

    test('업로드 키가 있으면 업로드 키로, 없을 때만 디버그 키로 서명한다', () {
      final gradle = read('android/app/build.gradle.kts');
      expect(gradle, contains('rootProject.file("key.properties")'));
      for (final env in [
        'ANDROID_KEYSTORE_PATH',
        'ANDROID_KEYSTORE_PASSWORD',
        'ANDROID_KEY_ALIAS',
        'ANDROID_KEY_PASSWORD',
      ]) {
        expect(gradle, contains(env));
      }
      expect(gradle, contains('signingConfigs.getByName("upload")'));
      // 디버그 키는 업로드 키가 없을 때(else)만 쓴다.
      final releaseBlock = gradle.substring(gradle.indexOf('release {'));
      expect(
        releaseBlock.indexOf('hasUploadKey'),
        lessThan(releaseBlock.indexOf('getByName("debug")')),
      );
    });

    test('키 파일과 비밀번호 파일은 git에 올라가지 않는다', () {
      final ignore = read('android/.gitignore');
      expect(ignore, contains('key.properties'));
      expect(ignore, contains('**/*.jks'));
      expect(ignore, contains('**/*.keystore'));
      // 레포 안에 키 파일이 실수로 들어 있지 않은지도 본다.
      final keyFiles = Directory('.')
          .listSync(recursive: true, followLinks: false)
          .whereType<File>()
          .where(
            (f) => !f.path.contains(
              '${Platform.pathSeparator}build${Platform.pathSeparator}',
            ),
          )
          .where((f) => !f.path.contains('.dart_tool'))
          .where(
            (f) =>
                f.path.endsWith('.jks') ||
                f.path.endsWith('.keystore') ||
                f.path.endsWith('key.properties'),
          );
      expect(keyFiles, isEmpty);
    });

    test('세로 고정, 앱 이름이 매니페스트에 있다', () {
      final manifest = read('android/app/src/main/AndroidManifest.xml');
      expect(manifest, contains('android:label="대장간 도박사"'));
      expect(manifest, contains('android:screenOrientation="portrait"'));
    });

    test('시작 화면 바탕은 게임과 같은 남색이다(흰 화면 번쩍임 방지)', () {
      final colors = read('android/app/src/main/res/values/colors.xml');
      expect(colors, contains('#0B1026'));
      for (final path in [
        'android/app/src/main/res/drawable/launch_background.xml',
        'android/app/src/main/res/drawable-v21/launch_background.xml',
      ]) {
        expect(read(path), contains('@color/forge_night'), reason: path);
        expect(
          read(path),
          isNot(contains('@android:color/white')),
          reason: path,
        );
      }
    });

    test('Actions는 업로드 키가 있을 때 플레이용 .aab도 만든다', () {
      final workflow = read('.github/workflows/android-apk.yml');
      expect(workflow, contains('ANDROID_KEYSTORE_BASE64'));
      expect(workflow, contains('flutter build appbundle --release'));
      expect(workflow, contains('--build-number=\${{ github.run_number }}'));
    });
  });
}
