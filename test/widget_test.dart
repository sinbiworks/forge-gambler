import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge_gambler/app.dart';
import 'package:forge_gambler/logic/enhance_engine.dart';
import 'package:forge_gambler/logic/enhance_table.dart';
import 'package:forge_gambler/logic/forge_session.dart';
import 'package:forge_gambler/ui/forge_screen.dart';
import 'package:material_ui/material_ui.dart';

/// 정해 둔 순서대로 굴림 값을 내놓는 가짜 난수 생성기.
class FixedRandom implements Random {
  FixedRandom(this.values);
  final List<int> values;
  var _i = 0;

  @override
  int nextInt(int max) => values[_i++ % values.length];

  @override
  bool nextBool() => nextInt(2) == 1;

  @override
  double nextDouble() => nextInt(100) / 100;
}

ForgeSession sessionWith(List<int> rolls) => ForgeSession(
  EnhanceEngine(
    EnhanceTable.fromJson(
      jsonDecode(File('assets/data/enhance_table.json').readAsStringSync())
          as Map<String, dynamic>,
    ),
    random: FixedRandom(rolls),
  ),
);

/// 테스트용 시계. 타이밍 게이지가 이 시각을 읽으므로, 값을 바꿔 "언제 눌렀는지"를 정한다.
/// 0이면 게이지 표시가 왼쪽 끝(빗나감)에 있다.
class FakeClock {
  Duration now = Duration.zero;
  Duration call() => now;
}

/// 영업 화면만 따로 띄운다. 갤럭시 S25+와 비슷한 세로 화면 크기로 맞춘다.
Future<void> pumpForge(
  WidgetTester tester,
  ForgeSession session, {
  FakeClock? clock,
}) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);
  final c = clock ?? FakeClock();
  await tester.pumpWidget(
    MaterialApp(
      home: ForgeScreen(session: session, clock: c.call),
    ),
  );
}

/// 망치를 누르고, 타이밍 확률을 보여 주는 0.3초가 지나 결과가 나올 때까지 기다린다.
Future<void> hammerAndWait(WidgetTester tester) async {
  await tester.tap(find.text('망치'));
  await tester.pump(const Duration(milliseconds: 400));
}

String textOf(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(ValueKey(key))).data!;

void main() {
  // 앞 테스트에서 읽어 둔 확률표(캐시)를 지운다. 캐시된 읽기 작업은 앞 테스트의
  // 가짜 시계에 묶여 있어서, 다음 테스트에서 기다리면 끝나지 않는다.
  setUp(rootBundle.clear);

  testWidgets('타이틀 화면에 게임 이름과 시작 버튼이 보인다', (tester) async {
    await tester.pumpWidget(const ForgeGamblerApp());
    // 배경 애니메이션이 계속 돌기 때문에 pumpAndSettle 대신 한 프레임만 진행한다.
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('대장간 도박사'), findsOneWidget);
    expect(find.text('시작하기'), findsOneWidget);
  });

  testWidgets('홈 → 영업 시작 → 일반 모드를 누르면 확률표를 읽고 영업 화면이 열린다', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const ForgeGamblerApp());
    await tester.pump(const Duration(milliseconds: 100));

    Future<void> tapAndWait(String text) async {
      await tester.tap(find.text(text));
      // 화면 전환 애니메이션(과 확률표 읽기)을 기다린다.
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await tapAndWait('시작하기');
    await tapAndWait('영업 시작');
    await tapAndWait('일반 모드');
    // 확률표 파일 읽기는 진짜 시간이 흘러야 끝날 때가 있어 조금씩 기다린다.
    for (var i = 0; i < 100 && find.text('망치').evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }

    expect(find.byType(ForgeScreen), findsOneWidget);
    expect(find.text('망치'), findsOneWidget);
    expect(textOf(tester, 'day'), '1/5일');
    expect(textOf(tester, 'gold'), '100');
    expect(textOf(tester, 'level'), '+0');
    expect(find.text('성공 95%'), findsOneWidget);
  });

  testWidgets('망치를 누르면 골드가 줄고 결과가 화면에 나온다', (tester) async {
    await pumpForge(tester, sessionWith([0, 99]));

    await hammerAndWait(tester);
    expect(textOf(tester, 'gold'), '98');
    expect(textOf(tester, 'level'), '+1');
    expect(textOf(tester, 'result'), '성공! +0 → +1');
    expect(find.text('성공 90%'), findsOneWidget); // +1의 확률로 바뀜

    await hammerAndWait(tester);
    expect(textOf(tester, 'gold'), '96');
    expect(textOf(tester, 'level'), '+1');
    expect(textOf(tester, 'result'), '유지. +1 그대로');
  });

  testWidgets('파괴되면 잠깐 뒤 새 무기 받기 버튼이 나온다', (tester) async {
    // +0~+4 성공 다섯 번, +5에서 99는 파괴
    await pumpForge(tester, sessionWith([0, 0, 0, 0, 0, 99]));

    for (var i = 0; i < 6; i++) {
      await hammerAndWait(tester);
    }

    expect(textOf(tester, 'level'), '파괴');
    expect(textOf(tester, 'result'), '파괴! +5 무기가 부서졌어요');
    expect(find.text('새 무기 받기'), findsOneWidget);

    // 파괴 연출 1.2초 동안은 눌러도 반응하지 않는다.
    await tester.tap(find.text('새 무기 받기'));
    await tester.pump();
    expect(textOf(tester, 'level'), '파괴');

    await tester.pump(const Duration(milliseconds: 1300));
    await tester.tap(find.text('새 무기 받기'));
    await tester.pump();
    expect(textOf(tester, 'level'), '+0');
    expect(find.text('망치'), findsOneWidget);
  });

  testWidgets('게이지 끝에서 누르면 빗나감이 뜨고 0.3초 뒤에 결과가 나온다', (tester) async {
    await pumpForge(tester, sessionWith([0]));
    expect(textOf(tester, 'timing'), '가운데에서 누르면 퍼펙트 +8%p');

    await tester.tap(find.text('망치'));
    await tester.pump(const Duration(milliseconds: 100));
    // 판정은 바로 보이지만, 결과는 아직 공개 전이다.
    expect(textOf(tester, 'timing'), '빗나감 -3%p');
    expect(find.text('성공 92%'), findsOneWidget); // 95 - 3
    expect(textOf(tester, 'level'), '+0');
    expect(textOf(tester, 'gold'), '100');

    await tester.pump(const Duration(milliseconds: 300));
    expect(textOf(tester, 'level'), '+1');
    expect(textOf(tester, 'gold'), '98');
  });

  testWidgets('가운데에서 이어서 누르면 퍼펙트와 연속 보너스가 뜬다', (tester) async {
    final clock = FakeClock();
    await pumpForge(tester, sessionWith([0]), clock: clock);

    // 게이지가 0초에 출발했으니, 1.2초 왕복의 4분의 1(0.3초)에 가운데를 지난다.
    clock.now = const Duration(milliseconds: 300);
    await tester.tap(find.text('망치'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(textOf(tester, 'timing'), '퍼펙트 +8%p');
    await tester.pump(const Duration(milliseconds: 400));
    expect(textOf(tester, 'level'), '+1');
    expect(textOf(tester, 'timing'), '퍼펙트 +8%p · 다음 퍼펙트 +9%p');

    // 결과가 나오면 게이지가 그 시각에 다시 출발한다. 다시 0.3초 뒤에 누른다.
    clock.now += const Duration(milliseconds: 300);
    await tester.tap(find.text('망치'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(textOf(tester, 'timing'), '퍼펙트 +9%p (연속 +1)');
    await tester.pump(const Duration(milliseconds: 400));
    expect(textOf(tester, 'level'), '+2');
  });
}
