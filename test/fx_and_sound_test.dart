// 소리와 파티클 연출 테스트(22단계).
//
// 실행 위치: 레포 맨 위 폴더에서 `flutter test test/fx_and_sound_test.dart`

import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge_gambler/audio/sound_board.dart';
import 'package:forge_gambler/logic/hammer_timing.dart';
import 'package:forge_gambler/save/auto_save.dart';
import 'package:forge_gambler/settings/app_settings.dart';
import 'package:forge_gambler/ui/forge_fx.dart';
import 'package:forge_gambler/ui/screens/settings_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test.dart' show sessionWith, pumpForge, hammerAndWait, textOf;

void main() {
  group('파티클 계산(ForgeFx)', () {
    test('판정마다 불꽃 수가 다르고, 빗나감은 불꽃이 없다', () {
      expect(
        ForgeFx.sparkCount(TimingGrade.perfect),
        greaterThan(ForgeFx.sparkCount(TimingGrade.good)),
      );
      expect(
        ForgeFx.sparkCount(TimingGrade.good),
        greaterThan(ForgeFx.sparkCount(TimingGrade.normal)),
      );
      expect(ForgeFx.sparkCount(TimingGrade.miss), 0);

      final fx = ForgeFx(random: Random(1));
      fx.spawn(FxKind.sparks, now: 0, count: 0);
      expect(fx.isEmpty, isTrue);
    });

    test('한꺼번에 떠 있는 알갱이는 최대 수를 넘지 않고, 다 사라지면 비워진다', () {
      final fx = ForgeFx(random: Random(2));
      for (var i = 0; i < 10; i++) {
        fx.spawn(FxKind.destroy, now: 0);
      }
      expect(fx.particleCount, ForgeFx.maxParticles);
      fx.prune(5);
      expect(fx.isEmpty, isTrue);
    });

    test('파괴 조각은 1.2초 안에 사라지고, 불꽃은 위로 튀었다가 떨어진다', () {
      final fx = ForgeFx(random: Random(3))
        ..spawn(FxKind.destroy, now: 0)
        ..spawn(FxKind.sparks, now: 0, count: 5);
      final destroy = fx.bursts.first;
      expect(destroy.endsAt, lessThanOrEqualTo(1.2));
      for (final p in fx.bursts.last.particles) {
        expect(p.vy, lessThan(0)); // 처음에는 위로
        expect(p.gravity, greaterThan(0)); // 그러다 떨어진다
        expect(p.alphaAt(0), 1);
        expect(p.alphaAt(p.life), 0);
        // 같은 시각이면 언제 물어도 같은 자리(계산식으로 바로 구한다).
        expect(p.positionAt(0.2), p.positionAt(0.2));
      }
    });
  });

  group('소리 파일', () {
    test('성공음은 +1~+10마다 따로 있고, 범위를 벗어나면 끝 소리를 쓴다', () {
      expect(Sfx.successFor(1), Sfx.success1);
      expect(Sfx.successFor(10), Sfx.success10);
      expect(Sfx.successFor(15), Sfx.success10); // 무한 모드 +11 이상
      expect(Sfx.successFor(0), Sfx.success1);
      final bytes = {
        for (var lv = 1; lv <= 10; lv++)
          File('assets/${Sfx.successFor(lv).assetPath}')
              .readAsBytesSync()
              .join(','),
      };
      expect(bytes, hasLength(10), reason: '단계마다 음 높이가 달라야 한다');
    });

    test('배경음악 2곡이 있고 WAV 형식이며, pubspec에 들어 있다', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, contains('assets/music/'));
      for (final bgm in Bgm.values) {
        final file = File('assets/${bgm.assetPath}');
        expect(file.existsSync(), isTrue, reason: file.path);
        final head = file.readAsBytesSync().sublist(0, 12);
        expect(String.fromCharCodes(head.sublist(0, 4)), 'RIFF');
        expect(String.fromCharCodes(head.sublist(8, 12)), 'WAVE');
        // 저사양 기기와 앱 크기를 생각해 곡 하나는 1MB 아래로.
        expect(file.lengthSync(), lessThan(1024 * 1024));
      }
    });
  });

  group('설정: 배경음악', () {
    tearDown(AppSettings.instance.reset);

    testWidgets('배경음악 줄을 누르면 꺼지고, 저장 값에 남는다', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));
      await tester.tap(find.byKey(const ValueKey('setting-music')));
      await tester.pump();
      final settings = AppSettings.instance;
      expect(settings.musicOn, isFalse);
      expect(settings.soundOn, isTrue); // 효과음은 그대로
      final saved = settings.toSave();
      settings.reset();
      settings.loadSave(saved);
      expect(settings.musicOn, isFalse);
      // 옛 저장(음악 값 없음)은 켜짐으로 읽는다.
      settings.loadSave({'soundOn': true});
      expect(settings.musicOn, isTrue);
    });
  });

  group('영업 화면 연출', () {
    setUp(rootBundle.clear);
    setUp(() => AutoSave.instance.resetForTest());

    testWidgets('+7을 노리면 화면 가장자리가 붉어지고, 심장 박동이 뛰어도 잘 그려진다', (tester) async {
      // 굴림 0이면 늘 성공한다. +6까지 올리면 다음 시도가 +7이다.
      await pumpForge(tester, sessionWith(List.filled(12, 0), gold: 500));
      expect(SoundBoard.instance.wantedMusic, Bgm.forge);
      for (var i = 0; i < 5; i++) {
        await hammerAndWait(tester);
      }
      expect(textOf(tester, 'level'), '+5');
      expect(find.byKey(const ValueKey('tension-vignette')), findsNothing);

      await hammerAndWait(tester);
      expect(textOf(tester, 'level'), '+6');
      expect(find.byKey(const ValueKey('tension-vignette')), findsOneWidget);
      // 심장 박동이 한 번 뛰어도 문제없이 그려진다.
      await tester.pump(const Duration(milliseconds: 1200));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byKey(const ValueKey('tension-vignette')), findsOneWidget);

      // 불꽃·빛가루가 다 사라질 때까지 흘려도 멈춰 있지 않는다(파티클 시계가 멈춘다).
      await tester.pump(const Duration(seconds: 2));
    });
  });
}
