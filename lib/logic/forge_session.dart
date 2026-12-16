// 영업 화면 하나의 상태: 골드, 찾아온 손님과 주문, 모루 위 무기, 강화 단계, 마지막 결과.
//
// 화면(Flutter)과 떨어진 순수 Dart 코드라서, 버튼을 누르지 않고도
// 테스트에서 "골드가 모자라면 못 두드린다" 같은 규칙을 바로 확인할 수 있다.
// 화면은 이 객체에 "두드려 줘", "주문 받아 줘"라고 부탁하고, 바뀐 값을 그려 주기만 한다.
//
// 손님 한 명의 흐름(4단계):
//   손님이 옴(제안) ─받기─▶ 주문 진행(망치질) ─목표 도달─▶ 납품(보수 받음)
//         │                         └──────파괴──────▶ 실패(위약금 냄)
//         └─거절─▶ 다음 손님
// 끝난 주문은 [records]에 한 줄씩 쌓여서 하루 정산(5단계)에 쓰인다.
//
// 아직 없는 것(뒤 단계에서 붙인다):
// - 목표에서 "납품할까, 한 번 더 갈까" 결정과 팁, 포기, 평판, 하루 손님 수: 5단계
// - 부적: 9~10단계, 왕실 주문: 12단계

import 'customer.dart';
import 'enhance_engine.dart';
import 'enhance_table.dart';
import 'hammer_timing.dart';

/// 망치를 두드릴 수 없는 이유. 화면에서 버튼 아래 안내 문구로 쓴다.
enum HammerBlock {
  /// 진행 중인 주문이 없다(손님 제안을 기다리거나, 주문이 막 끝났다).
  noOrder('손님 주문을 받아 주세요'),

  /// 무기가 파괴되어 모루가 비었다.
  noWeapon('무기가 없어요'),

  /// 이미 가장 높은 단계(+10)다.
  maxLevel('최고 단계예요'),

  /// 시도 비용보다 골드가 적다.
  notEnoughGold('골드가 모자라요');

  const HammerBlock(this.message);

  final String message;
}

/// 주문이 어떻게 끝났는지.
enum OrderOutcome {
  /// 목표 단계에 닿아 손님에게 건넸다(보수 받음).
  delivered('납품'),

  /// 강화하다 무기가 부서졌다(위약금 냄).
  destroyed('파괴'),

  /// 손님 제안을 받지 않았다.
  rejected('거절');

  const OrderOutcome(this.label);

  final String label;
}

/// 끝난 손님 한 명의 기록. 하루 정산 화면에서 한 줄씩 보여 준다.
class OrderRecord {
  const OrderRecord({
    required this.day,
    required this.order,
    required this.outcome,
    required this.level,
    required this.goldChange,
  });

  /// 며칠째 손님이었는지.
  final int day;

  final Order order;
  final OrderOutcome outcome;

  /// 끝났을 때 무기 단계(파괴면 부서지기 직전 단계, 거절이면 맡기려던 단계).
  final int level;

  /// 이 손님 때문에 늘거나 준 골드(보수는 +, 위약금은 -). 망치질 비용은 빼고 센다.
  final int goldChange;

  @override
  String toString() => '$day일 ${order.kind.label} ${outcome.label} $goldChange';
}

/// 영업 화면 한 판의 상태를 들고 있는 객체.
class ForgeSession {
  /// [startGold]: 영업을 시작할 때 가진 골드.
  /// 기획안에는 시작 골드가 정해져 있지 않아서 100으로 정했다(밸런스 단계에서 다시 본다).
  /// [customers]: 다음 손님을 만들어 주는 곳. 테스트에서는 정해 둔 손님을 넣는다.
  ForgeSession(
    this.engine, {
    this.startGold = defaultStartGold,
    HammerTiming? timing,
    CustomerGenerator? customers,
  }) : _gold = startGold,
       timing = timing ?? HammerTiming(),
       customers = customers ?? CustomerGenerator();

  /// 시작 골드 기본값.
  static const int defaultStartGold = 100;

  final EnhanceEngine engine;
  final int startGold;

  /// 망치질 타이밍 규칙(판정 구역, 퍼펙트 연속 보너스, 입력 보정, 자동 망치).
  final HammerTiming timing;

  /// 손님 생성기.
  final CustomerGenerator customers;

  int _gold;
  int _day = 0; // 0이면 아직 영업을 시작하지 않았다([startDay] 전).
  int _level = 0;
  bool _hasWeapon = false;
  int _hammerCount = 0;
  int _bestLevel = 0;
  AttemptResult? _lastResult;
  TimingResult? _lastTiming;

  Order? _offer;
  Order? _order;
  final List<OrderRecord> _records = [];

  EnhanceTable get table => engine.table;

  /// 지금 가진 골드.
  int get gold => _gold;

  /// 지금 영업 중인 날(1일부터). 영업을 시작하기 전이면 0.
  int get day => _day;

  /// 모루 위 무기의 강화 단계(+0~+10).
  int get level => _level;

  /// 모루 위에 무기가 있는지. 파괴되면 false.
  bool get hasWeapon => _hasWeapon;

  /// 이번 판에서 두드린 횟수.
  int get hammerCount => _hammerCount;

  /// 이번 판에서 닿아 본 가장 높은 단계.
  int get bestLevel => _bestLevel;

  /// 바로 전 망치질 결과. 아직 두드리지 않았으면 null.
  AttemptResult? get lastResult => _lastResult;

  /// 바로 전 망치질의 타이밍 판정. 아직 없으면 null.
  TimingResult? get lastTiming => _lastTiming;

  /// 카운터 앞에서 대답을 기다리는 손님의 주문(받기 전). 없으면 null.
  Order? get offer => _offer;

  /// 받아서 지금 두드리고 있는 주문. 없으면 null.
  Order? get order => _order;

  /// 화면 손님 카드에 보여 줄 주문: 진행 중인 주문, 없으면 기다리는 손님.
  Order? get currentOrder => _order ?? _offer;

  /// 모루 위 무기 이름(주문이 없으면 '무기').
  String get weaponName => currentOrder?.weaponName ?? '무기';

  /// 이번 판에서 끝난 손님 기록(오래된 순서).
  List<OrderRecord> get records => List.unmodifiable(_records);

  /// 가장 최근에 끝난 손님 기록. 없으면 null.
  OrderRecord? get lastRecord => _records.isEmpty ? null : _records.last;

  /// [day]일째에 끝난 손님 기록.
  List<OrderRecord> recordsOfDay(int day) =>
      _records.where((r) => r.day == day).toList();

  /// 이번 시도에서 타이밍 게이지 표시가 한 번 왕복하는 시간.
  ///
  /// 기획안: "목표 단계가 높을수록 빨라져 +8 이상은 0.8초". 그래서 주문이 있으면
  /// 손님의 목표 단계를 기준으로 한다(기사 +7 주문은 처음부터 0.9초).
  /// 목표를 넘겨 더 두드릴 때는 이번에 노리는 단계(지금+1)가 더 높으니 그걸 쓴다.
  Duration get gaugePeriod {
    final next = _level + 1;
    final target = _order?.target ?? next;
    return HammerTiming.periodFor(target > next ? target : next);
  }

  /// 열기 게이지: 성공 못 한 시도가 몇 번 이어졌는지(0~3).
  /// 게이지 칸 수보다 크게 쌓여도 화면에는 가득 찬 상태로만 보이도록 자른다.
  int get heat => engine.failStreak.clamp(0, table.heatFailStreak);

  /// 열기 게이지가 가득 차서 다음 시도에 성공 +5%p가 붙는지.
  bool get isHeatFull => engine.isHeatFull;

  /// 다음 한 번의 시도 비용. 최고 단계면 0(두드릴 수 없음).
  int get nextCost => _level < table.maxLevel ? table.stepAt(_level).cost : 0;

  /// 다음 시도에 쓰일 확률(열기 게이지 보너스 포함). 화면의 확률 막대에 쓴다.
  /// 손님 제안을 보는 중에도 보여 줘서 "받을지 말지" 고르는 데 쓰게 한다.
  /// 무기가 없거나, 최고 단계거나, 손님이 없으면 null.
  EnhanceOdds? get nextOdds {
    if (currentOrder == null) return null;
    if (!_hasWeapon || _level >= table.maxLevel) return null;
    return engine.previewOdds(_level);
  }

  /// 타이밍 보정 [bonus]%p를 더했을 때의 다음 시도 확률.
  /// 망치를 누른 직후 "내 손이 바꾼 확률"을 0.3초 보여 줄 때 쓴다.
  EnhanceOdds? oddsWithBonus(int bonus) {
    if (!_hasWeapon || _level >= table.maxLevel) return null;
    return engine.previewOdds(_level, bonus: bonus);
  }

  /// 지금 두드릴 수 없다면 그 이유, 두드릴 수 있으면 null.
  HammerBlock? get hammerBlock {
    if (_order == null) return HammerBlock.noOrder;
    if (!_hasWeapon) return HammerBlock.noWeapon;
    if (_level >= table.maxLevel) return HammerBlock.maxLevel;
    if (_gold < nextCost) return HammerBlock.notEnoughGold;
    return null;
  }

  bool get canHammer => hammerBlock == null;

  // ───────────────────────── 손님 ─────────────────────────

  /// [day]일째 영업을 연다. 진행 중인 주문이 없으면 첫 손님을 부른다.
  ///
  /// 같은 날로 다시 부르면(화면을 다시 열었을 때) 아무것도 바꾸지 않는다.
  void startDay(int day) {
    if (day == _day) return;
    _day = day;
    if (_order == null) {
      _offer = null;
      callNextCustomer();
    }
  }

  /// 다음 손님을 부른다. 이미 손님이 있거나 주문 중이면 아무것도 하지 않는다.
  ///
  /// 손님이 맡기려는 무기가 모루 위에 올라와서, 받기 전에도 확률을 볼 수 있다.
  void callNextCustomer() {
    if (_offer != null || _order != null || _day == 0) return;
    final next = customers.next(_day);
    _offer = next;
    _level = next.startLevel;
    _hasWeapon = true;
    _lastResult = null;
    _lastTiming = null;
  }

  /// 기다리는 손님의 주문을 받는다. 이제 망치를 두드릴 수 있다.
  void acceptOffer() {
    final offer = _offer;
    if (offer == null) return;
    _order = offer;
    _offer = null;
    _level = offer.startLevel;
    _hasWeapon = true;
  }

  /// 기다리는 손님을 돌려보낸다. 바로 다음 손님이 들어온다.
  void rejectOffer() {
    final offer = _offer;
    if (offer == null) return;
    _records.add(
      OrderRecord(
        day: _day,
        order: offer,
        outcome: OrderOutcome.rejected,
        level: offer.startLevel,
        goldChange: 0,
      ),
    );
    _offer = null;
    callNextCustomer();
  }

  /// 주문을 끝내고 기록을 남긴다. 보수는 더하고, 위약금은 가진 만큼만 낸다(빚은 없다).
  void _finishOrder(OrderOutcome outcome) {
    final order = _order!;
    var change = 0;
    switch (outcome) {
      case OrderOutcome.delivered:
        change = order.payoutAt(_level);
      case OrderOutcome.destroyed:
        change = -(order.penalty < _gold ? order.penalty : _gold);
      case OrderOutcome.rejected:
        change = 0;
    }
    _gold += change;
    _records.add(
      OrderRecord(
        day: _day,
        order: order,
        outcome: outcome,
        level: _level,
        goldChange: change,
      ),
    );
    _order = null;
  }

  // ───────────────────────── 망치질 ─────────────────────────

  /// 망치 버튼을 누른 순간의 타이밍을 판정한다(아직 강화는 하지 않는다).
  ///
  /// [elapsed]: 게이지 표시가 출발한 뒤 버튼을 누를 때까지의 시간.
  /// 화면은 이 판정으로 보정된 확률 막대를 잠깐 보여 준 다음 [strike]를 부른다.
  /// 두드릴 수 없는 상태면 null(퍼펙트 연속 기록도 건드리지 않는다).
  TimingResult? judgeTiming(Duration elapsed) {
    if (!canHammer) return null;
    return timing.judge(elapsed, gaugePeriod);
  }

  /// 타이밍 판정 [t]의 보정을 넣어 망치를 내리친다.
  AttemptResult? strike(TimingResult t) {
    final result = hammer(bonus: t.bonus);
    if (result != null) _lastTiming = t;
    return result;
  }

  /// 망치를 한 번 내리친다. [bonus]는 성공 확률 보정(%p).
  /// 보통은 [judgeTiming] → [strike] 순서로 쓰고, 이 함수는 보정을 직접 넣을 때 쓴다.
  ///
  /// 기획안 순서 그대로: 먼저 시도 비용을 내고, 엔진이 결과를 정하면
  /// 단계를 바꾼다. 파괴되면 무기가 사라지고 주문은 위약금과 함께 끝난다.
  /// 목표 단계에 닿으면 바로 납품한다(4단계. 5단계에서 "한 번 더" 결정이 생긴다).
  /// 두드릴 수 없는 상태면 아무것도 하지 않고 null을 돌려준다.
  AttemptResult? hammer({int bonus = 0}) {
    if (!canHammer) return null;

    final result = engine.attempt(_level, bonus: bonus);
    _gold -= result.cost;
    _hammerCount++;

    if (result.isDestroyed) {
      _hasWeapon = false;
      _finishOrder(OrderOutcome.destroyed);
    } else {
      _level = result.toLevel;
      if (_level > _bestLevel) _bestLevel = _level;
      if (_level >= _order!.target) _finishOrder(OrderOutcome.delivered);
    }

    _lastResult = result;
    return result;
  }

  /// 골드가 바닥났을 때 처음부터 다시 시작한다(골드, 기록, 열기 게이지 모두 처음 상태).
  /// 오늘 영업은 이어서 하고, 새 손님을 부른다.
  void restart() {
    _gold = startGold;
    _level = 0;
    _hasWeapon = false;
    _hammerCount = 0;
    _bestLevel = 0;
    _lastResult = null;
    _lastTiming = null;
    _offer = null;
    _order = null;
    _records.clear();
    engine.resetHeat();
    timing.reset();
    callNextCustomer();
  }
}
