// 손님과 주문: 누가 어떤 무기를 몇 강까지 맡기고, 얼마를 주는지.
//
// 순수 Dart 코드라 Flutter 없이 돌아간다. 난수 생성기(Random)를 밖에서 넣을 수
// 있어서, 같은 시드면 같은 손님이 같은 순서로 온다(버그 재현, 테스트에 쓴다).
//
// 기획안 '손님 주문 시스템' 표에서 지금 들어간 손님은 기본 3종이다.
// - 동네 주민: 1일차부터, 목표 +3~+4, 보수 30, 위약금 10, 초과 팁 보수의 20%
// - 모험가:   1일차부터, 목표 +5~+6, 보수 80, 위약금 40, 초과 팁 보수의 30%
// - 기사:     3일차부터, 목표 +7,    보수 160, 위약금 100, 초과 팁 보수의 40%
// - 왕실 주문:  5일차 마지막, 목표 +8, 보수 400, 위약금 200, 초과 팁 보수의 50%,
//               특수 규칙 하나가 무작위로 붙는다([RoyalRule], 12단계)
// 수집가·급한 손님(해금 후)은 16단계에서 더한다.

import 'dart:math';

import 'run_plan.dart';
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
  ),

  /// 왕실 주문(12단계): 5일째 마지막 손님. 보통 손님 비중에는 들어가지 않고,
  /// 판 구성(run_plan.dart)의 royalOrder가 켜진 날 마지막 자리에만 온다.
  royal(
    label: '왕실 주문',
    minTarget: 8,
    maxTarget: 8,
    pay: 400,
    penalty: 200,
    tipPercent: 50,
    fromDay: 5,
    line: '왕실의 명이오. 해내면 그대의 이름이 왕국에 퍼질 것이오.',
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

/// 왕실 주문에 무작위로 하나 붙는 특수 규칙(기획안의 4가지).
///
/// 어떤 규칙이 붙어도 성공률이 40% 안팎으로 비슷하도록 수치를 맞췄다(24단계 뒤 조정).
/// 수치를 고치면 `dart run tool/run_sim.dart`의 "왕실 규칙별 성공률"을 다시 본다.
/// 값의 이름(downToDestroy 등)은 저장 파일에 그대로 적히므로 바꾸지 않는다.
enum RoyalRule {
  /// 무기가 [destroyFromLevel] 이상이면 하락이 나올 자리에 파괴가 나온다
  /// (하락 확률이 통째로 파괴로 간다). 그보다 낮을 때는 보통처럼 하락한다.
  downToDestroy('하락 대신 파괴', '+$destroyFromLevel부터는 하락이 나오면 무기가 부서져요'),

  /// 타이밍 판정 창(퍼펙트·좋음·보통 폭)이 절반이 된다. 남는 폭은 빗나감이고,
  /// 빗나가면 성공 확률을 [halfWindowMissPenalty]%p 더 깎는다.
  halfWindow(
    '판정 창 절반',
    '판정 폭이 절반, 빗나가면 성공률이 $halfWindowMissPenalty%p 더 내려가요',
  ),

  /// 망치질 비용이 [costFactor]배. 기획안은 2배였지만 2배로는 성공률이 거의 안 내려가서
  /// (다른 규칙보다 약 10%p 쉬움) 3배로 올렸다. 저장 파일 때문에 값 이름은 그대로 둔다.
  doubleCost('시도 비용 $costFactor배', '망치질 한 번 값이 $costFactor배예요'),

  /// 퍼펙트가 아니면 그 시도 성공 확률 -10%p.
  perfectOnly('퍼펙트가 아니면 -10%p', '퍼펙트가 아니면 성공 확률이 10%p 내려가요');

  const RoyalRule(this.label, this.description);

  /// 손님 카드에 짧게 쓰는 이름.
  final String label;

  /// 한 줄 설명.
  final String description;

  /// "하락 대신 파괴"가 걸리기 시작하는 무기 단계(+7에서 +8을 노릴 때부터).
  static const int destroyFromLevel = 7;

  /// "판정 창 절반"에서 빗나갔을 때 더 깎는 성공 확률(%p).
  static const int halfWindowMissPenalty = 10;

  /// "시도 비용" 규칙의 비용 배율.
  static const int costFactor = 3;

  /// 퍼펙트가 아닐 때 깎는 성공 확률(%p).
  static const int perfectOnlyPenalty = 10;
}

/// 손님 한 명이 들고 온 주문. 주문 카드에 보이는 다섯 가지 정보를 담는다:
/// 무기와 지금 단계, 목표 단계, 보수, 위약금, 초과 단계당 팁.
class Order {
  const Order({
    required this.kind,
    this.weapon = WeaponKind.sword,
    required this.startLevel,
    required this.target,
    this.royalRule,
    this.penaltyPercent = 0,
  }) : assert(startLevel < target);

  final CustomerKind kind;

  /// 왕실 주문의 특수 규칙. 보통 손님은 null.
  final RoyalRule? royalRule;

  /// 왕실 주문인지.
  bool get isRoyal => kind == CustomerKind.royal;

  /// 맡긴 무기 종류(검·망치·철퇴·도끼·방패). 강화 확률은 종류와 상관없이 같다.
  final WeaponKind weapon;

  /// 맡긴 무기의 짧은 이름(예: '도끼').
  String get weaponName => weapon.label;

  /// 맡길 때 무기의 단계(+0~+2).
  final int startLevel;

  /// 손님이 원하는 단계.
  final int target;

  int get pay => kind.pay;

  /// 위약금. 무한 모드는 날이 갈수록 [penaltyPercent]만큼 오른다(18단계).
  int get penalty => penaltyPercent == 0
      ? kind.penalty
      : (kind.penalty * (100 + penaltyPercent) / 100).round();

  /// 무한 모드 난이도로 오른 위약금(%). 보통 판은 0.
  final int penaltyPercent;

  /// 목표를 넘긴 단계 하나마다 붙는 팁(골드). 보수 × 팁 비율, 반올림.
  /// 예) 모험가 보수 80 × 30% = 24골드.
  int get tipPerLevel => (pay * kind.tipPercent / 100).round();

  /// [level]에서 납품하면 받는 팁. 목표 이하면 0.
  int tipAt(int level) => max(0, level - target) * tipPerLevel;

  /// [level]에서 납품하면 받는 돈(보수 + 팁).
  int payoutAt(int level) => pay + tipAt(level);

  /// 저장용 값(자동 저장, 14단계). 보수·위약금은 손님 종류에서 다시 나오니 적지 않는다.
  Map<String, Object?> toSave() => {
    'kind': kind.name,
    'weapon': weapon.name,
    'startLevel': startLevel,
    'target': target,
    'royalRule': royalRule?.name,
    'penaltyPercent': penaltyPercent,
  };

  /// [toSave]로 저장한 주문을 되살린다.
  static Order fromSave(Map<String, Object?> json) {
    final rule = json['royalRule'] as String?;
    return Order(
      kind: CustomerKind.values.byName(json['kind'] as String),
      weapon: WeaponKind.values.byName(json['weapon'] as String),
      startLevel: (json['startLevel'] as num).toInt(),
      target: (json['target'] as num).toInt(),
      royalRule: rule == null ? null : RoyalRule.values.byName(rule),
      penaltyPercent: (json['penaltyPercent'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  String toString() =>
      '${kind.label}: $weaponName +$startLevel → +$target (보수 $pay, 위약금 $penalty)';
}

/// 다음 손님을 만들어 주는 곳.
///
/// 날마다 올 수 있는 손님이 다르다(기사는 3일차부터). 날짜별 비중은
/// 기획안 '판 구성'을 옮긴 run_plan.dart의 [RunPlan]에 있다.
class CustomerGenerator {
  /// [random]이나 [seed]를 넣으면 손님 순서가 매번 같다.
  CustomerGenerator({Random? random, int? seed})
    : _random = random ?? Random(seed);

  final Random _random;

  /// 맡기는 무기 단계의 최댓값(기획안: +0~+2로 맡김).
  static const int maxStartLevel = 2;

  /// [day]일째에 손님 종류별로 나올 비중(5일 판 기준). 판 구성은 run_plan.dart가 맡는다.
  static Map<CustomerKind, int> weightsForDay(int day) =>
      RunPlan.standard.dayPlan(day).weights;

  /// [day]일째에 찾아올 다음 손님의 주문.
  /// [weights]를 넣으면 그 비중으로 손님을 고른다(판 구성, 모드마다 다를 수 있다).
  Order next(int day, {Map<CustomerKind, int>? weights}) {
    final kind = _pickKind(day, weights ?? weightsForDay(day));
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

  /// [day]일째 마지막에 오는 왕실 주문. 목표 +8, 무기와 맡기는 단계(+0~+2)는 보통 손님처럼
  /// 무작위이고, 특수 규칙 4가지 중 하나가 무작위로 붙는다.
  Order royal(int day) {
    const kind = CustomerKind.royal;
    final startLevel = _random.nextInt(maxStartLevel + 1);
    final weapon = WeaponKind.values[_random.nextInt(WeaponKind.values.length)];
    final rule = RoyalRule.values[_random.nextInt(RoyalRule.values.length)];
    return Order(
      kind: kind,
      weapon: weapon,
      startLevel: startLevel,
      target: kind.minTarget,
      royalRule: rule,
    );
  }

  /// 비중대로 손님 종류 하나를 뽑는다. 그날 아직 못 오는 손님은 빠진다.
  CustomerKind _pickKind(int day, Map<CustomerKind, int> dayWeights) {
    final weights = Map.of(dayWeights)
      ..removeWhere(
        (kind, w) => kind.fromDay > day || w <= 0 || kind == CustomerKind.royal,
      );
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
  /// [royalOrder]를 넣으면 왕실 주문 자리에 그 주문이 온다(없으면 시드 0의 무작위 왕실 주문).
  ScriptedCustomers(this.orders, {this.royalOrder})
    : assert(orders.isNotEmpty),
      super(seed: 0);

  final List<Order> orders;
  final Order? royalOrder;
  var _i = 0;

  @override
  Order royal(int day) => royalOrder ?? super.royal(day);

  @override
  Order next(int day, {Map<CustomerKind, int>? weights}) =>
      orders[_i++ % orders.length];
}
