// 부적 카드 15장 테스트(9단계). 화면 없이 규칙만 확인한다.
//
// 실행 위치: 레포 맨 위 폴더에서 `flutter test test/logic/charm_test.dart`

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

EnhanceTable loadRealTable() => EnhanceTable.fromJson(
  jsonDecode(File('assets/data/enhance_table.json').readAsStringSync())
      as Map<String, dynamic>,
);

CharmCatalog loadCatalog() => CharmCatalog.fromJson(
  jsonDecode(File('assets/data/charms.json').readAsStringSync())
      as Map<String, dynamic>,
);

/// 정해 둔 순서대로 값을 내놓는 가짜 난수 생성기(엔진 굴림·부적 굴림용).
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

final catalog = loadCatalog();
Charm charm(String id) => catalog.byId(id)!;

/// 모험가 주문(보수 80, 위약금 40, 팁 24).
Order adventurer(int target, {int start = 0}) =>
    Order(kind: CustomerKind.adventurer, startLevel: start, target: target);

/// 동네 주민 주문(보수 30, 위약금 10, 팁 6).
Order villager(int target, {int start = 0}) =>
    Order(kind: CustomerKind.villager, startLevel: start, target: target);

/// 부적 [ids]를 끼우고 첫 주문을 받아 둔 영업 상태.
/// [rolls]: 강화 엔진 굴림(0~99), [charmRolls]: 부적이 굴리는 값.
ForgeSession sessionWith(
  List<String> ids, {
  List<int> rolls = const [0],
  List<int> charmRolls = const [99],
  List<Order>? orders,
  int startGold = 500,
}) {
  final s = ForgeSession(
    EnhanceEngine(loadRealTable(), random: FixedRandom(rolls)),
    startGold: startGold,
    customers: ScriptedCustomers(orders ?? [adventurer(10)]),
    charms: CharmLoadout(random: FixedRandom(charmRolls)),
  );
  for (final id in ids) {
    expect(s.addCharm(charm(id)), isTrue, reason: id);
  }
  return s
    ..startDay(1)
    ..acceptOffer();
}

void main() {
  group('부적 목록(charms.json)', () {
    test('기획안 MVP 15장: 일반 5, 희귀 6, 전설 4, 슬롯 5칸', () {
      expect(catalog.charms, hasLength(15));
      expect(catalog.slots, 5);
      int count(CharmRarity r) =>
          catalog.charms.where((c) => c.rarity == r).length;
      expect(count(CharmRarity.common), 5);
      expect(count(CharmRarity.rare), 6);
      expect(count(CharmRarity.legendary), 4);
      expect(catalog.charms.map((c) => c.name), [
        '숯 한 줌',
        '정 맞은 모루',
        '고양이 발바닥',
        '단골 장부',
        '식은 물통',
        '사채업자의 도장',
        '쌍둥이 불꽃',
        '도박사의 주사위',
        '정밀 저울',
        '녹슨 보험증서',
        '거인의 망치',
        '붉은 달',
        '황금 집게',
        '대장장이의 혼',
        '불사조의 재',
      ]);
    });

    test('슬롯에 그리는 글자는 모두 한 글자이고 서로 다르다', () {
      final glyphs = catalog.charms.map((c) => c.glyph).toList();
      expect(glyphs.every((g) => g.length == 1), isTrue);
      expect(glyphs.toSet(), hasLength(15));
    });

    test('모르는 효과 종류는 바로 알려 준다', () {
      expect(
        () => CharmEffect.fromJson({'type': 'flyAway'}),
        throwsFormatException,
      );
    });

    test('상점 진열: 3장, 가진 부적은 빼고, 겹치지 않는다', () {
      final offer = catalog.randomOffer(
        Random(1),
        exclude: [charm('red_moon'), charm('cat_paw')],
      );
      expect(offer, hasLength(3));
      expect(offer.map((c) => c.id).toSet(), hasLength(3));
      expect(
        offer.any((c) => c.id == 'red_moon' || c.id == 'cat_paw'),
        isFalse,
      );
    });
  });

  group('슬롯', () {
    test('5칸까지 끼우고, 같은 부적은 두 번 못 끼운다', () {
      final loadout = CharmLoadout();
      for (final id in [
        'charcoal',
        'true_anvil',
        'cat_paw',
        'regular_ledger',
        'cold_bucket',
      ]) {
        expect(loadout.add(charm(id)), isTrue);
      }
      expect(loadout.isFull, isTrue);
      expect(loadout.add(charm('red_moon')), isFalse);
      loadout.removeAt(0);
      expect(loadout.add(charm('cat_paw')), isFalse, reason: '이미 가진 부적');
      expect(loadout.add(charm('red_moon')), isTrue);
    });
  });

  group('일반 부적', () {
    test('숯 한 줌: 망치질 비용 -1골드, 최소 1골드', () {
      final s = sessionWith(['charcoal']);
      expect(s.nextCost, 1, reason: '+0 비용 2 → 1');
      s.hammer(); // 굴림 0: 성공
      expect(s.gold, 499);
      final plain = sessionWith([], orders: [adventurer(10, start: 3)]);
      final cheap = sessionWith(
        ['charcoal'],
        orders: [adventurer(10, start: 3)],
      );
      expect(cheap.nextCost, plain.nextCost - 1);
    });

    test('정 맞은 모루: 퍼펙트 판정 폭 50% 넓어짐(6% → 9%), 빼면 돌아온다', () {
      final s = sessionWith(['true_anvil']);
      expect(s.timing.zones.perfect, closeTo(0.09, 1e-9));
      s.removeCharmAt(0);
      expect(s.timing.zones.perfect, closeTo(0.06, 1e-9));
    });

    test('고양이 발바닥: 하루 첫 파괴만 하락으로 바뀐다', () {
      // +5에서 굴림 99 = 파괴(파괴 5%)
      final s = sessionWith(
        ['cat_paw'],
        rolls: [99],
        orders: [adventurer(10, start: 5)],
      );
      final first = s.hammer()!;
      expect(first.outcome, EnhanceOutcome.down);
      expect(s.level, 4);
      expect(s.hasWeapon, isTrue);
      expect(s.lastCharmNote, contains('고양이 발바닥'));
      // +4는 파괴가 없으니 +5로 올려서 다시 깨 본다.
      s.hammer(bonus: 0); // 굴림 99 at +4 = 하락(하락 15%) → +3
      expect(s.level, 3);
    });

    test('고양이 발바닥: 같은 날 두 번째 파괴는 막지 못하고, 다음 날 다시 된다', () {
      final s = sessionWith(
        ['cat_paw'],
        rolls: [99],
        orders: [adventurer(10, start: 6), adventurer(10, start: 6)],
      );
      s.hammer(); // +6 파괴 → 하락(+5)
      expect(s.hasWeapon, isTrue);
      s.hammer(); // +5 파괴 → 이번엔 진짜 파괴
      expect(s.hasWeapon, isFalse);
      expect(s.lastRecord!.outcome, OrderOutcome.destroyed);
      // 다음 날
      expect(s.charms.rescueDestroy(2), DestroyRescue.catPaw);
    });

    test('단골 장부: 동네 주민 보수만 +50%', () {
      final s = sessionWith(['regular_ledger'], orders: [villager(3)]);
      expect(s.payOf(villager(3)), 45);
      expect(s.payOf(adventurer(5)), 80);
    });

    test('식은 물통: 실패 2번 연속 뒤 다음 시도만 성공 +6%p', () {
      // +5: 성공 55, 유지 20(굴림 55~74). 굴림 70 = 유지.
      final s = sessionWith(
        ['cold_bucket'],
        rolls: [70],
        orders: [adventurer(10, start: 5)],
      );
      expect(s.nextOdds!.success, 55);
      s.hammer();
      expect(s.nextOdds!.success, 55, reason: '실패 1번');
      s.hammer();
      expect(s.nextOdds!.success, 55 + 6 + 0, reason: '실패 2번 → +6');
      // 열기 게이지(실패 3번)와 겹치지 않게 비교: 이번 시도는 +6만 붙어 있다.
      s.hammer(); // 보너스를 써 버림(굴림 70: 61%라도 유지)
      expect(s.charms.coolBonus, 0);
    });
  });

  group('희귀 부적', () {
    test('사채업자의 도장: 위약금 -50%, 모든 보수 -10%', () {
      final s = sessionWith(['loan_stamp']);
      final o = adventurer(5);
      expect(s.penaltyOf(o), 20);
      expect(s.payOf(o), 72);
    });

    test('사채업자의 도장 + 단골 장부: 보수 %는 더한다(+50 - 10 = +40%)', () {
      final s = sessionWith(['loan_stamp', 'regular_ledger']);
      expect(s.payOf(villager(3)), 42);
    });

    test('쌍둥이 불꽃: 성공할 때 굴림이 10 아래면 2단계 오른다', () {
      final s = sessionWith(['twin_flame'], charmRolls: [3]);
      final r = s.hammer()!;
      expect(r.outcome, EnhanceOutcome.success);
      expect(s.level, 2);
      expect(s.lastCharmNote, contains('쌍둥이 불꽃'));
    });

    test('쌍둥이 불꽃: 굴림이 10 이상이면 평소처럼 1단계', () {
      final s = sessionWith(['twin_flame'], charmRolls: [50]);
      s.hammer();
      expect(s.level, 1);
    });

    test('도박사의 주사위: 받자마자 눈을 굴려 보여 주고, 확률에 더한다', () {
      // nextInt(21) → 17이면 눈은 -10 + 17 = +7
      final s = sessionWith(
        ['gambler_dice'],
        rolls: [99],
        charmRolls: [17],
        orders: [adventurer(10, start: 5)],
      );
      expect(s.charms.dice, 7);
      expect(s.nextOdds!.success, 62);
      s.hammer();
      // 시도하면 새 눈을 굴린다(이번에도 17 → +7).
      expect(s.charms.dice, 7);
    });

    test('도박사의 주사위: 굴린 눈은 쓰기 전까지 다시 굴려지지 않는다', () {
      final loadout = CharmLoadout(random: FixedRandom([0, 20]))
        ..add(charm('gambler_dice'));
      loadout.rollDiceIfNeeded();
      expect(loadout.dice, -10);
      loadout.rollDiceIfNeeded();
      expect(loadout.dice, -10);
      loadout.afterAttempt(success: false);
      loadout.rollDiceIfNeeded();
      expect(loadout.dice, 10);
    });

    test('정밀 저울: 수집가 "정확히" 조건 허용 폭 ±1(수집가는 16단계)', () {
      final loadout = CharmLoadout()..add(charm('precise_scale'));
      expect(loadout.exactTolerance, 1);
      expect(CharmLoadout().exactTolerance, 0);
    });

    test('녹슨 보험증서: 파괴되면 위약금 대신 50골드, 판당 2번', () {
      final s = sessionWith(
        ['rusty_insurance'],
        rolls: [99],
        orders: [adventurer(10, start: 5)],
        startGold: 100,
      );
      expect(s.destroyPenaltyNow, 0);
      s.hammer(); // +5 파괴
      expect(s.lastRecord!.goldChange, 50);
      expect(s.gold, 100 - 6 + 50);
      s
        ..callNextCustomer()
        ..acceptOffer()
        ..hammer();
      expect(s.lastRecord!.goldChange, 50);
      s
        ..callNextCustomer()
        ..acceptOffer();
      expect(s.destroyPenaltyNow, 40, reason: '두 번 다 썼다');
      s.hammer();
      expect(s.lastRecord!.goldChange, -40);
    });

    test('거인의 망치: 게이지 왕복 시간 1.25배(속도 20% 느려짐)', () {
      // 목표 +3: 기본 1.2초 → 1.5초, 목표 +10: 0.8초 → 1.0초
      final s = sessionWith(['giant_hammer'], orders: [villager(3)]);
      expect(s.gaugePeriod, const Duration(milliseconds: 1500));
      final fast = sessionWith(['giant_hammer']);
      expect(fast.gaugePeriod, const Duration(milliseconds: 1000));
    });
  });

  group('전설 부적', () {
    test('붉은 달: +7 이상을 노리는 시도에서 성공 +10%p, 파괴 +5%p', () {
      final s = sessionWith(['red_moon'], orders: [adventurer(10, start: 6)]);
      // +6 기본 45/20/27/8 → 성공 +10(파괴 8, 하락 2 깎임) → 55/20/25/0
      // → 파괴 +5(유지에서) → 55/15/25/5
      expect(
        s.nextOdds,
        const EnhanceOdds(success: 55, keep: 15, down: 25, destroy: 5),
      );
      final low = sessionWith(['red_moon'], orders: [adventurer(10, start: 5)]);
      expect(
        low.nextOdds,
        loadRealTable().stepAt(5).odds,
        reason: '+6을 노릴 땐 그대로',
      );
    });

    test('황금 집게: 목표를 넘긴 단계 팁 2배', () {
      final s = sessionWith(
        ['golden_tongs'],
        orders: [adventurer(5, start: 4)],
      );
      expect(s.tipPerLevelOf(adventurer(5)), 48);
      s.hammer(); // +5 도달
      expect(s.payoutNow, 80);
      expect(s.payoutIfOneMore, 80 + 48);
    });

    test('대장장이의 혼: 퍼펙트 연속 보너스 상한이 없어진다', () {
      final s = sessionWith(['smith_soul']);
      expect(s.timing.comboCap, greaterThan(100));
      s.removeCharmAt(0);
      expect(s.timing.comboCap, 4);
    });

    test('불사조의 재: 판당 1번, 파괴된 무기를 한 단계 아래로 되살린다', () {
      final s = sessionWith(
        ['phoenix_ash'],
        rolls: [99],
        orders: [adventurer(10, start: 7), adventurer(10, start: 7)],
      );
      final r = s.hammer()!; // +7 파괴 → +6으로 되살아남
      expect(r.outcome, EnhanceOutcome.down);
      expect(s.level, 6);
      expect(s.lastCharmNote, contains('불사조'));
      s.startDay(2);
      s.hammer(); // +6 파괴 → 이번엔 진짜 파괴(판당 1번)
      expect(s.hasWeapon, isFalse);
    });

    test('고양이 발바닥이 먼저, 그다음 불사조의 재', () {
      final loadout = CharmLoadout()
        ..add(charm('phoenix_ash'))
        ..add(charm('cat_paw'));
      expect(loadout.rescueDestroy(1), DestroyRescue.catPaw);
      expect(loadout.rescueDestroy(1), DestroyRescue.phoenix);
      expect(loadout.rescueDestroy(1), DestroyRescue.none);
    });
  });

  group('확률 계산', () {
    test('파괴 +%p는 유지 → 하락 → 성공 순서로 깎고 합은 100', () {
      const o = EnhanceOdds(success: 50, keep: 3, down: 2, destroy: 45);
      final r = o.withDestroyBonus(10);
      expect(r, const EnhanceOdds(success: 45, keep: 0, down: 0, destroy: 55));
      expect(r.total, 100);
    });
  });

  group('한 판 상점(RunState)', () {
    RunState runWith(List<String> owned) {
      final run = RunState()
        ..charmCatalog = catalog
        ..shopRandom = Random(7)
        ..session = sessionWith(owned);
      return run;
    }

    test('하루에 한 번 3장이 놓이고, 같은 날 다시 열어도 같은 3장', () {
      final run = runWith(['red_moon']);
      final a = run.shopOffers();
      expect(a, hasLength(3));
      expect(a.any((c) => c.id == 'red_moon'), isFalse);
      expect(run.shopOffers(), same(a));
      run.nextDay();
      expect(run.shopOffers(), isNot(same(a)));
    });

    test('하루 1장 받기, 칸이 다 차면 뺄 칸을 골라야 한다', () {
      final run = runWith([
        'charcoal',
        'true_anvil',
        'cat_paw',
        'regular_ledger',
        'cold_bucket',
      ]);
      final pick = run.shopOffers().first;
      expect(run.pickCharm(pick), isFalse, reason: '칸이 다 참');
      expect(run.pickCharm(pick, replaceIndex: 0), isTrue);
      expect(run.session!.charms.charms.last, pick);
      expect(run.session!.charms.has('charcoal'), isFalse);
      expect(run.canPickCharm, isFalse);
      expect(run.pickCharm(run.shopOffers()[1], replaceIndex: 0), isFalse);
      run.nextDay();
      expect(run.canPickCharm, isTrue);
    });
  });
}
