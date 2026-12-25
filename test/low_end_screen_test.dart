// 25단계: 저사양·작은 화면 점검.
//
// 싼 안드로이드 폰은 화면이 작고(360×640, 320×568 같은 논리 크기),
// 글자를 크게 키워 쓰는 사람도 많다. 그런 화면에서 모든 화면을 띄워 보고
// 노란·검은 줄무늬(RenderFlex overflow) 같은 그리기 오류가 하나도 없는지 확인한다.

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge_gambler/app.dart';
import 'package:forge_gambler/logic/run_state.dart';
import 'package:forge_gambler/nav/routes.dart';
import 'package:forge_gambler/ui/screens/result_screen.dart';
import 'package:forge_gambler/ui/timing_gauge.dart';
import 'package:forge_gambler/ui/title_screen.dart';
import 'package:material_ui/material_ui.dart';

/// 점검할 화면 크기: (이름, 물리 픽셀 크기, 픽셀 밀도, 글자 배율)
const _devices = <(String, Size, double, double)>[
  ('360x640', Size(720, 1280), 2.0, 1.0),
  ('320x568', Size(640, 1136), 2.0, 1.0),
  ('360x640 글자 1.3배', Size(720, 1280), 2.0, 1.3),
];

/// 판 정보가 필요한 화면은 새 판을 넘긴다.
Object? _argsFor(String route) => switch (route) {
  Routes.daySummary || Routes.shop || Routes.merchant => RunState(),
  Routes.result => ResultArgs(
    success: false,
    run: RunState(),
    reason: '왕실 주문 +9에서 부서졌어요. 위약금을 물고 나니 마지막 밤 임대료도 모자랐어요',
  ),
  _ => null,
};

const _routes = [
  Routes.title,
  Routes.home,
  Routes.modeSelect,
  Routes.forge,
  Routes.daySummary,
  Routes.shop,
  Routes.merchant,
  Routes.cosmeticShop,
  Routes.codex,
  Routes.records,
  Routes.settings,
  Routes.result,
];

const _debug = bool.fromEnvironment('LE_DEBUG');

void main() {
  // 앞 테스트가 읽던 파일(확률표 등)을 기억해 둔 것이 다음 테스트의 가짜 시계에서
  // 끝나지 않을 수 있어, 테스트마다 파일 기억을 비운다(앱 동작과는 상관없는 테스트 준비).
  setUp(() => rootBundle.clear());

  for (final (name, size, dpr, scale) in _devices) {
    for (final route in _routes) {
      testWidgets('$name 화면에서 $route 가 넘치지 않는다', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = dpr;
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        await tester.pumpWidget(
          MaterialApp(
            onGenerateRoute: (s) => Routes.onGenerateRoute(
              RouteSettings(name: route, arguments: _argsFor(route)),
            ),
          ),
        );
        // 파일 읽기(확률표·부적 목록)가 끝나도록 진짜 시간을 조금 흘린다.
        // 영업 화면은 첫 손님의 [받기] 버튼이 보일 때까지 기다린다.
        for (
          var i = 0;
          i < 100 &&
              (i < 30 ||
                  (route == Routes.forge &&
                      find.text('받기').evaluate().isEmpty));
          i++
        ) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump(const Duration(milliseconds: 50));
        }
        // 넘침 같은 그리기 오류가 있으면 여기서 실패한다.
        if (!_debug) expect(tester.takeException(), isNull);
        // 영업 화면은 모루 그림 자리가 충분히 남아야 한다(작은 폰에서 0이 되던 문제).
        if (route == Routes.forge) {
          // 아주 작은 화면은 스크롤로 바뀌어 버튼이 아래에 숨어 있을 수 있다.
          expect(find.text('받기', skipOffstage: false), findsOneWidget);
          // 흔한 저가 폰 크기(360×640, 기본 글자)는 스크롤 없이 한 화면에 다 들어가야 한다.
          if (name == '360x640') {
            expect(find.byKey(const ValueKey('forge-scroll')), findsNothing);
            expect(find.text('받기'), findsOneWidget);
          }
          final anvil = tester.getSize(
            find.byKey(const ValueKey('anvil-area')),
          );
          expect(anvil.height, greaterThanOrEqualTo(100));
        }
        // 타이틀 배경처럼 계속 도는 애니메이션은 화면을 지워서 멈춘다.
        await tester.pumpWidget(const SizedBox());
      });
    }
  }

  testWidgets('홈이 타이틀을 덮으면 타이틀 배경(Flame)이 멈추고, 돌아오면 다시 움직인다', (tester) async {
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const ForgeGamblerApp());
    await tester.pump(const Duration(milliseconds: 100));
    bool paused() =>
        (tester.state(
              find.byType(TitleScreen, skipOffstage: false),
            ) as dynamic).backdrop.paused
            as bool;
    expect(paused(), isFalse);

    await tester.tap(find.text('시작하기'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(paused(), isTrue, reason: '홈에 있는 동안 배경 시계가 멈춰야 한다');

    await tester.tap(find.text('타이틀로'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(paused(), isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('타이밍 게이지 바늘은 자기 칸만 다시 그린다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        onGenerateRoute: (s) =>
            Routes.onGenerateRoute(const RouteSettings(name: Routes.forge)),
      ),
    );
    for (var i = 0; i < 100 && find.text('받기').evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(
      find.descendant(
        of: find.byType(TimingGauge),
        matching: find.byType(RepaintBoundary),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('anvil-repaint')), findsOneWidget);
  });
}
