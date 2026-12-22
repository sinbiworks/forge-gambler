import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge_gambler/save/auto_save.dart';
import 'package:forge_gambler/app.dart';
import 'package:forge_gambler/logic/customer.dart';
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

/// 굴림 값과 손님을 정해 둔 영업 상태. 손님은 모험가 한 명이고, +0 철검을 맡기며
/// 목표 +[target]을 원한다(기본 +10이라 끝까지 두드려 볼 수 있다).
ForgeSession sessionWith(List<int> rolls, {int target = 10, int gold = 100}) =>
    ForgeSession(
      EnhanceEngine(
        EnhanceTable.fromJson(
          jsonDecode(File('assets/data/enhance_table.json').readAsStringSync())
              as Map<String, dynamic>,
        ),
        random: FixedRandom(rolls),
      ),
      startGold: gold,
      customers: ScriptedCustomers([
        Order(kind: CustomerKind.adventurer, startLevel: 0, target: target),
      ]),
    );

/// 테스트용 시계. 타이밍 게이지가 이 시각을 읽으므로, 값을 바꿔 "언제 눌렀는지"를 정한다.
/// 0이면 게이지 표시가 왼쪽 끝(빗나감)에 있다.
class FakeClock {
  Duration now = Duration.zero;
  Duration call() => now;
}

/// 영업 화면만 따로 띄운다. 갤럭시 S25+와 비슷한 세로 화면 크기로 맞춘다.
/// [accept]가 true면 찾아온 첫 손님의 주문을 바로 받아 망치를 들 수 있게 한다.
Future<void> pumpForge(
  WidgetTester tester,
  ForgeSession session, {
  FakeClock? clock,
  bool accept = true,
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
  if (accept) {
    await tester.tap(find.text('받기'));
    await tester.pump();
  }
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
  // 자동 저장(14단계)은 앱 하나에 하나라, 앞 테스트가 남긴 저장된 판을 지운다.
  setUp(() => AutoSave.instance.resetForTest());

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
    for (var i = 0; i < 100 && find.text('받기').evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }

    // 1일째 아침 사건 카드(20단계)가 먼저 뜬다. 1일째는 고르는 사건이 없다.
    expect(find.byKey(const ValueKey('event-card')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('event-close')));
    await tester.pump();
    expect(find.byKey(const ValueKey('event-card')), findsNothing);

    // 영업을 열면 첫 손님이 찾아와 [받기]·[거절] 중 하나를 기다린다.
    expect(find.byType(ForgeScreen), findsOneWidget);
    expect(find.text('받기'), findsOneWidget);
    expect(find.text('거절'), findsOneWidget);
    expect(find.text('새 손님'), findsOneWidget);
    expect(textOf(tester, 'day'), '1/5일');
    expect(textOf(tester, 'gold'), '100');

    await tester.tap(find.text('받기'));
    await tester.pump();
    expect(find.text('망치'), findsOneWidget);
    expect(find.text('주문 진행 중'), findsOneWidget);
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

  testWidgets('파괴되면 위약금을 물고, 잠깐 뒤 다음 손님을 부를 수 있다', (tester) async {
    // +0~+4 성공 다섯 번, +5에서 99는 파괴
    await pumpForge(tester, sessionWith([0, 0, 0, 0, 0, 99]));

    for (var i = 0; i < 6; i++) {
      await hammerAndWait(tester);
    }

    // 비용 2+2+3+4+5+6 = 22, 위약금 40 → 100 - 22 - 40 = 38
    expect(textOf(tester, 'level'), '파괴');
    expect(textOf(tester, 'result'), '파괴! 위약금 40골드를 물었어요');
    expect(textOf(tester, 'gold'), '38');
    expect(find.text('주문 실패'), findsOneWidget);
    expect(find.text('다음 손님'), findsOneWidget);

    // 파괴 연출 1.2초 동안은 눌러도 반응하지 않는다.
    await tester.tap(find.text('다음 손님'));
    await tester.pump();
    expect(textOf(tester, 'level'), '파괴');

    await tester.pump(const Duration(milliseconds: 1300));
    await tester.tap(find.text('다음 손님'));
    await tester.pump();
    expect(textOf(tester, 'level'), '+0');
    expect(find.text('받기'), findsOneWidget);
  });

  testWidgets('파괴 직후 [되돌리기](광고)를 누르면 파괴 전 +5로 돌아간다(판당 1번, 15단계)', (
    tester,
  ) async {
    // +0~+4 성공 다섯 번, +5에서 99는 파괴, 되살린 뒤 또 99로 파괴
    await pumpForge(tester, sessionWith([0, 0, 0, 0, 0, 99, 99]));
    for (var i = 0; i < 6; i++) {
      await hammerAndWait(tester);
    }
    expect(textOf(tester, 'level'), '파괴');
    expect(find.byKey(const ValueKey('ad-revive')), findsOneWidget);
    expect(find.text('다음 손님'), findsOneWidget); // 다음 손님도 고를 수 있다

    await tester.pump(const Duration(milliseconds: 1300)); // 파괴 연출이 끝난 뒤
    await tester.tap(find.byKey(const ValueKey('ad-revive')));
    await tester.pump();
    await tester.pump();
    // 테스트 기기에는 광고가 없어 바로 보상을 받는다. 비용 22만 낸 채로 +5, 위약금은 돌려받음.
    expect(textOf(tester, 'level'), '+5');
    expect(textOf(tester, 'gold'), '78');
    expect(find.text('망치'), findsOneWidget);

    await hammerAndWait(tester); // 다시 파괴
    expect(textOf(tester, 'level'), '파괴');
    expect(find.byKey(const ValueKey('ad-revive')), findsNothing); // 판당 1번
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
    // 목표 +4 주문: 게이지는 1.2초 왕복이다.
    await pumpForge(tester, sessionWith([0], target: 4), clock: clock);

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

  testWidgets('목표에 닿으면 납품하고 보수를 받는다', (tester) async {
    await pumpForge(tester, sessionWith([0], target: 2));
    expect(textOf(tester, 'order-target'), '녹슨 검 +0 → 목표 +2');
    expect(textOf(tester, 'order-terms'), '보수 80 · 위약금 40 · 팁 24/단계');

    await hammerAndWait(tester); // +1, 비용 2
    await hammerAndWait(tester); // +2 목표 도달, 비용 2
    // 바로 납품하지 않고 "납품"과 "한 번 더"를 고르게 한다.
    expect(textOf(tester, 'result'), '목표 달성! 납품할까요, 한 번 더 갈까요?');
    expect(find.text('목표 달성!'), findsOneWidget);
    expect(find.text('보수 80'), findsOneWidget);
    expect(find.text('팁 +24 · 깨지면 -40'), findsOneWidget);
    expect(find.text('망치'), findsNothing);

    await tester.tap(find.text('납품'));
    await tester.pump();
    expect(textOf(tester, 'gold'), '176');
    expect(textOf(tester, 'result'), '납품! +2 녹슨 검, 보수 +80골드');
    expect(find.text('납품 완료'), findsOneWidget);
    expect(find.text('다음 손님'), findsOneWidget);
    expect(find.text('납품 +80골드'), findsOneWidget);
  });

  testWidgets('거절하면 다음 손님이 온다', (tester) async {
    await pumpForge(tester, sessionWith([0]), accept: false);
    expect(find.text('새 손님'), findsOneWidget);
    await tester.tap(find.text('거절'));
    await tester.pump();
    expect(find.text('새 손님'), findsOneWidget);
    expect(find.text('받기'), findsOneWidget);
    expect(textOf(tester, 'gold'), '100');
  });

  testWidgets('한 번 더 성공하고 납품하면 팁까지 받는다', (tester) async {
    await pumpForge(tester, sessionWith([0], target: 2));
    await hammerAndWait(tester); // +1, 비용 2
    await hammerAndWait(tester); // +2, 비용 2
    await tester.tap(find.text('한 번 더')); // 망치처럼 누르는 순간 판정
    await tester.pump(const Duration(milliseconds: 400)); // +3, 비용 3
    expect(textOf(tester, 'level'), '+3');
    expect(find.text('보수 104'), findsOneWidget);
    await tester.tap(find.text('납품'));
    await tester.pump();
    expect(textOf(tester, 'gold'), '${100 - 2 - 2 - 3 + 104}');
    expect(textOf(tester, 'result'), '납품! +3 녹슨 검, 보수 +104골드 (팁 포함)');
  });

  testWidgets('포기를 누르면 한 번 묻고, 무기를 돌려주며 위약금 절반을 낸다', (tester) async {
    await pumpForge(tester, sessionWith([0]));
    await hammerAndWait(tester); // +1, 비용 2
    await tester.tap(find.text('포기'));
    await tester.pump();
    expect(find.text('포기할까요?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('give-up-confirm')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(textOf(tester, 'gold'), '78');
    expect(textOf(tester, 'result'), '무기를 돌려줬어요. 위약금 20골드');
    expect(find.text('포기함'), findsOneWidget);
    expect(find.text('다음 손님'), findsOneWidget);
  });

  testWidgets('오늘 손님 3명을 받으면 마감하기 버튼이 나온다', (tester) async {
    await pumpForge(tester, sessionWith([0]), accept: false);
    expect(textOf(tester, 'customer-count'), '손님 1/3');
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('거절'));
      await tester.pump();
    }
    expect(textOf(tester, 'customer-count'), '손님 3/3');
    expect(find.byKey(const ValueKey('reject')), findsNothing);
    expect(find.text('마감하기'), findsOneWidget);
    expect(find.text('오늘 손님을 다 받았어요'), findsOneWidget);
  });

  testWidgets('골드가 바닥나면 포기 뒤 결과 보기만 남는다', (tester) async {
    await pumpForge(tester, sessionWith([0], gold: 3));
    await hammerAndWait(tester); // +1, 비용 2 → 1골드
    // 다음 시도 비용(2)이 없으니 망치 대신 포기 버튼이 크게 나온다.
    expect(find.text('망치'), findsNothing);
    expect(find.text('골드가 모자라요 · 위약금 1'), findsOneWidget);
    await tester.tap(find.text('포기'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('give-up-confirm')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(textOf(tester, 'gold'), '0');
    expect(find.text('결과 보기'), findsOneWidget);
    expect(find.text('다음 손님'), findsNothing);
  });
}
