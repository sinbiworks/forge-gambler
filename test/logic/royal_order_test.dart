// 왕실 주문 테스트(12단계). 화면 없이 규칙만 확인한다.
//
// 실행 위치: 레포 맨 위 폴더에서 `flutter test test/logic/royal_order_test.dart`

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forge_gambler/logic/charm.dart';
import 'package:forge_gambler/logic/customer.dart';
import 'package:forge_gambler/logic/enhance_engine.dart';
import 'package:forge_gambler/logic/enhance_table.dart';
import 'package:forge_gambler/logic/forge_session.dart';
import 'package:forge_gambler/logic/hammer_timing.dart';
import 'package:forge_gambler/logic/run_state.dart';
import 'package:forge_gambler/logic/weapon.dart';

final catalog = CharmCatalog.fromJson(
  jsonDecode(File('assets/data/charms.json').readAsStringSync())
      as Map<String, dynamic>,
);

final table = EnhanceTable.fromJson(
  jsonDecode(File('assets/data/enhance_table.json').readAsStringSync())
      as Map<String, dynamic>,
);

const villager = Order(
  kind: CustomerKind.villager,
  weapon: WeaponKind.sword,
  startLevel: 0,
  target: 3,
);

Order royalWith(RoyalRule rule, {int startLevel = 0}) => Order(
  kind: CustomerKind.royal,
  weapon: WeaponKind.axe,
  startLevel: startLevel,
  target: 8,
  royalRule: rule,
);

/// 5일째 영업을 열고 보통 손님 2명을 거절해, 왕실 주문 [royal]이 카운터에 온 상태.
ForgeSession atRoyal(Order royal, {List<String> charms = const []}) {
  final s = ForgeSession(
    EnhanceEngine(table, seed: 3),
    startGold: 2000,
    customers: ScriptedCustomers([villager], royalOrder: royal),
    charms: CharmLoadout(slots: catalog.slots),
  );
  for (final id in charms) {
    expect(s.addCharm(catalog.byId(id)!), isTrue, reason: id);
  }
  s.startDay(5);
  skip(s);
  skip(s);
  return s;
}

TimingResult grade(TimingGrade g) =>
    TimingResult(grade: g, comboBonus: 0, position: 0.5);

void main() {
  group('왕실 주문이 오는 자리', () {
    test('5일째 보통 손님 2명 뒤 마지막 손님이 왕실 주문이고, 기획안 값 그대로다', () {
      final s = ForgeSession(
        EnhanceEngine(table, seed: 1),
        customers: CustomerGenerator(seed: 9),
      );
      s.startDay(5);
      expect(s.totalCustomersToday, 3);
      expect(s.offer!.isRoyal, isFalse);
      skip(s);
      expect(s.offer!.isRoyal, isFalse);
      skip(s);
      final royal = s.offer!;
      expect(royal.isRoyal, isTrue);
      expect(royal.target, 8);
      expect(royal.pay, 400);
      expect(royal.penalty, 200);
      expect(royal.tipPerLevel, 200, reason: '팁은 보수의 50%');
      expect(royal.startLevel, inInclusiveRange(0, 2));
      expect(royal.royalRule, isNotNull);
      expect(s.customersSeenToday, 3);
    });

    test('1~4일째에는 왕실 주문이 오지 않는다', () {
      final s = ForgeSession(
        EnhanceEngine(table, seed: 1),
        customers: CustomerGenerator(seed: 4),
      );
      for (var d = 1; d <= 4; d++) {
        s.startDay(d);
        for (var i = 0; i < 3; i++) {
          expect(s.offer!.isRoyal, isFalse, reason: '$d일째');
          skip(s);
        }
        expect(s.isDayDone, isTrue);
      }
    });

    test('특수 규칙 4가지가 모두 나온다(여러 시드)', () {
      final rules = <RoyalRule>{};
      for (var seed = 0; seed < 60; seed++) {
        rules.add(CustomerGenerator(seed: seed).royal(5).royalRule!);
      }
      expect(rules, unorderedEquals(RoyalRule.values));
    });

    test('왕실 주문은 거절할 수 없다', () {
      final s = atRoyal(royalWith(RoyalRule.doubleCost));
      expect(s.canReject, isFalse);
      skip(s);
      expect(s.offer!.isRoyal, isTrue, reason: '거절해도 그대로 남는다');
      expect(s.isDayDone, isFalse);
    });

    test('단골 명함이 있으면 보통 손님이 한 명 늘고, 왕실 주문은 여전히 마지막이다', () {
      final s = ForgeSession(
        EnhanceEngine(table, seed: 1),
        customers: ScriptedCustomers([villager]),
        charms: CharmLoadout(slots: catalog.slots),
      )..addCharm(catalog.byId('regular_card')!);
      s.startDay(5);
      expect(s.totalCustomersToday, 4);
      for (var i = 0; i < 3; i++) {
        expect(s.offer!.isRoyal, isFalse);
        skip(s);
      }
      expect(s.offer!.isRoyal, isTrue);
    });
  });

  group('특수 규칙', () {
    test('시도 비용 3배: 왕실 주문을 두드리는 동안만 3배', () {
      final s = atRoyal(royalWith(RoyalRule.doubleCost));
      final normal = table.stepAt(0).cost;
      s.acceptOffer();
      expect(s.nextCost, normal * 3);
      final before = s.gold;
      s.hammer();
      expect(before - s.gold, normal * 3);
    });

    test('하락 대신 파괴: +7부터 하락 확률이 통째로 파괴로 간다', () {
      // 그보다 낮은 +5에서는 보통처럼 하락한다(확률표 그대로).
      final low = atRoyal(royalWith(RoyalRule.downToDestroy, startLevel: 5));
      low.acceptOffer();
      expect(low.nextOdds!.down, table.stepAt(5).odds.down);
      expect(low.nextOdds!.destroy, table.stepAt(5).odds.destroy);

      // +7 → +8 기본: 성공 38 · 유지 20 · 하락 25 · 파괴 17.
      final s = atRoyal(royalWith(RoyalRule.downToDestroy, startLevel: 7));
      s.acceptOffer();
      final base = table.stepAt(7).odds;
      final odds = s.nextOdds!;
      expect(odds.down, 0);
      expect(odds.destroy, base.destroy + base.down);
      expect(odds.success, base.success);
      expect(odds.total, 100);
    });

    test('하락 대신 파괴가 아닌 왕실 주문은 확률표 그대로', () {
      final s = atRoyal(royalWith(RoyalRule.doubleCost, startLevel: 2));
      s.acceptOffer();
      final base = table.stepAt(2).odds;
      expect(s.nextOdds!.down, base.down);
      expect(s.nextOdds!.destroy, base.destroy);
    });

    test('판정 창 절반: 받은 동안 퍼펙트·좋음·보통 폭이 절반, 끝나면 돌아온다', () {
      final s = atRoyal(royalWith(RoyalRule.halfWindow));
      final before = s.timing.zones;
      s.acceptOffer();
      expect(s.timing.zones.perfect, closeTo(before.perfect / 2, 1e-9));
      expect(s.timing.zones.good, closeTo(before.good / 2, 1e-9));
      expect(s.timing.zones.normal, closeTo(before.normal / 2, 1e-9));
      s.giveUp();
      expect(s.timing.zones.perfect, closeTo(before.perfect, 1e-9));
    });

    test('퍼펙트가 아니면 -10%p: 퍼펙트는 그대로, 나머지는 10%p를 더 뺀다', () {
      final s = atRoyal(royalWith(RoyalRule.perfectOnly));
      s.acceptOffer();
      expect(s.bonusFor(grade(TimingGrade.perfect)), 8);
      expect(s.bonusFor(grade(TimingGrade.good)), 4 - 10);
      expect(s.bonusFor(grade(TimingGrade.normal)), -10);
      expect(s.bonusFor(grade(TimingGrade.miss)), -3 - 10);
    });

    test('판정 창 절반: 빗나감만 10%p를 더 빼고, 나머지 판정은 그대로', () {
      final s = atRoyal(royalWith(RoyalRule.halfWindow));
      s.acceptOffer();
      expect(s.bonusFor(grade(TimingGrade.perfect)), 8);
      expect(s.bonusFor(grade(TimingGrade.good)), 4);
      expect(s.bonusFor(grade(TimingGrade.normal)), 0);
      expect(s.bonusFor(grade(TimingGrade.miss)), -3 - 10);
    });

    test('다른 규칙은 타이밍 보정을 바꾸지 않는다', () {
      final s = atRoyal(royalWith(RoyalRule.doubleCost));
      s.acceptOffer();
      expect(s.bonusFor(grade(TimingGrade.good)), 4);
      expect(s.bonusFor(grade(TimingGrade.miss)), -3);
    });

    test('규칙 이름과 설명이 실제 수치와 맞는다', () {
      expect(RoyalRule.downToDestroy.description, contains('+7부터'));
      expect(RoyalRule.halfWindow.description, contains('10%p'));
      expect(RoyalRule.doubleCost.label, '시도 비용 3배');
      expect(RoyalRule.doubleCost.description, contains('3배'));
      expect(RoyalRule.perfectOnly.label, contains('-10%p'));
    });
  });

  group('왕의 서약', () {
    test('왕실 주문 보수 2배, 위약금도 2배', () {
      final s = atRoyal(
        royalWith(RoyalRule.doubleCost),
        charms: ['royal_oath'],
      );
      final royal = s.offer!;
      expect(s.payOf(royal), 800);
      expect(s.penaltyOf(royal), 400);
      expect(s.payOf(villager), villager.pay, reason: '보통 손님은 그대로');
    });
  });

  group('판 끝', () {
    RunState runWith(ForgeSession s) => RunState()
      ..charmCatalog = catalog
      ..session = s
      ..day = 5;

    test('왕실 주문을 납품하면 성공, 평판 +1(하트는 3개를 넘지 않는다)', () {
      final s = atRoyal(royalWith(RoyalRule.doubleCost));
      s.acceptOffer();
      while (s.level < 8 && s.hasWeapon) {
        s.hammer(bonus: 100); // 성공 95% 상한, 운이 나빠도 하락까지만(파괴 없음)
      }
      expect(s.hasWeapon, isTrue);
      s.deliver();
      expect(s.royalDelivered, isTrue);
      expect(s.isDayDone, isTrue);

      final run = runWith(s)..reputation = 2;
      final outcome = run.finishRun();
      expect(outcome.success, isTrue);
      expect(outcome.reason, contains('왕실 주문'));
      expect(run.reputation, 3);
      // 두 번 불러도 한 번만 반영한다.
      run.finishRun();
      expect(run.reputation, 3);
    });

    test('왕실 주문을 포기하면 실패, 평판 -1', () {
      final s = atRoyal(royalWith(RoyalRule.perfectOnly));
      s.acceptOffer();
      s.giveUp();
      expect(s.royalDelivered, isFalse);
      final run = runWith(s);
      final outcome = run.finishRun();
      expect(outcome.success, isFalse);
      expect(run.reputation, RunState.startReputation - 1);
    });

    test('왕실 주문이 파괴되면 실패, 까닭에 부서진 단계가 나온다', () {
      final s = atRoyal(royalWith(RoyalRule.downToDestroy, startLevel: 2));
      s.acceptOffer();
      // 보정 없이 두드리면 +8 전에 자주 부서진다(+7부터는 하락도 파괴가 된다).
      for (var i = 0; i < 500 && s.order != null; i++) {
        if (s.isAtDecision) {
          s.giveUp(); // 드물게 +8에 닿으면 포기로 실패를 만든다.
          break;
        }
        s.hammer();
      }
      final record = s.royalRecord!;
      final run = runWith(s);
      final outcome = run.finishRun();
      expect(outcome.success, isFalse);
      if (record.outcome == OrderOutcome.destroyed) {
        expect(outcome.reason, contains('+${record.level}'));
      }
    });

    test('왕실 주문이 없는 판(구성에 없음)은 마지막 날까지 하면 성공', () {
      final run = RunState()..day = 5;
      expect(run.finishRun().success, isTrue);
    });
  });
}

/// 손님을 넘기려고 거절한다. 거절이 쌓여 평판으로 폐업하지 않게(13단계)
/// 하트를 채운 뒤 거절한다. 이 파일은 평판이 아니라 손님 순서를 본다.
void skip(ForgeSession s) => s
  ..reputation = ForgeSession.startReputation
  ..rejectOffer();
