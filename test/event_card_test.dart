// 아침 사건 카드 화면(20단계) 테스트: 영업 화면 위에 카드가 뜨고, 고르면 닫힌다.
//
// 실행 위치: 레포 맨 위 폴더에서 `flutter test test/event_card_test.dart`

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forge_gambler/logic/charm.dart';
import 'package:forge_gambler/logic/customer.dart';
import 'package:forge_gambler/logic/day_event.dart';
import 'package:forge_gambler/logic/enhance_engine.dart';
import 'package:forge_gambler/logic/enhance_table.dart';
import 'package:forge_gambler/logic/forge_session.dart';
import 'package:forge_gambler/logic/run_state.dart';
import 'package:forge_gambler/ui/forge_screen.dart';
import 'package:material_ui/material_ui.dart';

Map<String, dynamic> readJson(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

final full = CharmCatalog.fromJson(
  readJson('assets/data/charms.json'),
  readJson('assets/data/curses.json'),
  readJson('assets/data/events.json'),
);

/// 2일째, 사건 [id]만 나오는 판을 영업 화면으로 띄운다.
Future<RunState> pumpWithEvent(WidgetTester tester, String id) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);
  final catalog = CharmCatalog(
    charms: full.charms,
    slots: full.slots,
    curses: full.curses,
    events: EventCatalog([full.events.byId(id)!]),
  );
  final run = RunState()
    ..charmCatalog = catalog
    ..day = 2;
  run.session = ForgeSession(
    EnhanceEngine(
      EnhanceTable.fromJson(readJson('assets/data/enhance_table.json')),
    ),
    startGold: 200,
    customers: ScriptedCustomers([
      for (var i = 0; i < 5; i++)
        Order(kind: CustomerKind.villager, startLevel: 0, target: 3),
    ]),
    charms: CharmLoadout(slots: catalog.slots),
    plan: run.plan,
  );
  await tester.pumpWidget(
    MaterialApp(
      home: ForgeScreen(run: run, clock: () => Duration.zero),
    ),
  );
  await tester.pump();
  return run;
}

String textOf(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(ValueKey(key))).data!;

void main() {
  testWidgets('고르는 사건: 카드가 영업을 막고, 하나를 고르면 닫히고 골드가 줄어든다', (tester) async {
    final run = await pumpWithEvent(tester, 'tax_collector');
    expect(find.byKey(const ValueKey('event-card')), findsOneWidget);
    expect(textOf(tester, 'event-name'), '세금 징수관');
    // 고르는 사건에는 [영업 시작]이 없고 선택지 두 개만 있다.
    expect(find.byKey(const ValueKey('event-close')), findsNothing);
    expect(find.byKey(const ValueKey('event-option-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('event-option-1')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('event-option-0'))); // 세금 내기
    await tester.pump();
    expect(find.byKey(const ValueKey('event-card')), findsNothing);
    expect(run.gold, 180);
    expect(textOf(tester, 'gold'), '180');

    // [오늘의 사건] 줄을 누르면 카드를 다시 볼 수 있고, 고른 것이 적혀 있다.
    await tester.tap(find.byKey(const ValueKey('event-today')));
    await tester.pump();
    expect(find.byKey(const ValueKey('event-chosen')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('event-close')));
    await tester.pump();
    expect(find.byKey(const ValueKey('event-card')), findsNothing);
  });

  testWidgets('장터 날: [영업 시작]으로 닫으면 손님이 1명 더 온다', (tester) async {
    await pumpWithEvent(tester, 'market_day');
    expect(textOf(tester, 'event-name'), '장터 날');
    await tester.tap(find.byKey(const ValueKey('event-close')));
    await tester.pump();
    expect(find.byKey(const ValueKey('event-card')), findsNothing);
    expect(textOf(tester, 'customer-count'), '손님 1/4');
  });
}
