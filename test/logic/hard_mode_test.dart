// 하드 모드 제약(17단계) 테스트. 화면 없이 규칙만 확인한다.
//
// 실행 위치: 레포 맨 위 폴더에서 `flutter test test/logic/hard_mode_test.dart`
//
// 확률표(assets/data/enhance_table.json)에서 쓰는 줄:
//   +5 → +6: 성공 55, 유지 20, 하락 20, 파괴 5, 비용 6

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
import 'package:forge_gambler/logic/hammer_timing.dart';
import 'package:forge_gambler/logic/run_state.dart';

Map<String, dynamic> readJson(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

final table = EnhanceTable.fromJson(readJson('assets/data/enhance_table.json'));
final catalog = CharmCatalog.fromJson(
  readJson('assets/data/charms.json'),
  readJson('assets/data/curses.json'),
);

Charm charm(String id) => catalog.byId(id)!;
Curse curse(String id) => catalog.curseById(id)!;

/// 늘 0을 내놓는 난수(성공 구간 맨 앞을 굴린다).
class ZeroRandom implements Random {
  @override
  int nextInt(int max) => 0;
  @override
  bool nextBool() => false;
  @override
  double nextDouble() => 0;
}

Order adventurer({int start = 5, int target = 8}) =>
    Order(kind: CustomerKind.adventurer, startLevel: start, target: target);

/// 제약 [curses]를 받고 첫 주문을 받아 둔 영업 상태.
ForgeSession sessionWith(
  List<String> curses, {
  List<Order>? orders,
  int startGold = 500,
}) {
  final s = ForgeSession(
    EnhanceEngine(table, random: ZeroRandom()),
    startGold: startGold,
    customers: ScriptedCustomers(orders ?? [adventurer()]),
  );
  for (final id in curses) {
    expect(s.addCurse(curse(id)), isTrue, reason: id);
  }
  return s
    ..startDay(1)
    ..acceptOffer();
}

/// 하드 모드 판(상점까지 연결). 골드 [gold].
RunState hardRun({int gold = 1000}) {
  final run = RunState(mode: RunMode.hard)..charmCatalog = catalog;
  run.session = ForgeSession(
    EnhanceEngine(table, seed: 1),
    startGold: gold,
    customers: ScriptedCustomers([adventurer()]),
  )..startDay(1);
  return run;
}

void main() {
  group('데이터', () {
    test('제약 20종: 가벼움 6 · 중간 6 · 무거움 5 · 아주 무거움 3', () {
      expect(catalog.curses, hasLength(20));
      int count(CurseWeight w) =>
          catalog.curses.where((c) => c.weight == w).length;
      expect(count(CurseWeight.light), 6);
      expect(count(CurseWeight.medium), 6);
      expect(count(CurseWeight.heavy), 5);
      expect(count(CurseWeight.severe), 3);
    });

    test('부적 등급과 제약 무게가 짝을 이룬다', () {
      expect(CurseWeight.forRarity(CharmRarity.common), CurseWeight.light);
      expect(CurseWeight.forRarity(CharmRarity.rare), CurseWeight.medium);
      expect(CurseWeight.forRarity(CharmRarity.epic), CurseWeight.heavy);
      expect(CurseWeight.forRarity(CharmRarity.legendary), CurseWeight.severe);
    });
  });

  group('하드 모드 상점', () {
    test('카드마다 등급에 맞는 무게의 제약이 보이고, 같은 날엔 바뀌지 않는다', () {
      final run = hardRun();
      for (final c in run.shopStock()) {
        final offer = run.curseFor(c)!;
        expect(offer.weight, CurseWeight.forRarity(c.rarity), reason: c.id);
        expect(run.curseFor(c), same(offer));
      }
    });

    test('일반 모드는 제약이 없다', () {
      final run = RunState()..charmCatalog = catalog;
      run.session = ForgeSession(EnhanceEngine(table), startGold: 500)
        ..startDay(1);
      expect(run.curseFor(charm('charcoal')), isNull);
      expect(run.buyCharm(charm('charcoal')), BuyResult.bought);
      expect(run.session!.charms.curses, isEmpty);
    });

    test('사면 그 카드의 제약이 붙고, 팔아도 남는다', () {
      final run = hardRun();
      final offer = run.curseFor(charm('charcoal'))!;
      expect(run.buyCharm(charm('charcoal')), BuyResult.bought);
      expect(run.session!.charms.curses, [offer]);
      run.sellCharm(0);
      expect(run.session!.charms.charms, isEmpty);
      expect(run.session!.charms.curses, [offer]);
    });

    test('이미 받은 제약은 다시 나오지 않는다', () {
      final run = hardRun(gold: 5000);
      final commons = run
          .shopStock()
          .where((c) => c.rarity == CharmRarity.common)
          .take(5)
          .toList();
      final got = <String>{};
      for (final c in commons) {
        final offer = run.curseFor(c)!;
        expect(got.contains(offer.id), isFalse);
        expect(run.buyCharm(c), BuyResult.bought);
        got.add(offer.id);
      }
      expect(got, hasLength(5));
    });

    test('그 무게를 다 받았으면 한 단계 가벼운 제약에서 고른다', () {
      final run = hardRun();
      for (final c in catalog.curses.where(
        (c) => c.weight == CurseWeight.medium,
      )) {
        run.session!.addCurse(c);
      }
      final offer = run.curseFor(charm('loan_stamp'))!; // 희귀 부적
      expect(charm('loan_stamp').rarity, CharmRarity.rare);
      expect(offer.weight, CurseWeight.light);
    });

    test('제약을 모두 받았으면 대가 없이 산다', () {
      final run = hardRun();
      for (final c in catalog.curses) {
        run.session!.addCurse(c);
      }
      expect(run.curseFor(charm('charcoal')), isNull);
    });

    test('바가지 상인: 상점 값 +20%', () {
      final s = sessionWith(['gouging_merchant']);
      final shop = CharmShop(catalog: catalog);
      expect(shop.priceOf(charm('charcoal'), s), 36);
      expect(shop.priceOf(charm('phoenix_ash'), s), 180);
    });

    test('깨진 슬롯: 칸 하나가 잠기고, 사려면 칸 두 개가 비어 있어야 한다', () {
      final s = sessionWith(['broken_slot']);
      expect(s.charms.openSlots, 4);
      for (final id in ['charcoal', 'true_anvil', 'cat_paw', 'loan_stamp']) {
        expect(s.addCharm(charm(id)), isTrue);
      }
      expect(s.charms.isFull, isTrue);
    });
  });

  group('제약 효과', () {
    test('비싼 숯값: 망치질 비용 +1', () {
      expect(sessionWith(['pricey_coal']).nextCost, 7);
    });

    test('무딘 정: 퍼펙트 폭 -15%', () {
      final s = sessionWith(['dull_chisel']);
      expect(s.timing.zones.perfect, closeTo(0.051, 1e-9));
    });

    test('미끄러운 손잡이: 빗나감 +20%, 안쪽이 고르게 좁아진다', () {
      final s = sessionWith(['slippery_grip']);
      expect(s.timing.zones.miss, closeTo(0.24, 1e-9));
      expect(s.timing.zones.perfect, closeTo(0.06 * 0.52 / 0.6, 1e-9));
    });

    test('깐깐한 주민·까다로운 모험가: 그 손님 보수만 깎는다', () {
      final s = sessionWith(['picky_villager', 'picky_adventurer']);
      expect(s.payOf(adventurer()), 64); // 80 × 0.8
      final villager = Order(
        kind: CustomerKind.villager,
        startLevel: 0,
        target: 3,
      );
      expect(s.payOf(villager), (villager.pay * 0.85).round());
    });

    test('짠 손님: 팁 -20%', () {
      final s = sessionWith(['stingy_guest']);
      expect(s.tipPerLevelOf(adventurer()), 19); // 24 × 0.8 = 19.2
    });

    test('식은 화덕: 열기 게이지가 실패 1번 더 해야 찬다', () {
      final plain = sessionWith([]);
      final s = sessionWith(['cold_hearth']);
      expect(s.heatMax, plain.heatMax + 1);
    });

    test('성급한 게이지: 왕복 시간이 1/1.15배', () {
      final plain = sessionWith([]);
      final s = sessionWith(['hasty_gauge']);
      expect(
        s.gaugePeriod.inMicroseconds,
        closeTo(plain.gaugePeriod.inMicroseconds / 1.15, 2),
      );
    });

    test('금 간 모루: +4 이상을 노릴 때 파괴 +2%p', () {
      final s = sessionWith(['cracked_anvil']);
      expect(s.nextOdds!.destroy, 9); // 확률표 +5→+6 파괴 7 + 2
      final low = sessionWith(
        ['cracked_anvil'],
        orders: [adventurer(start: 1, target: 3)],
      );
      final plain = sessionWith([], orders: [adventurer(start: 1, target: 3)]);
      expect(low.nextOdds!.destroy, plain.nextOdds!.destroy);
    });

    test('세금 징수관: 하루 정산 때 가진 골드의 10%', () {
      final s = sessionWith(['tax_collector']);
      s.settleDay();
      expect(s.gold, 450);
      expect(s.taxOn(1), 50);
      s.settleDay(); // 같은 날 두 번은 내지 않는다
      expect(s.gold, 450);
    });

    test('무거운 위약금 +30%, 피의 계약은 파괴 때만 2배', () {
      final s = sessionWith(['heavy_fine', 'blood_pact']);
      expect(s.penaltyOf(adventurer()), 52); // 40 × 1.3
      expect(s.destroyPenaltyNow, 104);
      expect(s.giveUpPenalty, 26); // 포기는 위약금 절반(2배 아님)
    });

    test('저주받은 모루: 모든 시도 성공 -3%p', () {
      expect(sessionWith(['cursed_anvil']).nextOdds!.success, 52);
    });

    test('끊긴 흐름: 퍼펙트가 이어져도 연속 보너스가 없다', () {
      final s = sessionWith(['broken_flow']);
      expect(s.timing.comboCap, 0);
      // 대장장이의 혼(상한 없음)이 있어도 끊긴 흐름이 이긴다.
      s.addCharm(charm('smith_soul'));
      expect(s.timing.comboCap, 0);
    });

    test('헐거운 집게: 유지 5%p가 하락으로(24단계 3 → 5)', () {
      expect(
        sessionWith(['loose_tongs']).nextOdds,
        const EnhanceOdds(success: 55, keep: 15, down: 23, destroy: 7),
      );
    });

    test('덜 마른 장작: 매일 첫 시도만 성공 -20%p(24단계 -10 → -20)', () {
      final s = sessionWith(['damp_firewood']);
      expect(s.nextOdds!.success, 35);
      s.hammer(); // 굴림 0 → 성공
      final plain = sessionWith([], orders: [adventurer(start: 6)]);
      expect(s.nextOdds!.success, plain.nextOdds!.success);
    });

    test('가혹한 주문: 보통 손님 목표 +1, +10은 넘지 않는다', () {
      final s = sessionWith(['harsh_order']);
      expect(s.order!.target, 9);
      final top = sessionWith(
        ['harsh_order'],
        orders: [adventurer(start: 5, target: 10)],
      );
      expect(top.order!.target, 10);
    });

    test('적은 손님: 하루 손님 1명 줄고, 2명 아래로는 안 내려간다', () {
      expect(sessionWith(['few_guests']).customersToday, 2);
      expect(sessionWith([]).customersToday, 3);
    });
  });

  group('저장', () {
    test('받은 제약과 카드별 제약이 저장되고 되살아난다', () {
      final run = hardRun();
      final offer = run.curseFor(charm('true_anvil'))!;
      run.buyCharm(charm('true_anvil'));
      final peek = run.curseFor(charm('charcoal'))!;
      final saved = RunSave.encode(run)!;
      final back = RunSave.decode(
        jsonDecode(jsonEncode(saved)) as Map<String, dynamic>,
        table: table,
        catalog: catalog,
      )!;
      expect(back.mode, RunMode.hard);
      expect(back.session!.charms.curses.map((c) => c.id), [offer.id]);
      expect(back.curseFor(charm('charcoal'))!.id, peek.id);
    });
  });

  test('미끄러운 손잡이: 빗나감 구역 계산', () {
    const z = TimingZones.standard;
    final wide = z.withMissScaled(1.2);
    expect(wide.miss, closeTo(0.24, 1e-9));
    expect(
      wide.perfect + 2 * (wide.good + wide.normal) + 2 * wide.miss,
      closeTo(1, 1e-9),
    );
  });
}
