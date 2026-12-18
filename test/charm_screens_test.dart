// 부적 화면 테스트(9단계): 영업 화면 아래 부적 슬롯, 부적 상점에서 부적 받기.

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:forge_gambler/logic/charm.dart';
import 'package:forge_gambler/logic/customer.dart';
import 'package:forge_gambler/logic/enhance_engine.dart';
import 'package:forge_gambler/logic/enhance_table.dart';
import 'package:forge_gambler/logic/forge_session.dart';
import 'package:forge_gambler/logic/run_state.dart';
import 'package:forge_gambler/ui/charm_badge.dart';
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

    // 끼운 2장은 글자, 나머지 3칸은 빈칸(+).
    expect(find.text('발'), findsOneWidget);
    expect(find.text('주'), findsOneWidget);
    expect(find.byType(CharmBadge), findsNWidgets(5));

    // 주사위 눈이 부적 보정 줄에 보인다.
    final hint = tester.widget<Text>(find.byKey(const ValueKey('charm-hint')));
    expect(hint.data, contains('주사위'));

    await tester.longPress(find.byKey(const ValueKey('charm-slot-0')));
    await tester.pump();
    expect(find.textContaining('고양이 발바닥 (일반)'), findsOneWidget);
  });

  testWidgets('부적 상점: 3장 중 1장을 받으면 내 부적에 들어가고 오늘은 더 못 받는다', (tester) async {
    phoneSize(tester);
    final run = RunState()
      ..charmCatalog = catalog
      ..shopRandom = Random(5)
      ..session = newSession();
    await tester.pumpWidget(MaterialApp(home: ShopScreen(run: run)));

    final offers = run.shopOffers();
    expect(offers, hasLength(3));
    for (final c in offers) {
      expect(find.text('${c.name} · ${c.rarity.label}'), findsOneWidget);
    }

    final first = offers.first;
    await tester.tap(find.byKey(ValueKey('pick-${first.id}')));
    await tester.pump();

    expect(run.session!.charms.charms, [first]);
    expect(run.canPickCharm, isFalse);
    expect(find.text('오늘 부적을 받았어요. 내일 또 와요!'), findsOneWidget);

    // 한 번 더 눌러도 늘지 않는다.
    await tester.tap(find.byKey(ValueKey('pick-${offers[1].id}')));
    await tester.pump();
    expect(run.session!.charms.charms, hasLength(1));
  });

  testWidgets('부적 상점: 칸이 다 차 있으면 뺄 부적을 골라 바꾼다', (tester) async {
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
      ..shopRandom = Random(5)
      ..session = session;
    await tester.pumpWidget(MaterialApp(home: ShopScreen(run: run)));

    final pick = run.shopOffers().first;
    await tester.tap(find.byKey(ValueKey('pick-${pick.id}')));
    await tester.pumpAndSettle();
    expect(find.text('${pick.name} 대신 뺄 부적'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('replace-1'))); // 정 맞은 모루
    await tester.pumpAndSettle();
    expect(session.charms.has('true_anvil'), isFalse);
    expect(session.charms.has(pick.id), isTrue);
    expect(session.charms.charms, hasLength(5));
  });
}
