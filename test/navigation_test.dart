import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge_gambler/save/auto_save.dart';
import 'package:forge_gambler/app.dart';
import 'package:forge_gambler/logic/run_state.dart';
import 'package:forge_gambler/ui/forge_screen.dart';
import 'package:forge_gambler/ui/screens/day_summary_screen.dart';
import 'package:forge_gambler/ui/screens/home_screen.dart';
import 'package:forge_gambler/ui/screens/result_screen.dart';
import 'package:forge_gambler/ui/title_screen.dart';
import 'package:material_ui/material_ui.dart';

/// 화면 이동(동선) 테스트. 모든 화면이 버튼으로 이어져 있는지 확인한다.

/// 갤럭시 S25+와 비슷한 세로 화면으로 앱을 띄운다.
Future<void> startApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const ForgeGamblerApp());
  await tester.pump(const Duration(milliseconds: 100));
}

/// 화면 전환 애니메이션과 확률표 읽기가 끝날 때까지 1초쯤 기다린다.
/// 타이틀 배경 애니메이션이 계속 돌아서 pumpAndSettle은 쓰지 않는다.
Future<void> wait(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> tapText(WidgetTester tester, String text) async {
  // 상점처럼 내용이 긴 화면은 버튼이 아래로 밀려 있으니, 먼저 보이게 스크롤한다.
  await tester.ensureVisible(find.text(text).last);
  await tester.pump();
  await tester.tap(find.text(text).last);
  await wait(tester);
}

/// 영업 화면은 확률표 파일을 읽은 뒤에 그려진다. 파일 읽기는 테스트의 가짜 시계로는
/// 흐르지 않을 때가 있어, 진짜 시간을 조금씩 흘려 보내며 첫 손님의 [받기] 버튼이
/// 보일 때까지 기다린다.
Future<void> waitForForge(WidgetTester tester) async {
  for (var i = 0; i < 100 && find.text('받기').evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
  await dismissEvent(tester);
}

/// 아침 사건 카드(20단계)가 떠 있으면 닫는다. 고르는 사건이면 골드가 바뀌지 않는
/// 마지막 선택지(버티기·그냥 두기)를 고르고, 평판은 [rejectRest]처럼 채워 둔다.
Future<void> dismissEvent(WidgetTester tester) async {
  if (find.byKey(const ValueKey('event-card')).evaluate().isEmpty) return;
  final run = tester.widget<ForgeScreen>(onTop(ForgeScreen)).run!;
  final event = run.eventToday!;
  if (run.eventNeedsChoice) {
    run.reputation = RunState.startReputation;
    await tester.tap(
      find.byKey(ValueKey('event-option-${event.options.length - 1}')),
    );
    await tester.pump();
    run.reputation = RunState.startReputation;
  } else {
    await tester.tap(find.byKey(const ValueKey('event-close')));
    await tester.pump();
  }
  expect(find.byKey(const ValueKey('event-card')), findsNothing);
}

/// 오늘 남은 손님을 모두 거절해 하루 손님 3명을 채운다(거절도 한 명으로 센다).
/// [keepHearts]면 거절하기 전에 평판 하트를 채워, 거절로 폐업하지 않게 한다(13단계).
Future<void> rejectRest(WidgetTester tester, {bool keepHearts = true}) async {
  for (var i = 0; i < 5 && find.text('거절').evaluate().isNotEmpty; i++) {
    if (keepHearts) {
      tester.widget<ForgeScreen>(onTop(ForgeScreen)).run!.reputation =
          RunState.startReputation;
    }
    await tester.tap(find.text('거절'));
    await tester.pump();
  }
}

/// 지금 맨 위에 보이는(가려지지 않은) 화면 종류를 찾는다.
Finder onTop(Type type) => find.byType(type, skipOffstage: true);

String textOf(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(ValueKey(key))).data!;

void main() {
  // 앞 테스트에서 읽어 둔 확률표(캐시)를 지운다. 캐시된 읽기 작업은 앞 테스트의
  // 가짜 시계에 묶여 있어서, 다음 테스트에서 기다리면 끝나지 않는다.
  setUp(rootBundle.clear);
  // 자동 저장(14단계)은 앱 하나에 하나라, 앞 테스트가 남긴 저장된 판을 지운다.
  setUp(() => AutoSave.instance.resetForTest());

  testWidgets('타이틀의 시작하기를 누르면 홈이 열리고, 타이틀로를 누르면 돌아온다', (tester) async {
    await startApp(tester);
    await tapText(tester, '시작하기');
    expect(onTop(HomeScreen), findsOneWidget);

    await tapText(tester, '타이틀로');
    expect(onTop(HomeScreen), findsNothing);
    expect(onTop(TitleScreen), findsOneWidget);
  });

  testWidgets('홈의 메뉴 화면들은 각자 홈 버튼으로 홈에 돌아온다', (tester) async {
    await startApp(tester);
    await tapText(tester, '시작하기');

    // 메뉴 이름과, 열린 화면의 제목
    const menus = {
      '명성·치장 상점': '명성 상점',
      '도감': '도감',
      '기록': '기록',
      '설정': '설정',
      '영업 시작': '모드 선택',
    };
    for (final entry in menus.entries) {
      await tapText(tester, entry.key);
      expect(
        onTop(HomeScreen),
        findsNothing,
        reason: '${entry.key} 화면이 열려야 해요',
      );
      expect(find.text(entry.value), findsWidgets);

      await tapText(tester, '홈');
      expect(onTop(HomeScreen), findsOneWidget, reason: '${entry.key}에서 홈으로');
    }
  });

  testWidgets('5일 영업 끝에 왕실 주문을 포기하면 결과 화면에서 실패를 보고 홈으로 돌아온다', (tester) async {
    await startApp(tester);
    await tapText(tester, '시작하기');
    await tapText(tester, '영업 시작');
    await tapText(tester, '일반 모드');
    await waitForForge(tester);
    expect(onTop(ForgeScreen), findsOneWidget);

    // 1일째: 첫 손님 주문을 받아 망치를 한 번 두드려 골드를 쓴 뒤,
    // 목표에 닿았으면 납품하고 아니면 포기해서 주문을 끝낸다.
    await tester.tap(find.text('받기'));
    await tester.pump();
    await tester.tap(find.text('망치'));
    await wait(tester);
    if (find.text('납품').evaluate().isNotEmpty) {
      await tapText(tester, '납품');
    } else {
      await tapText(tester, '포기');
      expect(find.text('포기할까요?'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('give-up-confirm')));
      await wait(tester);
    }
    final goldAfterOrder = textOf(tester, 'gold');
    expect(goldAfterOrder, isNot('100'));
    // 거절만 하면 임대료(19단계)를 못 내 쫓겨나니, 동선을 보려고 골드를 넉넉히 넣어 둔다.
    final navRun = tester.widget<ForgeScreen>(onTop(ForgeScreen)).run!;
    navRun.session!.changeGold(1000);
    var expectedGold = int.parse(goldAfterOrder) + 1000;
    expect(textOf(tester, 'rent-today'), '오늘 밤 임대료 40골드');
    // 손님을 다 받기 전에는 마감이 잠겨 있다.
    await tapText(tester, '마감');
    expect(onTop(ForgeScreen), findsOneWidget);
    await tapText(tester, '다음 손님');

    for (var day = 1; day <= 5; day++) {
      await dismissEvent(tester);
      expect(textOf(tester, 'day'), '$day/5일');
      await rejectRest(tester);
      if (day == 5) {
        // 5일째는 손님 2명 뒤에 왕실 주문. 왕실 주문은 거절할 수 없다.
        // (장터 날이면 손님이 1명 더 온다.)
        final total = navRun.session!.totalCustomersToday;
        expect(textOf(tester, 'customer-count'), '손님 $total/$total');
        expect(textOf(tester, 'customer-name'), '왕실 주문');
        expect(find.byKey(const ValueKey('royal-no-reject')), findsOneWidget);
        expect(find.byKey(const ValueKey('royal-rule')), findsOneWidget);
        await tester.tap(find.text('받기'));
        await tester.pump();
        await tapText(tester, '포기');
        await tester.tap(find.byKey(const ValueKey('give-up-confirm')));
        await wait(tester);
      } else {
        final total = navRun.session!.totalCustomersToday;
        expect(textOf(tester, 'customer-count'), '손님 $total/$total');
      }
      await tapText(tester, '마감');
      expect(onTop(DaySummaryScreen), findsOneWidget);
      expect(find.text('$day/5일 마감'), findsOneWidget);
      // 골드는 날을 넘겨도 이어지고, 마감마다 임대료를 낸다
      // (5일째는 왕실 주문 포기 위약금도 냈다).
      if (day < 5) {
        expectedGold -= navRun.plan.dayPlan(day).rent;
        expect(textOf(tester, 'summary-gold'), '가진 골드 $expectedGold');
        expect(
          textOf(tester, 'rent-tomorrow'),
          '내일 밤 임대료 ${navRun.plan.dayPlan(day + 1).rent}골드',
        );
      }

      if (day == 2) {
        // 2일째는 부적 상점에 들렀다가 다음 날로 간다.
        await tapText(tester, '부적 상점');
        expect(find.text('부적 상점'), findsWidgets);
        await tapText(tester, '다음 날 영업');
      } else if (day == 3) {
        // 3일째 마감 뒤에는 떠돌이 상인이 온다. 만나 보고 그냥 다음 날로 간다.
        expect(find.byKey(const ValueKey('merchant-arrived')), findsOneWidget);
        await tapText(tester, '떠돌이 상인 만나기');
        expect(find.text('떠돌이 상인'), findsWidgets);
        await tapText(tester, '다음 날 영업');
      } else if (day < 5) {
        await tapText(tester, '다음 날 영업');
      }
      if (day < 5) expect(onTop(ForgeScreen), findsOneWidget);
    }

    await tapText(tester, '결과 보기');
    expect(onTop(ResultScreen), findsOneWidget);
    expect(textOf(tester, 'result-title'), '실패…');
    expect(textOf(tester, 'result-reason'), '왕실 주문을 끝내지 못했어요');

    await tapText(tester, '홈으로');
    expect(onTop(HomeScreen), findsOneWidget);

    // 홈 아래에는 타이틀만 남아 있다: 타이틀로를 누르면 바로 타이틀.
    await tapText(tester, '타이틀로');
    expect(onTop(TitleScreen), findsOneWidget);
  });

  testWidgets('거절로 평판 하트를 다 잃으면 폐업: 결과 화면에 실패와 까닭이 나온다', (tester) async {
    await startApp(tester);
    await tapText(tester, '시작하기');
    await tapText(tester, '영업 시작');
    await tapText(tester, '일반 모드');
    await waitForForge(tester);

    // 하루 첫 거절은 공짜, 두 번째부터 하트 -1. 하트를 1개로 해 두고 두 번 거절한다.
    final run = tester.widget<ForgeScreen>(onTop(ForgeScreen)).run!;
    run.reputation = 1;
    await tester.pump();
    expect(find.text('공짜 1번 남음'), findsOneWidget);
    await tester.tap(find.text('거절'));
    await tester.pump();
    expect(find.text('평판 ♥ -1'), findsOneWidget);
    await tester.tap(find.text('거절'));
    await tester.pump();
    expect(textOf(tester, 'hearts'), '♡♡♡');
    expect(find.byKey(const ValueKey('closed-result')), findsOneWidget);

    await tapText(tester, '결과 보기');
    expect(onTop(ResultScreen), findsOneWidget);
    expect(textOf(tester, 'result-title'), '실패…');
    expect(textOf(tester, 'result-reason'), RunState.closedReason);
    await tapText(tester, '홈으로');
    expect(onTop(HomeScreen), findsOneWidget);
  });

  testWidgets('임대료를 못 내면 하루 정산에서 쫓겨나고, 결과 화면에 실패와 까닭이 나온다', (tester) async {
    await startApp(tester);
    await tapText(tester, '시작하기');
    await tapText(tester, '영업 시작');
    await tapText(tester, '일반 모드');
    await waitForForge(tester);

    // 골드를 20으로 줄여 둔다(1일째 임대료 40골드를 못 낸다).
    final run = tester.widget<ForgeScreen>(onTop(ForgeScreen)).run!;
    run.session!.changeGold(20 - run.gold);
    await rejectRest(tester);
    await tapText(tester, '마감');
    expect(onTop(DaySummaryScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('evicted')), findsOneWidget);
    expect(textOf(tester, 'day-rent-unpaid'), '40 못 냄');
    // 다음 날로는 갈 수 없고, 결과 보기만 남는다.
    expect(find.text('다음 날 영업'), findsNothing);
    expect(find.text('부적 상점'), findsNothing);

    await tapText(tester, '결과 보기');
    expect(onTop(ResultScreen), findsOneWidget);
    expect(textOf(tester, 'result-title'), '실패…');
    expect(textOf(tester, 'result-reason'), contains('임대료 40골드'));
  });

  testWidgets('영업 중 홈을 누르면 한 번 묻고, 홈으로 가기를 누르면 홈으로 간다', (tester) async {
    await startApp(tester);
    await tapText(tester, '시작하기');
    await tapText(tester, '영업 시작');
    await tapText(tester, '일반 모드');
    await waitForForge(tester);

    await tapText(tester, '홈');
    expect(find.text('홈으로 갈까요?'), findsOneWidget);

    // 계속하기: 영업 화면에 그대로 남는다.
    await tapText(tester, '계속하기');
    expect(find.text('홈으로 갈까요?'), findsNothing);
    expect(onTop(ForgeScreen), findsOneWidget);

    await tapText(tester, '홈');
    await tapText(tester, '홈으로 가기');
    expect(onTop(HomeScreen), findsOneWidget);
    expect(find.byType(ForgeScreen), findsNothing);
  });

  testWidgets('영업 중 홈으로 가도 판이 저장되어, 홈의 이어하기로 그 자리에 돌아온다', (tester) async {
    await startApp(tester);
    await tapText(tester, '시작하기');
    expect(find.byKey(const ValueKey('menu-continue')), findsNothing);
    await tapText(tester, '영업 시작');
    await tapText(tester, '일반 모드');
    await waitForForge(tester);

    // 주문을 받아 한 번 두드려 골드를 바꿔 둔다.
    await tester.tap(find.text('받기'));
    await tester.pump();
    await tester.tap(find.text('망치'));
    await wait(tester);
    final gold = textOf(tester, 'gold');
    final hearts = textOf(tester, 'hearts');

    await tapText(tester, '홈');
    expect(find.text('지금 판은 저장돼요.\n홈의 [이어하기]로 다시 이어 할 수 있어요.'), findsOneWidget);
    await tapText(tester, '홈으로 가기');
    expect(onTop(HomeScreen), findsOneWidget);
    expect(find.text('일반 모드 · 1/5일'), findsOneWidget);

    // 이어하기: 확률표·부적 목록을 읽은 뒤 영업 화면이 같은 골드로 열린다.
    await tester.tap(find.text('이어하기'));
    for (
      var i = 0;
      i < 100 && find.byType(ForgeScreen).evaluate().isEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    await wait(tester);
    expect(onTop(ForgeScreen), findsOneWidget);
    expect(textOf(tester, 'gold'), gold);
    expect(textOf(tester, 'hearts'), hearts);
    expect(textOf(tester, 'day'), '1/5일');

    // 저장된 판이 있을 때 새 판을 시작하면 한 번 묻는다.
    await tapText(tester, '홈');
    await tapText(tester, '홈으로 가기');
    await tapText(tester, '영업 시작');
    await tapText(tester, '일반 모드');
    expect(find.text('새 판을 시작할까요?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('new-run-confirm')));
    await wait(tester);
    await waitForForge(tester);
    expect(onTop(ForgeScreen), findsOneWidget);
    expect(textOf(tester, 'gold'), '100');
  });

  testWidgets('판이 끝나 결과 화면이 열리면 저장된 판이 지워진다', (tester) async {
    await startApp(tester);
    await tapText(tester, '시작하기');
    await tapText(tester, '영업 시작');
    await tapText(tester, '일반 모드');
    await waitForForge(tester);
    final run = tester.widget<ForgeScreen>(onTop(ForgeScreen)).run!;
    run.reputation = 1;
    await tester.tap(find.text('거절'));
    await tester.pump();
    await tester.tap(find.text('거절'));
    await tester.pump();
    await wait(tester);
    expect(AutoSave.instance.savedRun.value, isNotNull);
    await tapText(tester, '결과 보기');
    await wait(tester);
    expect(AutoSave.instance.savedRun.value, isNull);
    await tapText(tester, '홈으로');
    expect(find.byKey(const ValueKey('menu-continue')), findsNothing);
  });

  testWidgets('하드·무한 모드가 열려 있다', (tester) async {
    await startApp(tester);
    await tapText(tester, '시작하기');
    await tapText(tester, '영업 시작');

    // 하드 모드(17단계)와 무한 모드(18단계)를 열었다.
    expect(find.textContaining('단계에서 열려요'), findsNothing);
    expect(find.text('5일 영업 · 부적마다 대가가 붙어요'), findsOneWidget);
    expect(find.text('끝없이 · 날마다 손님이 까다로워져요'), findsOneWidget);
    await tapText(tester, '무한 모드');
    expect(find.byType(ForgeScreen), findsOneWidget);
  });
}
