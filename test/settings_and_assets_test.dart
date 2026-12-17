import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forge_gambler/audio/sound_board.dart';
import 'package:forge_gambler/settings/app_settings.dart';
import 'package:forge_gambler/ui/screens/settings_screen.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  tearDown(AppSettings.instance.reset);

  group('설정 화면', () {
    testWidgets('효과음·진동 줄을 누르면 꺼지고, 다시 누르면 켜진다', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));
      final settings = AppSettings.instance;
      expect(settings.soundOn, isTrue);
      expect(settings.vibrationOn, isTrue);

      await tester.tap(find.byKey(const ValueKey('setting-sound')));
      await tester.pump();
      expect(settings.soundOn, isFalse);
      expect(find.text('꺼짐'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('setting-vibration')));
      await tester.pump();
      expect(settings.vibrationOn, isFalse);

      await tester.tap(find.byKey(const ValueKey('setting-sound')));
      await tester.pump();
      expect(settings.soundOn, isTrue);
    });
  });

  group('저작권 없는 에셋', () {
    test('효과음 파일이 모두 있고 WAV 형식이다(tool/make_sfx.py가 만든 것)', () {
      for (final sfx in Sfx.values) {
        final file = File('assets/${sfx.assetPath}');
        expect(file.existsSync(), isTrue, reason: file.path);
        final head = file.readAsBytesSync().sublist(0, 12);
        expect(String.fromCharCodes(head.sublist(0, 4)), 'RIFF');
        expect(String.fromCharCodes(head.sublist(8, 12)), 'WAVE');
      }
    });

    test('앱에 폰트 파일을 싣지 않는다(기기 기본 글꼴 사용)', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec.contains('fonts:'), isFalse);
      expect(pubspec.contains('.ttf'), isFalse);
    });

    test('CREDITS.md에 효과음과 아이콘 출처가 적혀 있다', () {
      final credits = File('CREDITS.md').readAsStringSync();
      expect(credits, contains('tool/make_sfx.py'));
      expect(credits, contains('tool/make_icons.py'));
    });
  });
}
