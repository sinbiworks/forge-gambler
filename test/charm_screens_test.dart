// 부적 화면 테스트: 영업 화면 아래 부적 슬롯(9단계), 부적 상점에서 사고팔기(10단계),
// 떠돌이 상인의 부적 강화(11단계).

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
import 'package:forge_gambler/ui/curse_badge.dart';
import 'package:forge_gambler/ui/forge_screen.dart';
import 'package:forge_gambler/ui/screens/merchant_screen.dart';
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

  testWidgets('하드 모드 상점: 카드에 대가가 보이고, 사면 받은 제약 줄에 들어간다', (tester) async {
    phoneSize(tester);
    final hardCatalog = CharmCatalog.fromJson(
      jsonDecode(File('assets/data/charms.json').readAsStringSync())
          as Map<String, dynamic>,
      jsonDecode(File('assets/data/curses.json').readAsStringSync())
          as Map<String, dynamic>,
    );
    final run = RunState(mode: RunMode.hard)
      ..charmCatalog = hardCatalog
      ..session = newSession();
    await tester.pumpWidget(MaterialApp(home: ShopScreen(run: run)));

    final offer = run.curseFor(hardCatalog.byId('charcoal')!)!;
    expect(find.byKey(const ValueKey('curse-charcoal')), findsOneWidget);
    // 같은 무게 제약이 6종뿐이라 다른 카드에도 같은 대가가 보일 수 있다.
    expect(find.textContaining('대가: ${offer.name} ('), findsWidgets);
    expect(find.byKey(const ValueKey('curse-strip')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('buy-charcoal')));
    await tester.pump();
    expect(run.session!.charms.curses, [offer]);
    expect(find.byKey(const ValueKey('curse-strip')), findsOneWidget);
    // 산 카드는 '보유'가 되고 대가 줄은 사라진다. 받은 제약은 다른 카드에 다시 나오지 않는다.
    expect(find.byKey(const ValueKey('curse-charcoal')), findsNothing);
    expect(find.textContaining('대가: ${offer.name} ('), findsNothing);

    // 받은 제약 줄을 누르면 내용이 뜬다.
    await tester.ensureVisible(find.byKey(const ValueKey('curse-strip')));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CurseMark).first);
    await tester.pumpAndSettle();
    expect(find.text('받은 제약 1개'), findsOneWidget);
    expect(find.textContaining(offer.text), findsWidgets);
  });

  testWidgets('무한 모드 상점: 4장 진열, 새로고침, 꽉 차면 버릴 부적을 고른다', (tester) async {
    phoneSize(tester);
    final session = newSession()..changeGold(900);
    for (final id in [
      'charcoal',
      'true_anvil',
      'cat_paw',
      'regular_ledger',
      'cold_bucket',
    ]) {
      session.addCharm(catalog.byId(id)!);
    }
    final run = RunState(mode: RunMode.endless)
      ..charmCatalog = catalog
      ..session = session;
    await tester.pumpWidget(MaterialApp(home: ShopScreen(run: run)));

    // 탭 대신 새로고침 버튼, 카드 4장.
    expect(find.byKey(const ValueKey('tab-common')), findsNothing);
    expect(find.text('새로고침 (10골드)'), findsOneWidget);
    final stock = run.shopStock();
    expect(stock, hasLength(4));
    for (final c in stock) {
      expect(find.byKey(ValueKey('offer-${c.id}')), findsOneWidget);
    }

    await tester.tap(find.byKey(const ValueKey('shop-refresh')));
    await tester.pump();
    expect(find.text('새로고침 (20골드)'), findsOneWidget);
    expect(run.gold, 990);

    // 칸이 꽉 찬 채로 사면 버릴 부적을 고르는 창이 뜬다.
    final pick = run.shopStock().first;
    await tester.ensureVisible(find.byKey(ValueKey('buy-${pick.id}')));
    await tester.tap(find.byKey(ValueKey('buy-${pick.id}')));
    // 전설 부적 그림은 반짝여서 pumpAndSettle이 끝나지 않는다. 창이 열릴 만큼만 돌린다.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('discard-pick')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('discard-0')));
    // 전설 부적 그림은 반짝여서 pumpAndSettle이 끝나지 않는다. 창이 열릴 만큼만 돌린다.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(session.charms.has('charcoal'), isFalse);
    expect(session.charms.has(pick.id), isTrue);
    expect(find.textContaining('숯 한 줌을 버렸어요'), findsOneWidget);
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

  testWidgets('떠돌이 상인: 가진 부적을 강화하면 금빛 + 표시가 붙고 상인은 떠난다', (tester) async {
    phoneSize(tester);
    // 전설 부적의 반짝임을 멈춰야 pumpAndSettle이 끝난다.
    CharmBadge.shimmer = false;
    addTearDown(() => CharmBadge.shimmer = true);
    final run = RunState()
      ..charmCatalog = catalog
      ..session = newSession()
      ..day = 3;
    run.session!
      ..addCharm(catalog.byId('oiled_whetstone')!)
      ..addCharm(catalog.byId('thick_gloves')!);
    await tester.pumpWidget(MaterialApp(home: MerchantScreen(run: run)));
    await tester.pumpAndSettle();

    // 두 선택지가 보인다. 수치 없는 굵은 장갑은 강화 버튼이 꺼져 있다.
    expect(find.text('1. 전설 부적 받기'), findsOneWidget);
    expect(find.text('2. 부적 강화'), findsOneWidget);
    expect(find.text('→ 주문마다 첫 망치질 성공 +8%p'), findsOneWidget);
    expect(find.text('수치가 없는 부적이라 강화할 수 없어요'), findsOneWidget);
    final gloves = tester.widget<TextButton>(
      find.byKey(const ValueKey('empower-1')),
    );
    expect(gloves.onPressed, isNull);
    expect(find.byKey(const ValueKey('charm-empowered-mark')), findsNothing);

    // 강화 → 확인 창에서 '그만두기'를 누르면 아무 일도 없다.
    await tester.ensureVisible(find.byKey(const ValueKey('empower-0')));
    await tester.tap(find.byKey(const ValueKey('empower-0')));
    await tester.pumpAndSettle();
    expect(find.text('기름 먹인 숫돌을 강화할까요?'), findsOneWidget);
    await tester.tap(find.text('그만두기'));
    await tester.pumpAndSettle();
    expect(run.session!.charms.charms.first.empowered, isFalse);
    expect(run.merchantHere, isTrue);

    // 다시 눌러 '강화하기'.
    await tester.ensureVisible(find.byKey(const ValueKey('empower-0')));
    await tester.tap(find.byKey(const ValueKey('empower-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('empower-confirm')));
    await tester.pumpAndSettle();

    final owned = run.session!.charms.charms.first;
    expect(owned.empowered, isTrue);
    expect(owned.text, '주문마다 첫 망치질 성공 +8%p');
    expect(run.reputation, RunState.startReputation, reason: '강화는 공짜');
    expect(run.merchantHere, isFalse);
    expect(find.text('기름 먹인 숫돌을 강화했어요 (효과 1.5배)'), findsOneWidget);
    // 상인이 떠나면 선택지는 사라진다.
    expect(find.text('2. 부적 강화'), findsNothing);

    // 강화한 부적 칸에는 금빛 + 표시가 붙는다.
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: CharmBadge(charm: owned, size: 52)),
      ),
    );
    expect(find.byKey(const ValueKey('charm-empowered-mark')), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp(r'^기름 먹인 숫돌 \(일반, 강화\)')),
      findsOneWidget,
    );
  });
}
