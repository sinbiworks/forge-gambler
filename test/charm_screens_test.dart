// 부적 화면 테스트: 영업 화면 아래 부적 슬롯(9단계), 부적 상점에서 사고팔기(10단계).

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:forge_gambler/logic/charm.dart';
import 'package:forge_gambler/logic/charm_shop.dart';
import 'package:forge_gambler/logic/customer.dart';
import 'package:forge_gambler/logic/enhance_engine.dart';
import 'package:forge_gambler/logic/enhance_table.dart';
import 'package:forge_gambler/logic/forge_session.dart';
import 'package:forge_gambler/logic/run_state.dart';
import 'package:forge_gambler/ui/charm_badge.dart';
import 'package:forge_gambler/ui/charm_sprites.dart';
import 'package:forge_gambler/ui/forge_screen.dart';
import 'package:forge_gambler/ui/screens/shop_screen.dart';
import 'package:material_ui/material_ui.dart';

final catalog = CharmCatalog.fromJson(
  jsonDecode(File('assets/data/charms.json').readAsStringSync())
      as Map<String, dynamic>,
);

ForgeSession newSession() => ForgeSession(
  EnhanceEngine(
    EnhanceTable.fromJson(
      jsonDecode(File('assets/data/enhance_table.json').readAsStringSync())
          as Map<String, dynamic>,
    ),
    seed: 1,
  ),
  customers: ScriptedCustomers([
    const Order(kind: CustomerKind.adventurer, startLevel: 0, target: 6),
  ]),
  charms: CharmLoadout(random: Random(3)),
);

void phoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('영업 화면: 끼운 부적이 슬롯에 보이고, 길게 누르면 설명이 뜬다', (tester) async {
    phoneSize(tester);
    final session = newSession()
      ..addCharm(catalog.byId('cat_paw')!)
      ..addCharm(catalog.byId('gambler_dice')!);
    await tester.pumpWidget(
      MaterialApp(
        home: ForgeScreen(session: session, clock: () => Duration.zero),
      ),
    );
    await tester.tap(find.text('받기'));
    await tester.pump();

    // 끼운 2장은 이름에 맞는 픽셀 그림(10-2단계), 나머지 3칸은 빈칸(+).
    final painted = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.painter)
        .whereType<CharmSpritePainter>()
        .map((p) => p.map)
        .toList();
    expect(painted, contains(CharmSprites.mapFor('cat_paw')));
    expect(painted, contains(CharmSprites.mapFor('gambler_dice')));
    // 그림이 있으면 대신 쓰던 글자는 그리지 않는다.
    expect(find.text('발'), findsNothing);
    expect(find.byType(CharmBadge), findsNWidgets(5));

    // 주사위 눈이 부적 보정 줄에 보인다.
    final hint = tester.widget<Text>(find.byKey(const ValueKey('charm-hint')));
    expect(hint.data, contains('주사위'));

    await tester.longPress(find.byKey(const ValueKey('charm-slot-0')));
    await tester.pump();
    expect(find.textContaining('고양이 발바닥 (일반)'), findsOneWidget);
  });

  testWidgets('부적 상점: 등급 탭에서 골드로 사면 골드가 줄고 내 부적에 들어간다', (tester) async {
    phoneSize(tester);
    final run = RunState()
      ..charmCatalog = catalog
      ..session = newSession();
    await tester.pumpWidget(MaterialApp(home: ShopScreen(run: run)));

    // 처음엔 일반 탭: 일반 5장이 값과 함께 보인다.
    expect(find.text('일반 5'), findsOneWidget);
    expect(find.text('숯 한 줌 · 일반'), findsOneWidget);
    expect(find.text('30골드'), findsNWidgets(5));
    expect(find.text('가진 골드 100'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('buy-charcoal')));
    await tester.pump();
    expect(run.session!.charms.charms, [catalog.byId('charcoal')]);
    expect(find.text('가진 골드 70'), findsOneWidget);
    expect(find.text('숯 한 줌을 샀어요 (-30골드)'), findsOneWidget);
    expect(find.text('보유'), findsOneWidget);

    // 희귀 탭으로 옮겨 산다.
    await tester.tap(find.byKey(const ValueKey('tab-rare')));
    await tester.pump();
    expect(find.text('도박사의 주사위 · 희귀'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('buy-gambler_dice')));
    await tester.pump();
    expect(find.text('가진 골드 10'), findsOneWidget);

    // 남은 10골드로는 에픽(100)을 못 산다. 탭은 4개(일반·희귀·에픽·전설).
    expect(find.byKey(const ValueKey('tab-legendary')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('tab-epic')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('buy-red_moon')));
    await tester.pump();
    expect(find.text('골드가 모자라요'), findsOneWidget);
    expect(run.session!.charms.charms, hasLength(2));
  });

  testWidgets('부적 상점: 칸이 꽉 차면 못 사고, 내 부적을 눌러 절반 값에 팔면 살 수 있다', (tester) async {
    phoneSize(tester);
    final session = newSession();
    for (final id in [
      'charcoal',
      'true_anvil',
      'cat_paw',
      'regular_ledger',
      'cold_bucket',
    ]) {
      session.addCharm(catalog.byId(id)!);
    }
    final run = RunState()
      ..charmCatalog = catalog
      ..session = session;
    await tester.pumpWidget(MaterialApp(home: ShopScreen(run: run)));

    await tester.tap(find.byKey(const ValueKey('tab-rare')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('buy-gambler_dice')));
    await tester.pump();
    expect(find.text(BuyResult.slotsFull.message), findsOneWidget);
    expect(session.charms.has('gambler_dice'), isFalse);

    // 2번째 칸(정 맞은 모루)을 판다.
    await tester.tap(find.byKey(const ValueKey('owned-1')));
    await tester.pumpAndSettle();
    expect(find.text('정 맞은 모루를 팔까요?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('confirm-sell')));
    await tester.pumpAndSettle();
    expect(session.charms.has('true_anvil'), isFalse);
    expect(find.text('가진 골드 115'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('buy-gambler_dice')));
    await tester.pump();
    expect(session.charms.has('gambler_dice'), isTrue);
    expect(session.charms.charms, hasLength(5));
    expect(find.text('가진 골드 55'), findsOneWidget);
  });
}
