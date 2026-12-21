// 무한 모드(18단계) 테스트: 난이도 곡선, 무작위 진열 4장과 새로고침, 꽉 차면 버리고 사기.
//
// 실행 위치: 레포 맨 위 폴더에서 `flutter test test/logic/endless_mode_test.dart`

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
import 'package:forge_gambler/logic/run_plan.dart';
import 'package:forge_gambler/logic/run_state.dart';

Map<String, dynamic> readJson(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

final table = EnhanceTable.fromJson(readJson('assets/data/enhance_table.json'));
final catalog = CharmCatalog.fromJson(
  readJson('assets/data/charms.json'),
  readJson('assets/data/curses.json'),
);

Charm charm(String id) => catalog.byId(id)!;

/// 무한 모드 판. [day]일째, 골드 [gold], 부적 [ids]를 끼운 상태.
RunState endlessRun({
  int day = 1,
  int gold = 1000,
  List<String> ids = const [],
}) {
  final run = RunState(mode: RunMode.endless)
    ..charmCatalog = catalog
    ..day = day;
  final s = ForgeSession(
    EnhanceEngine(table, seed: 1),
    startGold: gold,
    plan: run.plan,
    customers: ScriptedCustomers([
      const Order(kind: CustomerKind.adventurer, startLevel: 0, target: 5),
    ]),
  );
  for (final id in ids) {
    expect(s.addCharm(charm(id)), isTrue, reason: id);
  }
  run.session = s..startDay(day);
  return run;
}

void main() {
  group('난이도 곡선', () {
    test('1~4일째는 5일 판과 같고, 끝이 없다', () {
      final plan = RunPlan.endless;
      expect(plan.days, isNull);
      for (var d = 1; d <= 4; d++) {
        expect(
          plan.dayPlan(d).customers,
          RunPlan.standard.dayPlan(d).customers,
        );
        expect(plan.dayPlan(d).targetUp, 0);
        expect(plan.dayPlan(d).penaltyPercent, 0);
      }
      expect(plan.isLastDay(100), isFalse);
      expect(plan.dayPlan(30).royalOrder, isFalse);
    });

    test('목표는 6일째 +1, 9일째 +2 / 위약금은 5일째부터 하루 10%씩, 최대 200%', () {
      expect(RunPlan.endlessTargetUp(5), 0);
      expect(RunPlan.endlessTargetUp(6), 1);
      expect(RunPlan.endlessTargetUp(8), 1);
      expect(RunPlan.endlessTargetUp(9), 2);
      expect(RunPlan.endlessPenaltyPercent(4), 0);
      expect(RunPlan.endlessPenaltyPercent(5), 10);
      expect(RunPlan.endlessPenaltyPercent(10), 60);
      expect(RunPlan.endlessPenaltyPercent(40), 200);
      expect(RunPlan.endless.dayPlan(9).intro, '손님 목표 +2 · 위약금 +50%');
    });

    test('9일째 손님: 목표 +2, 위약금 +50%(저장했다 되살려도 같다)', () {
      final run = endlessRun(day: 9);
      final offer = run.session!.currentOrder!;
      expect(offer.target, 7);
      expect(offer.penalty, 60); // 모험가 40 × 1.5
      final back = Order.fromSave(offer.toSave());
      expect(back.penalty, 60);
      expect(back.target, 7);
    });

    test('일반 모드 손님은 그대로', () {
      final s = ForgeSession(
        EnhanceEngine(table, seed: 1),
        customers: ScriptedCustomers([
          const Order(kind: CustomerKind.adventurer, startLevel: 0, target: 5),
        ]),
      )..startDay(5);
      expect(s.currentOrder!.target, 5);
      expect(s.currentOrder!.penalty, 40);
    });
  });

  group('무작위 진열', () {
    test('4장, 서로 다르고, 가진 부적과 잠긴 부적은 나오지 않는다', () {
      final run = endlessRun(ids: ['charcoal', 'cat_paw']);
      final stock = run.shopStock();
      expect(stock, hasLength(4));
      expect(stock.map((c) => c.id).toSet(), hasLength(4));
      for (final c in stock) {
        expect(c.startsUnlocked, isTrue, reason: c.id);
        expect(['charcoal', 'cat_paw'], isNot(contains(c.id)));
      }
      // 같은 날 다시 봐도 같다.
      expect(run.shopStock(), stock);
    });

    test('등급 비율: 처음엔 일반 55% 언저리, 10일째부터 전설이 늘어난다', () {
      // 40종을 모두 해금한 것으로 보고 많이 굴려 비율을 잰다.
      const rules = EndlessShopRules();
      final random = Random(7);
      Map<CharmRarity, int> countFor(int day) {
        final counts = {for (final r in CharmRarity.values) r: 0};
        for (var i = 0; i < 4000; i++) {
          final pick = rules.rollStock(
            random,
            unlocked: catalog.charms,
            owned: const [],
            day: day,
          );
          counts[pick.first.rarity] = counts[pick.first.rarity]! + 1;
        }
        return counts;
      }

      final early = countFor(1);
      expect(early[CharmRarity.common]! / 4000, closeTo(0.55, 0.04));
      expect(early[CharmRarity.legendary]! / 4000, closeTo(0.05, 0.02));
      final late = countFor(10);
      expect(late[CharmRarity.legendary]! / 4000, closeTo(0.09, 0.025));
    });

    test('새로고침: 10골드, 같은 날 누를 때마다 +10, 다음 날 다시 10', () {
      final run = endlessRun(gold: 500);
      final before = run.shopStock();
      expect(run.refreshCost, 10);
      expect(run.refreshShop(), BuyResult.bought);
      expect(run.gold, 490);
      expect(run.refreshCost, 20);
      expect(run.refreshShop(), BuyResult.bought);
      expect(run.gold, 470);
      expect(run.shopStock(), hasLength(4));
      // 세 번 다 같은 진열일 가능성은 아주 낮다(시드는 판마다 무작위라 비교만 한다).
      expect(before, hasLength(4));
      run.day = 2;
      run.session!.startDay(2);
      expect(run.refreshCost, 10);
    });

    test('새로고침도 망치질 밑천은 남겨야 한다', () {
      final run = endlessRun(gold: 10); // 내고 나면 0골드
      expect(run.refreshShop(), BuyResult.needReserve);
      expect(run.gold, 10);
    });

    test('일반·하드 모드는 새로고침이 없다', () {
      final run = RunState()..charmCatalog = catalog;
      run.session = ForgeSession(EnhanceEngine(table))..startDay(1);
      expect(run.refreshCost, isNull);
      expect(run.refreshShop(), isNot(BuyResult.bought));
    });
  });

  group('꽉 차면 버리고 사기', () {
    const five = [
      'charcoal',
      'true_anvil',
      'cat_paw',
      'regular_ledger',
      'cold_bucket',
    ];

    test('버릴 칸을 고르면 그 부적이 빠지고 새 부적이 들어간다(골드는 산 값만 나감)', () {
      final run = endlessRun(gold: 1000, ids: five);
      final pick = run.shopStock().first;
      expect(run.canBuy(pick), BuyResult.bought);
      expect(run.buyCharm(pick), BuyResult.slotsFull); // 버릴 칸을 안 고르면
      final price = run.priceOf(pick);
      expect(run.buyCharm(pick, discardIndex: 1), BuyResult.bought);
      final owned = run.session!.charms.charms.map((c) => c.id).toList();
      expect(owned, isNot(contains('true_anvil')));
      expect(owned, contains(pick.id));
      expect(owned, hasLength(5));
      expect(run.gold, 1000 - price);
    });
  });

  test('진열과 새로고침 횟수가 저장되고 되살아난다', () {
    final run = endlessRun(day: 3, gold: 500);
    run.refreshShop();
    final stock = run.shopStock().map((c) => c.id).toList();
    final saved = RunSave.encode(run)!;
    final back = RunSave.decode(
      jsonDecode(jsonEncode(saved)) as Map<String, dynamic>,
      table: table,
      catalog: catalog,
    )!;
    expect(back.mode, RunMode.endless);
    expect(back.shopStock().map((c) => c.id).toList(), stock);
    expect(back.refreshCost, 20);
  });
}
