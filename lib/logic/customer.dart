// 손님과 주문: 누가 어떤 무기를 몇 강까지 맡기고, 얼마를 주는지.
//
// 순수 Dart 코드라 Flutter 없이 돌아간다. 난수 생성기(Random)를 밖에서 넣을 수
// 있어서, 같은 시드면 같은 손님이 같은 순서로 온다(버그 재현, 테스트에 쓴다).
//
// 기획안 '손님 주문 시스템' 표에서 지금 들어간 손님은 기본 3종이다.
// - 동네 주민: 1일차부터, 목표 +3~+4, 보수 30, 위약금 10, 초과 팁 보수의 20%
// - 모험가:   1일차부터, 목표 +5~+6, 보수 80, 위약금 40, 초과 팁 보수의 30%
// - 기사:     3일차부터, 목표 +7,    보수 160, 위약금 100, 초과 팁 보수의 40%
// 수집가·급한 손님(해금 후)은 16단계, 왕실 주문(5일차 마지막)은 12단계에서 더한다.

import 'dart:math';

import 'weapon.dart';

/// 손님 종류. 기획안 표의 값을 그대로 들고 있다.
enum CustomerKind {
  villager(
    label: '동네 주민',
    minTarget: 3,
    maxTarget: 4,
    pay: 30,
    penalty: 10,
    tipPercent: 20,
    fromDay: 1,
    line: '부엌칼 대신 쓸 거라 너무 세지 않아도 돼요.',
  ),
  adventurer(
    label: '모험가',
    minTarget: 5,
    maxTarget: 6,
    pay: 80,
    penalty: 40,
    tipPercent: 30,
    fromDay: 1,
    line: '내일 던전에 들어가요. 든든하게 부탁해요!',
  ),
  knight(
    label: '기사',
    minTarget: 7,
    maxTarget: 7,
    pay: 160,
    penalty: 100,
    tipPercent: 40,
    fromDay: 3,
    line: '왕국의 이름으로 맡기오. 실수는 용납 못 하오.',
  );

  const CustomerKind({
    required this.label,
    required this.minTarget,
    required this.maxTarget,
    required this.pay,
    required this.penalty,
    required this.tipPercent,
    required this.fromDay,
    required this.line,
  });

  /// 화면에 보여 줄 이름.
  final String label;

  /// 목표 단계 범위(둘 다 포함). 이 사이에서 무작위로 정한다.
  final int minTarget;
  final int maxTarget;

  /// 납품하면 받는 보수(골드).
  final int pay;

  /// 무기가 파괴되면 무는 위약금(골드).
  final int penalty;

  /// 목표를 넘긴 단계마다 붙는 팁: 보수의 몇 %인지.
  final int tipPercent;

  /// 며칠째부터 찾아오는지.
  final int fromDay;

  /// 손님 카드에 띄우는 한마디.
  final String line;
}

/// 손님 한 명이 들고 온 주문. 주문 카드에 보이는 다섯 가지 정보를 담는다:
/// 무기와 지금 단계, 목표 단계, 보수, 위약금, 초과 단계당 팁.
class Order {
  const Order({
    required this.kind,
    this.weapon = WeaponKind.sword,
    required this.startLevel,
    required this.target,
  }) : assert(startLevel < target);

  final CustomerKind kind;

  /// 맡긴 무기 종류(검·망치·철퇴·도끼·방패). 강화 확률은 종류와 상관없이 같다.
  final WeaponKind weapon;

  /// 맡긴 무기의 짧은 이름(예: '도끼').
  String get weaponName => weapon.label;

  /// 맡길 때 무기의 단계(+0~+2).
  final int startLevel;

  /// 손님이 원하는 단계.
  final int target;

  int get pay => kind.pay;
  int get penalty => kind.penalty;

  /// 목표를 넘긴 단계 하나마다 붙는 팁(골드). 보수 × 팁 비율, 반올림.
  /// 예) 모험가 보수 80 × 30% = 24골드.
  int get tipPerLevel => (pay * kind.tipPercent / 100).round();

  /// [level]에서 납품하면 받는 팁. 목표 이하면 0.
  int tipAt(int level) => max(0, level - target) * tipPerLevel;

  /// [level]에서 납품하면 받는 돈(보수 + 팁).
  int payoutAt(int level) => pay + tipAt(level);

  @override
  String toString() =>
      '${kind.label}: $weaponName +$startLevel → +$target (보수 $pay, 위약금 $penalty)';
}

/// 다음 손님을 만들어 주는 곳.
///
/// 날마다 올 수 있는 손님이 다르다(기사는 3일차부터). 날짜별 비중은
/// 기획안 '판 구성'을 따라 임시로 정했고, 11단계(5일 판 구성)에서 다듬는다.
class CustomerGenerator {
  /// [random]이나 [seed]를 넣으면 손님 순서가 매번 같다.
  CustomerGenerator({Random? random, int? seed})
    : _random = random ?? Random(seed);

  final Random _random;

  /// 맡기는 무기 단계의 최댓값(기획안: +0~+2로 맡김).
  static const int maxStartLevel = 2;

  /// [day]일째에 손님 종류별로 나올 비중(합이 100일 필요는 없다).
  ///
  /// 1~2일차는 동네 주민과 모험가 반반, 3일차에 기사가 등장하고
  /// 4일차부터 기사 비중이 오른다.
  static Map<CustomerKind, int> weightsForDay(int day) {
    if (day <= 2) {
      return {CustomerKind.villager: 50, CustomerKind.adventurer: 50};
    }
    if (day == 3) {
      return {
        CustomerKind.villager: 30,
        CustomerKind.adventurer: 45,
        CustomerKind.knight: 25,
      };
    }
    return {
      CustomerKind.villager: 20,
      CustomerKind.adventurer: 45,
      CustomerKind.knight: 35,
    };
  }

  /// [day]일째에 찾아올 다음 손님의 주문.
  Order next(int day) {
    final kind = _pickKind(day);
    final target =
        kind.minTarget + _random.nextInt(kind.maxTarget - kind.minTarget + 1);
    // 맡기는 단계는 +0~+2 중 하나. 목표보다 낮아야 하므로 목표-1에서 자른다.
    final startLevel = min(_random.nextInt(maxStartLevel + 1), target - 1);
    // 무기 종류는 다섯 가지 중 하나를 똑같은 확률로 고른다(기획안: 확률표는 공통).
    final weapon = WeaponKind.values[_random.nextInt(WeaponKind.values.length)];
    return Order(
      kind: kind,
      weapon: weapon,
      startLevel: startLevel,
      target: target,
    );
  }

  /// 비중대로 손님 종류 하나를 뽑는다. 그날 아직 못 오는 손님은 빠진다.
  CustomerKind _pickKind(int day) {
    final weights = Map.of(weightsForDay(day))
      ..removeWhere((kind, _) => kind.fromDay > day);
    final total = weights.values.fold(0, (a, b) => a + b);
    var roll = _random.nextInt(total);
    for (final entry in weights.entries) {
      if (roll < entry.value) return entry.key;
      roll -= entry.value;
    }
    return weights.keys.first; // 여기까지 오지 않지만, 안전하게.
  }
}

/// 정해 둔 주문을 차례대로 내놓는 손님 생성기. 테스트에서 손님을 고정할 때 쓴다.
/// 목록을 다 쓰면 처음부터 다시 돈다.
class ScriptedCustomers extends CustomerGenerator {
  ScriptedCustomers(this.orders) : assert(orders.isNotEmpty);

  final List<Order> orders;
  var _i = 0;

  @override
  Order next(int day) => orders[_i++ % orders.length];
}
