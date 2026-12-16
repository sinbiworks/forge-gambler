// 손님과 주문(4단계) 테스트. 화면 없이 규칙만 확인한다.
//
// 실행 위치: 레포 맨 위 폴더에서 `flutter test`

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:forge_gambler/logic/customer.dart';
import 'package:forge_gambler/logic/enhance_engine.dart';
import 'package:forge_gambler/logic/enhance_table.dart';
import 'package:forge_gambler/logic/forge_session.dart';

EnhanceTable loadRealTable() => EnhanceTable.fromJson(
  jsonDecode(File('assets/data/enhance_table.json').readAsStringSync())
      as Map<String, dynamic>,
);

/// 정해 둔 순서대로 0~99 굴림 값을 내놓는 가짜 난수 생성기.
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

Order order(CustomerKind kind, int target, {int start = 0}) =>
    Order(kind: kind, weaponName: '철검', startLevel: start, target: target);

/// 정해 둔 손님과 굴림 값으로 1일째 영업을 연 상태(손님은 아직 기다리는 중).
ForgeSession shopWith(List<Order> orders, List<int> rolls, {int gold = 100}) =>
    ForgeSession(
      EnhanceEngine(loadRealTable(), random: FixedRandom(rolls)),
      startGold: gold,
      customers: ScriptedCustomers(orders),
    )..startDay(1);

void main() {
  group('손님 종류와 주문 카드', () {
    test('기획안 표 그대로: 보수, 위약금, 초과 단계당 팁', () {
      final villager = order(CustomerKind.villager, 3);
      expect(villager.pay, 30);
      expect(villager.penalty, 10);
      expect(villager.tipPerLevel, 6); // 보수의 20%

      final adventurer = order(CustomerKind.adventurer, 5);
      expect(adventurer.pay, 80);
      expect(adventurer.penalty, 40);
      expect(adventurer.tipPerLevel, 24); // 보수의 30%

      final knight = order(CustomerKind.knight, 7);
      expect(knight.pay, 160);
      expect(knight.penalty, 100);
      expect(knight.tipPerLevel, 64); // 보수의 40%
    });

    test('목표를 넘긴 단계마다 팁이 붙는다', () {
      final o = order(CustomerKind.adventurer, 5);
      expect(o.payoutAt(5), 80);
      expect(o.payoutAt(6), 80 + 24);
      expect(o.payoutAt(7), 80 + 48);
      expect(o.tipAt(4), 0);
    });
  });

  group('손님 생성기', () {
    test('1~2일차에는 기사가 오지 않고, 목표와 맡긴 단계는 범위 안이다', () {
      final gen = CustomerGenerator(seed: 7);
      for (var i = 0; i < 300; i++) {
        final o = gen.next(1 + i % 2);
        expect(o.kind, isNot(CustomerKind.knight));
        expect(o.target, inInclusiveRange(o.kind.minTarget, o.kind.maxTarget));
        expect(o.startLevel, inInclusiveRange(0, 2));
        expect(o.startLevel, lessThan(o.target));
      }
    });

    test('3일차부터 기사가 오고, 목표는 언제나 +7이다', () {
      final gen = CustomerGenerator(seed: 7);
      final kinds = <CustomerKind>{};
      for (var i = 0; i < 300; i++) {
        final o = gen.next(3);
        kinds.add(o.kind);
        if (o.kind == CustomerKind.knight) expect(o.target, 7);
      }
      expect(kinds, containsAll(CustomerKind.values));
    });

    test('같은 시드면 같은 손님이 같은 순서로 온다', () {
      final a = CustomerGenerator(seed: 42);
      final b = CustomerGenerator(seed: 42);
      for (var i = 0; i < 20; i++) {
        expect(a.next(4).toString(), b.next(4).toString());
      }
    });
  });

  group('영업 중 손님 흐름', () {
    test('영업을 열면 손님이 오고, 받기 전에도 확률은 보이지만 망치는 못 든다', () {
      final s = shopWith([order(CustomerKind.villager, 3, start: 1)], [0]);
      expect(s.offer, isNotNull);
      expect(s.order, isNull);
      expect(s.level, 1, reason: '맡기려는 +1 무기가 모루 위에 올라온다');
      expect(s.nextOdds, loadRealTable().stepAt(1).odds);
      expect(s.hammerBlock, HammerBlock.noOrder);
      expect(s.hammer(), isNull);
    });

    test('목표 단계에 닿으면 바로 납품하고 보수를 받는다', () {
      final s = shopWith([order(CustomerKind.villager, 3, start: 1)], [0]);
      s.acceptOffer();
      expect(s.canHammer, isTrue);

      s.hammer(); // +1 → +2, 비용 2
      expect(s.order, isNotNull);
      s.hammer(); // +2 → +3, 비용 3 → 목표 도달
      expect(s.order, isNull);
      expect(s.gold, 100 - 2 - 3 + 30);
      expect(s.lastRecord!.outcome, OrderOutcome.delivered);
      expect(s.lastRecord!.goldChange, 30);
      expect(s.lastRecord!.level, 3);
      expect(s.hasWeapon, isTrue, reason: '납품한 무기를 잠깐 보여 준다');
    });

    test('파괴되면 위약금을 낸다. 골드가 모자라면 가진 만큼만 낸다', () {
      // 기사 +6 무기, 목표 +7. +6에서 99는 파괴(8%).
      final s = shopWith(
        [order(CustomerKind.knight, 7, start: 2)],
        [0, 0, 0, 0, 99],
        gold: 140,
      );
      s.acceptOffer();
      for (var i = 0; i < 4; i++) {
        s.hammer(); // +2 → +6, 비용 3+4+5+6 = 18
      }
      expect(s.gold, 122);
      s.hammer(); // +6 파괴, 비용 8 → 114, 위약금 100 → 14
      expect(s.gold, 14);
      expect(s.lastRecord!.outcome, OrderOutcome.destroyed);

      // 다음 기사도 파괴: 위약금 100인데 가진 골드가 적으면 가진 만큼만.
      final poor = shopWith(
        [order(CustomerKind.knight, 7, start: 4)],
        [0, 0, 99],
        gold: 30,
      )..acceptOffer();
      poor.hammer(); // +4 → +5, 비용 5 → 25
      poor.hammer(); // +5 → +6, 비용 6 → 19
      poor.hammer(); // +6 파괴, 비용 8 → 11, 위약금 100 중 11만
      expect(poor.gold, 0);
      expect(poor.lastRecord!.goldChange, -11);
    });

    test('거절하면 기록이 남고 바로 다음 손님이 온다', () {
      final s = shopWith([
        order(CustomerKind.villager, 3),
        order(CustomerKind.adventurer, 6, start: 2),
      ], [0]);
      expect(s.offer!.kind, CustomerKind.villager);
      s.rejectOffer();
      expect(s.lastRecord!.outcome, OrderOutcome.rejected);
      expect(s.gold, 100);
      expect(s.offer!.kind, CustomerKind.adventurer);
      expect(s.level, 2);
    });

    test('주문이 끝나면 다음 손님을 불러야 새 주문이 온다', () {
      final s = shopWith([order(CustomerKind.villager, 3, start: 2)], [0]);
      s.acceptOffer();
      s.hammer(); // +2 → +3 납품
      expect(s.offer, isNull);
      expect(s.order, isNull);
      s.callNextCustomer();
      expect(s.offer, isNotNull);
      expect(s.recordsOfDay(1), hasLength(1));
    });

    test('다음 날 영업을 열면 그날 손님이 오고, 같은 날을 다시 열면 그대로다', () {
      final s = shopWith([order(CustomerKind.villager, 3)], [0]);
      final first = s.offer;
      s.startDay(1);
      expect(s.offer, same(first));
      s.rejectOffer();
      s.startDay(2);
      expect(s.day, 2);
      expect(s.offer, isNotNull);
    });
  });
}
