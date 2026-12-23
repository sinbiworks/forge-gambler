// 도감 화면 테스트(21단계).
//
// 실행 위치: 레포 맨 위 폴더에서 `flutter test test/codex_screen_test.dart`

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge_gambler/logic/customer.dart';
import 'package:forge_gambler/logic/forge_session.dart';
import 'package:forge_gambler/logic/run_state.dart';
import 'package:forge_gambler/logic/weapon.dart';
import 'package:forge_gambler/meta/codex.dart';
import 'package:forge_gambler/save/auto_save.dart';
import 'package:forge_gambler/ui/charm_badge.dart';
import 'package:forge_gambler/ui/screens/codex_screen.dart';
import 'package:forge_gambler/ui/screens/result_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'fame_shop_test.dart' show waitFor;
import 'logic/codex_test.dart' show rec;
import 'navigation_test.dart' show textOf;
import 'widget_test.dart' show sessionWith;

Future<void> pumpCodex(
  WidgetTester tester, {
  CodexTab tab = CodexTab.weapons,
}) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: CodexScreen(initialTab: tab)));
  await tester.pump();
}

void main() {
  setUp(rootBundle.clear);
  setUp(() => AutoSave.instance.resetForTest());
  setUp(() => CharmBadge.shimmer = false);

  testWidgets('빈 도감은 모든 칸이 ???, 납품하면 이름과 단계가 보인다', (tester) async {
    await pumpCodex(tester);
    expect(find.text('???'), findsNWidgets(WeaponKind.values.length));

    AutoSave.instance.profile.codex.record(
      records: [
        rec(CustomerKind.knight, WeaponKind.axe, OrderOutcome.delivered, 10),
      ],
    );
    await pumpCodex(tester);
    expect(find.text('★ 전설의 도끼'), findsOneWidget);
    expect(find.textContaining('전설 1/5'), findsOneWidget);
  });

  testWidgets('부적 탭: 가져 본 부적만 그림, 누르면 설명', (tester) async {
    AutoSave.instance.profile.codex.record(
      records: const [],
      charmIds: ['cat_paw'],
    );
    await pumpCodex(tester, tab: CodexTab.charms);
    await waitFor(tester, find.byKey(const ValueKey('codex-charm-cat_paw')));
    expect(find.byType(CharmBadge), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('codex-charm-cat_paw')));
    await tester.pump();
    expect(find.byKey(const ValueKey('codex-detail')), findsOneWidget);
    expect(find.textContaining('부적 1/40'), findsOneWidget);
  });

  testWidgets('사건·손님 탭이 열린다', (tester) async {
    await pumpCodex(tester, tab: CodexTab.events);
    await waitFor(
      tester,
      find.byKey(const ValueKey('codex-event-quiet_morning')),
    );
    await tester.tap(find.byKey(const ValueKey('codex-tab-customers')));
    await tester.pump();
    expect(find.byKey(const ValueKey('codex-customer-royal')), findsOneWidget);
  });

  testWidgets('결과 화면: 판이 끝나면 도감에 기록되고 새 기록 줄이 보인다', (tester) async {
    final s = sessionWith([0], target: 1)..startDay(1);
    s.acceptOffer();
    s.hammer();
    s.deliver();
    final run = RunState(session: s);
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: ResultScreen(args: ResultArgs(success: true, run: run)),
      ),
    );
    await tester.pump();
    final codex = AutoSave.instance.profile.codex;
    expect(codex.bestDelivered(WeaponKind.sword), 1);
    expect(codex.hasMet(CustomerKind.adventurer), isTrue);
    expect(textOf(tester, 'result-codex'), startsWith('도감 새 기록'));
    expect(CodexRules.legendBonus, greaterThan(0));
  });
}
