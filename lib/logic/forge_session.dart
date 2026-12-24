// 영업 화면 하나의 상태: 골드, 찾아온 손님과 주문, 모루 위 무기, 강화 단계, 마지막 결과.
//
// 화면(Flutter)과 떨어진 순수 Dart 코드라서, 버튼을 누르지 않고도
// 테스트에서 "골드가 모자라면 못 두드린다" 같은 규칙을 바로 확인할 수 있다.
// 화면은 이 객체에 "두드려 줘", "주문 받아 줘"라고 부탁하고, 바뀐 값을 그려 주기만 한다.
//
// 손님 한 명의 흐름(4~5단계):
//   손님이 옴(제안) ─받기─▶ 주문 진행(망치질) ─목표 도달─▶ 결정: [납품] 또는 [한 번 더]
//         │                     │      │                       │         └─ 더 두드림(팁 노림)
//         │                     │      └─파괴─▶ 실패(위약금)    └─▶ 보수 + 넘긴 단계만큼 팁
//         │                     └─포기─▶ 무기 돌려줌(위약금 절반)
//         └─거절─▶ 다음 손님
// 끝난 주문은 [records]에 한 줄씩 쌓여서 하루 정산 화면에 쓰인다.
// 그날 손님([customersToday]명)을 다 받으면 영업이 끝난다(마감).
//
// 아직 없는 것(뒤 단계에서 붙인다):
// - (일차별 손님 수·비중은 11단계 [plan], 5일째 왕실 주문은 12단계)
//
// 평판(13단계): 하트 3개로 시작. 보통 손님 주문이 파괴·포기로 끝나면 -1,
// 하루 공짜 거절(1번, 대장간 고양이가 있으면 더)을 넘긴 거절마다 -1.
// 하트가 0이 되면 폐업([isClosed]): 손님이 더 오지 않고 판이 실패로 끝난다.
// 왕실 주문의 +1/-1은 판 끝([RunState.finishRun])에서 한 번만 반영한다.
//
// 부적(9단계): [charms]에 끼운 부적이 비용, 확률, 보수·위약금·팁, 타이밍 게이지,
// 파괴 결과에 끼어든다. 효과 계산은 charm.dart의 [CharmLoadout]이 하고,
// 이 파일은 "언제 물어볼지"만 정한다.

import 'dart:math';

import 'charm.dart';
import 'customer.dart';
import 'enhance_engine.dart';
import 'enhance_table.dart';
import 'hammer_timing.dart';
import 'run_plan.dart';
import 'weapon.dart';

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

  /// 강화 도중 무기를 돌려주었다(위약금 절반).
  gaveUp('포기'),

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
    this.hammerCost = 0,
    this.reputationChange = 0,
  });

  /// 며칠째 손님이었는지.
  final int day;

  final Order order;
  final OrderOutcome outcome;

  /// 끝났을 때 무기 단계(파괴면 부서지기 직전 단계, 거절이면 맡기려던 단계).
  final int level;

  /// 이 손님 때문에 늘거나 준 골드(보수는 +, 위약금은 -). 망치질 비용은 빼고 센다.
  final int goldChange;

  /// 이 주문을 두드리느라 쓴 망치질 비용의 합(골드).
  final int hammerCost;

  /// 이 손님 때문에 바뀐 평판 하트(0 또는 -1). 하루 정산 화면에 보여 준다.
  final int reputationChange;

  /// 이 손님 한 명으로 실제로 늘거나 준 골드(보수·위약금 - 망치질 비용).
  int get net => goldChange - hammerCost;

  /// 저장용 값(자동 저장, 14단계).
  Map<String, Object?> toSave() => {
    'day': day,
    'order': order.toSave(),
    'outcome': outcome.name,
    'level': level,
    'goldChange': goldChange,
    'hammerCost': hammerCost,
    'reputationChange': reputationChange,
  };

  /// [toSave]로 저장한 기록을 되살린다.
  static OrderRecord fromSave(Map<String, Object?> json) => OrderRecord(
    day: (json['day'] as num).toInt(),
    order: Order.fromSave((json['order'] as Map).cast<String, Object?>()),
    outcome: OrderOutcome.values.byName(json['outcome'] as String),
    level: (json['level'] as num).toInt(),
    goldChange: (json['goldChange'] as num).toInt(),
    hammerCost: (json['hammerCost'] as num?)?.toInt() ?? 0,
    reputationChange: (json['reputationChange'] as num?)?.toInt() ?? 0,
  );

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
    CharmLoadout? charms,
    this.plan = RunPlan.standard,
  }) : _gold = startGold,
       timing = timing ?? HammerTiming(),
       customers = customers ?? CustomerGenerator(),
       charms = charms ?? CharmLoadout() {
    // 부적이 바꾸기 전의 타이밍 값을 기억해 둔다(부적을 빼면 되돌리려고).
    _baseZones = this.timing.zones;
    _baseComboCap = this.timing.comboCap;
    _applyTimingCharms();
  }

  /// 시작 골드 기본값.
  static const int defaultStartGold = 100;

  /// 보통 날 받는 손님 수. 기획안: "하루는 손님 3명을 받는 2~3분짜리 루프".
  /// 날마다 실제 손님 수는 [plan](판 구성)이 정한다(5일째는 2명 + 왕실 주문).
  static const int customersPerDay = 3;

  /// 이 판의 구성: 날마다 손님 수, 손님 비중, 그날 소개(run_plan.dart).
  final RunPlan plan;

  /// 오늘 영업 구성. 영업을 열기 전(0일)이면 1일째 구성.
  DayPlan get todayPlan => plan.dayPlan(_day);

  final EnhanceEngine engine;
  final int startGold;

  /// 망치질 타이밍 규칙(판정 구역, 퍼펙트 연속 보너스, 입력 보정, 자동 망치).
  final HammerTiming timing;

  /// 손님 생성기.
  final CustomerGenerator customers;

  /// 이번 판에 끼운 부적(슬롯 5칸)과 부적 사용 횟수.
  final CharmLoadout charms;

  late final TimingZones _baseZones;
  late final int _baseComboCap;
  String? _lastCharmNote;

  /// 시간의 모래(되돌리기)용: 바로 전 망치질 직전의 상태. 다른 행동을 하면 지운다.
  _Snapshot? _undo;

  /// 광고 되돌리기(15단계)용: 무기를 파괴한 망치질 직전의 상태와 그 시도 비용.
  /// 파괴 직후에만 있고, 다른 행동을 하면 지운다.
  _Snapshot? _revive;
  int _reviveCost = 0;

  /// 이번 판에 광고 되돌리기를 썼는지(판당 1번, 저장된다).
  bool adReviveUsed = false;

  void _clearUndo() {
    _undo = null;
    _revive = null;
  }

  /// 하루 정산 때 받은 이자(비밀 금고). 날 → 골드.
  final Map<int, int> _interest = {};

  /// 하루 정산 때 낸 세금(하드 모드 제약 '세금 징수관'). 날 → 골드.
  final Map<int, int> _tax = {};

  /// 하루 정산 때 낸 대장간 임대료(19단계). 날 → 골드.
  final Map<int, int> _rent = {};

  /// 하루 정산 때 내지 못한 임대료(19단계). 날 → 내야 했던 골드.
  /// 한 번이라도 못 내면 대장간에서 쫓겨나 판이 실패로 끝난다.
  final Map<int, int> _rentUnpaid = {};

  int _gold;

  /// 평판 하트. 기획안: 판을 하트 3개로 시작하고, 0이 되면 폐업이다.
  /// 판 정보([RunState.reputation])가 이 값을 읽고 쓴다(떠돌이 상인, 왕실 주문).
  int reputation = startReputation;

  /// 판을 시작할 때 평판 하트 수 기본값(영구 강화가 없을 때).
  static const int startReputation = 3;

  /// 이 판의 평판 하트 최대치. 하트는 이보다 많아지지 않는다.
  /// 명성 상점의 "믿음직한 간판"을 사면 4(16단계). 판 정보([RunState])가 정해 준다.
  int maxReputation = startReputation;

  /// 모든 시도 성공 확률 보정 %p(명성 상점 "손에 익은 망치", 16단계, 최대 3).
  int successBonus = 0;

  /// 벌칙 없이 거절할 수 있는 기본 횟수(하루). 기획안: "하루 1번은 거절해도 벌칙이 없다".
  static const int baseFreeRejects = 1;

  int _day = 0; // 0이면 아직 영업을 시작하지 않았다([startDay] 전).
  int _level = 0;
  bool _hasWeapon = false;
  int _hammerCount = 0;
  int _bestLevel = 0;
  AttemptResult? _lastResult;
  TimingResult? _lastTiming;

  Order? _offer;
  Order? _order;
  int _orderSpent = 0; // 지금 주문에 쓴 망치질 비용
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

  /// 바로 전 망치질에서 부적이 한 일(예: '고양이 발바닥이 파괴를 막았어요'). 없으면 null.
  String? get lastCharmNote => _lastCharmNote;

  /// 카운터 앞에서 대답을 기다리는 손님의 주문(받기 전). 없으면 null.
  Order? get offer => _offer;

  /// 받아서 지금 두드리고 있는 주문. 없으면 null.
  Order? get order => _order;

  /// 화면 손님 카드에 보여 줄 주문: 진행 중인 주문, 없으면 기다리는 손님.
  Order? get currentOrder => _order ?? _offer;

  /// 모루 위 무기 종류. 손님이 들고 온 무기를 따르고, 손님이 없으면 검으로 본다.
  WeaponKind get weapon => currentOrder?.weapon ?? WeaponKind.sword;

  /// 모루 위 무기 이름(예: '문양 강철 도끼'). 주문이 없으면 '무기'.
  String get weaponName => currentOrder == null
      ? '무기'
      : weaponDisplayName(currentOrder!.weapon, _level);

  /// 이번 판에서 끝난 손님 기록(오래된 순서).
  List<OrderRecord> get records => List.unmodifiable(_records);

  /// 가장 최근에 끝난 손님 기록. 없으면 null.
  OrderRecord? get lastRecord => _records.isEmpty ? null : _records.last;

  /// [day]일째에 끝난 손님 기록.
  List<OrderRecord> recordsOfDay(int day) =>
      _records.where((r) => r.day == day).toList();

  /// 이번 판에서 납품한 주문 수.
  int get deliveredCount =>
      _records.where((r) => r.outcome == OrderOutcome.delivered).length;

  /// 이번 판에서 납품한 무기 중 가장 높은 단계. 없으면 null.
  int? get bestDeliveredLevel {
    int? best;
    for (final r in _records) {
      if (r.outcome != OrderOutcome.delivered) continue;
      if (best == null || r.level > best) best = r.level;
    }
    return best;
  }

  /// 오늘 만난 손님 수(끝난 손님 + 지금 카운터에 있는 손님). 화면의 "손님 2/3"에 쓴다.
  int get customersSeenToday =>
      recordsOfDay(_day).length + (_offer != null || _order != null ? 1 : 0);

  /// 오늘 손님을 다 받았는지(왕실 주문이 오는 날은 왕실 주문까지). 그러면 마감해서 하루 정산으로 간다.
  bool get isDayDone =>
      _day > 0 &&
      _offer == null &&
      _order == null &&
      recordsOfDay(_day).length >= totalCustomersToday;

  /// 오늘 받는 보통 손님 수: 판 구성의 그날 손님 수 + 단골 명함.
  /// 적은 손님(하드 모드 제약)처럼 줄이는 값이 있어도 최소 2명은 온다
  /// (원래 2명보다 적은 날은 그대로).
  int get customersToday {
    final base = todayPlan.customers;
    final total = base + charms.extraCustomers;
    return total < base ? max(min(2, base), total) : total;
  }

  /// 오늘 오는 손님 전부: 보통 손님 + 왕실 주문(5일째). 화면의 "손님 2/3"에 쓴다.
  int get totalCustomersToday =>
      customersToday + (todayPlan.royalOrder ? 1 : 0);

  // ───────────────────────── 왕실 주문(12단계) ─────────────────────────

  /// 지금 손님 카드에 있는 주문이 왕실 주문이면 그 특수 규칙. 아니면 null.
  RoyalRule? get royalRuleNow => currentOrder?.royalRule;

  /// 이번 판의 왕실 주문 기록(끝난 것). 아직 없으면 null.
  OrderRecord? get royalRecord {
    for (final r in _records.reversed) {
      if (r.order.isRoyal) return r;
    }
    return null;
  }

  /// 왕실 주문을 납품했는지. 아직 끝나지 않았으면 null.
  bool? get royalDelivered {
    final r = royalRecord;
    return r == null ? null : r.outcome == OrderOutcome.delivered;
  }

  // ───────────────────────── 평판(13단계) ─────────────────────────

  /// 평판 하트를 다 잃어 대장간 문을 닫았는지(폐업). 그러면 손님이 더 오지 않는다.
  bool get isClosed => reputation <= 0;

  /// 오늘 벌칙 없이 거절할 수 있는 횟수: 기본 1번, 대장간 고양이가 있으면 그 횟수(더 큰 쪽).
  int get freeRejectsPerDay => max(baseFreeRejects, charms.freeRejectsPerDay);

  /// 오늘 거절한 손님 수.
  int get rejectsToday =>
      recordsOfDay(_day)
          .where((r) => r.outcome == OrderOutcome.rejected)
          .length;

  /// 오늘 남은 공짜 거절 횟수. 0이면 다음 거절부터 평판 -1.
  int get freeRejectsLeft => max(0, freeRejectsPerDay - rejectsToday);

  /// 평판을 [delta]만큼 바꾼다. 0~[maxReputation] 사이로 자른다. 바뀐 만큼을 돌려준다.
  int changeReputation(int delta) {
    final before = reputation;
    reputation = (reputation + delta).clamp(0, maxReputation);
    return reputation - before;
  }

  /// 기다리는 손님을 거절할 수 있는지. 왕실 주문은 거절할 수 없다.
  bool get canReject => _offer != null && !_offer!.isRoyal;

  /// 골드가 가장 싼 망치질(+0 → +1) 비용보다 적어서 더는 영업할 수 없는지.
  /// 주문을 들고 있지 않을 때만 따진다(주문 중이면 [giveUp]으로 끝내야 한다).
  /// 이러면 판이 실패로 끝난다(기획안에 없어서 정한 규칙, 로드맵 5단계 메모).
  bool get isBroke => _order == null && _gold < cheapestHammerCost;

  /// 가장 싼 망치질(+0 → +1) 비용(부적 반영). 이보다 골드가 적으면 영업을 못 한다.
  /// 부적 상점(10단계)은 사고 나서 이만큼은 남게 한다(망치질 밑천).
  int get cheapestHammerCost => charms.adjustCost(table.stepAt(0).cost);

  /// 목표 단계에 닿아서 "납품할까, 한 번 더 갈까"를 골라야 하는 순간인지.
  /// 이때 망치를 두드리면 '한 번 더'다. +10이면 더 갈 곳이 없어 납품만 된다.
  bool get isAtDecision =>
      _order != null && _hasWeapon && _level >= _order!.target;

  /// 지금 단계에서 납품하면 받는 골드(보수 + 넘긴 단계만큼 팁). 주문이 없으면 0.
  int get payoutNow => _order == null ? 0 : charms.payoutAt(_order!, _level);

  /// '한 번 더'에 성공하면 받게 되는 골드(한 단계 더 올라간 뒤 납품). 주문이 없으면 0.
  int get payoutIfOneMore =>
      _order == null ? 0 : charms.payoutAt(_order!, _level + 1);

  /// 지금 주문(또는 기다리는 손님)의 보수·위약금·팁(부적 반영). 손님 카드에 쓴다.
  int payOf(Order order) => charms.payFor(order);
  int penaltyOf(Order order) => charms.penaltyFor(order);
  int tipPerLevelOf(Order order) => charms.tipPerLevelFor(order);

  /// 지금 주문이 파괴되면 실제로 무는 위약금(부적 반영, 가진 골드까지만).
  /// 녹슨 보험증서가 남아 있으면 0(대신 골드를 받는다).
  int get destroyPenaltyNow {
    final order = _order;
    if (order == null || charms.insuranceLeft > 0) return 0;
    final p = charms.destroyPenaltyFor(order);
    return p < _gold ? p : _gold;
  }

  /// 포기하면 무는 위약금(기획안: 위약금 절반). 가진 골드까지만 낸다.
  int get giveUpPenalty {
    final order = _order;
    if (order == null) return 0;
    final half = charms.penaltyFor(order) ~/ 2;
    return half < _gold ? half : _gold;
  }

  /// 이번 시도에서 타이밍 게이지 표시가 한 번 왕복하는 시간.
  ///
  /// 기획안: "목표 단계가 높을수록 빨라져 +8 이상은 0.8초". 그래서 주문이 있으면
  /// 손님의 목표 단계를 기준으로 한다(기사 +7 주문은 처음부터 0.9초).
  /// 목표를 넘겨 더 두드릴 때는 이번에 노리는 단계(지금+1)가 더 높으니 그걸 쓴다.
  Duration get gaugePeriod {
    final next = _level + 1;
    final target = _order?.target ?? next;
    final base = HammerTiming.periodFor(target > next ? target : next);
    // 거인의 망치: 게이지가 느려진다(왕복 시간이 길어진다).
    return base * charms.gaugePeriodFactor;
  }

  /// 열기 게이지: 성공 못 한 시도가 몇 번 이어졌는지(0~3).
  /// 게이지 칸 수보다 크게 쌓여도 화면에는 가득 찬 상태로만 보이도록 자른다.
  int get heat => engine.failStreak.clamp(0, heatMax);

  /// 열기 게이지 칸 수(풀무가 있으면 한 칸 적다).
  int get heatMax => engine.heatThreshold;

  /// 열기 게이지가 가득 차서 다음 시도에 성공 +5%p가 붙는지.
  bool get isHeatFull => engine.isHeatFull;

  /// 다음 한 번의 시도 비용. 최고 단계면 0(두드릴 수 없음).
  /// 숯 한 줌 같은 부적이 있으면 깎인 값이다.
  int get nextCost {
    if (_level >= table.maxLevel) return 0;
    final cost = charms.adjustCost(table.stepAt(_level).cost);
    // 왕실 주문 특수 규칙 "시도 비용 3배".
    return royalRuleNow == RoyalRule.doubleCost
        ? cost * RoyalRule.costFactor
        : cost;
  }

  /// 다음 시도에 쓰일 확률(열기 게이지 보너스 포함). 화면의 확률 막대에 쓴다.
  /// 손님 제안을 보는 중에도 보여 줘서 "받을지 말지" 고르는 데 쓰게 한다.
  /// 무기가 없거나, 최고 단계거나, 손님이 없으면 null.
  EnhanceOdds? get nextOdds {
    if (currentOrder == null) return null;
    if (!_hasWeapon || _level >= table.maxLevel) return null;
    return _previewWith(0);
  }

  /// 부적 보정(식은 물통, 주사위, 붉은 달)과 [timingBonus]를 넣은 다음 시도 확률.
  EnhanceOdds _previewWith(int timingBonus) => engine.previewOdds(
    _level,
    bonus: timingBonus + charms.successBonus(_level, day: _day) + successBonus,
    destroyBonus: charms.destroyBonus(_level),
    adjust: _adjustOdds,
  );

  /// 확률 모양을 바꾸는 부적(쇠사슬, 담금질 기름, 불붙은 숯, 용의 숨결, 별똥별)을 넣는다.
  /// 왕실 주문 "하락 대신 파괴"는 부적이 모양을 바꾼 뒤에, 무기가 +7 이상이면
  /// 하락 확률을 통째로 파괴로 옮긴다.
  EnhanceOdds _adjustOdds(EnhanceOdds odds) {
    final adjusted = charms.adjustOdds(
      odds,
      level: _level,
      day: _day,
      heatFull: engine.isHeatFull,
      maxLevel: table.maxLevel,
    );
    if (royalRuleNow != RoyalRule.downToDestroy ||
        _level < RoyalRule.destroyFromLevel ||
        adjusted.down == 0) {
      return adjusted;
    }
    return EnhanceOdds(
      success: adjusted.success,
      keep: adjusted.keep,
      down: 0,
      destroy: adjusted.destroy + adjusted.down,
    );
  }

  /// 타이밍 판정 [t]가 실제로 주는 성공 보정(%p).
  /// 왕실 주문 "퍼펙트가 아니면 -10%p"면 퍼펙트가 아닌 판정에서 10%p를 더 빼고,
  /// "판정 창 절반"이면 빗나감에서 10%p를 더 뺀다.
  int bonusFor(TimingResult t) {
    if (royalRuleNow == RoyalRule.perfectOnly &&
        t.grade != TimingGrade.perfect) {
      return t.bonus - RoyalRule.perfectOnlyPenalty;
    }
    if (royalRuleNow == RoyalRule.halfWindow && t.grade == TimingGrade.miss) {
      return t.bonus - RoyalRule.halfWindowMissPenalty;
    }
    return t.bonus;
  }

  /// 다음 시도에 부적이 더하는 성공 보정(%p). 화면 안내에 쓴다.
  int get charmBonusNow =>
      canHammer || isAtDecision ? charms.successBonus(_level, day: _day) : 0;

  /// 타이밍 보정 [bonus]%p를 더했을 때의 다음 시도 확률.
  /// 망치를 누른 직후 "내 손이 바꾼 확률"을 0.3초 보여 줄 때 쓴다.
  EnhanceOdds? oddsWithBonus(int bonus) {
    if (!_hasWeapon || _level >= table.maxLevel) return null;
    return _previewWith(bonus);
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
  /// 오늘 손님을 다 받았거나 골드가 바닥났어도 아무도 오지 않는다.
  ///
  /// 손님이 맡기려는 무기가 모루 위에 올라와서, 받기 전에도 확률을 볼 수 있다.
  void callNextCustomer() {
    if (_offer != null || _order != null || _day == 0) return;
    final seen = recordsOfDay(_day).length;
    if (seen >= totalCustomersToday || isBroke || isClosed) return;
    _clearUndo();
    // 보통 손님을 다 받은 뒤 마지막 자리는 왕실 주문(5일째).
    final next = todayPlan.royalOrder && seen >= customersToday
        ? customers.royal(_day)
        : _harsher(customers.next(_day, weights: todayPlan.weights));
    _offer = next;
    _level = next.startLevel;
    _hasWeapon = true;
    _lastResult = null;
    _lastTiming = null;
  }

  /// 보통 손님 주문을 더 어렵게 만든다. 최고 단계는 넘지 않는다.
  /// - 가혹한 주문(하드 모드 제약): 목표 +1
  /// - 무한 모드 난이도(18단계): 그날 구성의 목표 오름과 위약금 오름
  Order _harsher(Order order) {
    if (order.isRoyal) return order;
    final plan = todayPlan;
    final up = charms.targetUp + plan.targetUp;
    final target = min<int>(table.maxLevel, order.target + max<int>(0, up));
    if (target == order.target && plan.penaltyPercent == 0) return order;
    return Order(
      kind: order.kind,
      weapon: order.weapon,
      startLevel: order.startLevel,
      target: target,
      royalRule: order.royalRule,
      penaltyPercent: order.penaltyPercent + plan.penaltyPercent,
    );
  }

  /// 기다리는 손님의 주문을 받는다. 이제 망치를 두드릴 수 있다.
  void acceptOffer() {
    final offer = _offer;
    if (offer == null) return;
    _order = offer;
    _offer = null;
    _level = offer.startLevel;
    _hasWeapon = true;
    _orderSpent = 0;
    _clearUndo();
    _applyTimingCharms(); // 왕실 주문 "판정 창 절반"
    charms.startOrder();
    // 도박사의 주사위: 첫 시도 전에 눈을 굴려 보여 준다.
    charms.rollDiceIfNeeded();
  }

  /// 기다리는 손님을 돌려보낸다. 오늘 손님이 남았으면 바로 다음 손님이 들어온다.
  /// 기획안: 하루 1번은 거절해도 벌칙이 없고, 두 번째 거절부터 평판 -1.
  /// (대장간 고양이가 있으면 공짜 거절이 더 많다.)
  /// 왕실 주문은 거절할 수 없다(받아서 해내거나, 실패하거나).
  void rejectOffer() {
    final offer = _offer;
    if (offer == null || offer.isRoyal) return;
    _clearUndo();
    // 공짜 거절이 남았는지 먼저 본다(이번 거절을 기록하기 전에).
    final penalty = freeRejectsLeft > 0 ? 0 : changeReputation(-1);
    _records.add(
      OrderRecord(
        day: _day,
        order: offer,
        outcome: OrderOutcome.rejected,
        level: offer.startLevel,
        goldChange: 0,
        reputationChange: penalty,
      ),
    );
    _offer = null;
    callNextCustomer();
  }

  /// 목표에 닿은 무기를 손님에게 건넨다. 보수 + 넘긴 단계만큼 팁을 받는다.
  /// 목표에 아직 못 닿았으면 아무것도 하지 않는다.
  void deliver() {
    if (!isAtDecision) return;
    _clearUndo();
    _finishOrder(OrderOutcome.delivered);
  }

  /// 강화 도중 손님에게 무기를 돌려준다(기획안: 위약금 절반).
  /// 골드가 모자라 더 두드릴 수 없을 때 주문을 끝내는 길이기도 하다.
  void giveUp() {
    if (_order == null) return;
    _clearUndo();
    _hasWeapon = false;
    _finishOrder(OrderOutcome.gaveUp);
  }

  /// 주문을 끝내고 기록을 남긴다. 보수는 더하고, 위약금은 가진 만큼만 낸다(빚은 없다).
  /// [insurancePayout]: 녹슨 보험증서로 위약금 대신 받는 골드(파괴 때만).
  void _finishOrder(OrderOutcome outcome, {int? insurancePayout}) {
    final order = _order!;
    var change = 0;
    switch (outcome) {
      case OrderOutcome.delivered:
        change = charms.payoutAt(order, _level);
      case OrderOutcome.destroyed:
        final penalty = charms.destroyPenaltyFor(order); // 피의 계약이면 2배
        change = insurancePayout ?? -(penalty < _gold ? penalty : _gold);
        // 연금술사의 돌: 부서진 단계 × 10골드(위약금은 그대로 낸다).
        change += charms.scrapGoldFor(_level);
      case OrderOutcome.gaveUp:
        change = -giveUpPenalty;
      case OrderOutcome.rejected:
        change = 0;
    }
    _gold += change;
    // 평판: 보통 손님 주문이 파괴·포기로 끝나면 -1.
    // 왕실 주문은 판 끝(RunState.finishRun)에서 성공 +1 / 실패 -1을 한 번만 반영한다.
    final repChange =
        !order.isRoyal &&
            (outcome == OrderOutcome.destroyed ||
                outcome == OrderOutcome.gaveUp)
        ? changeReputation(-1)
        : 0;
    _records.add(
      OrderRecord(
        day: _day,
        order: order,
        outcome: outcome,
        level: _level,
        goldChange: change,
        hammerCost: _orderSpent,
        reputationChange: repChange,
      ),
    );
    _order = null;
    _orderSpent = 0;
    // 왕실 주문이 끝나면 판정 창을 원래대로 돌린다.
    if (order.isRoyal) _applyTimingCharms();
  }

  // ───────────────────────── 망치질 ─────────────────────────

  /// 망치 버튼을 누른 순간의 타이밍을 판정한다(아직 강화는 하지 않는다).
  ///
  /// [elapsed]: 게이지 표시가 출발한 뒤 버튼을 누를 때까지의 시간.
  /// 화면은 이 판정으로 보정된 확률 막대를 잠깐 보여 준 다음 [strike]를 부른다.
  /// 두드릴 수 없는 상태면 null(퍼펙트 연속 기록도 건드리지 않는다).
  TimingResult? judgeTiming(Duration elapsed) {
    if (!canHammer) return null;
    final t = timing.judge(elapsed, gaugePeriod);
    // 굵은 장갑: 빗나감을 보통(보정 0)으로 바꾼다. 자리는 그대로 둬서 어디를 눌렀는지는 보인다.
    if (t.grade == TimingGrade.miss && charms.missToNormal) {
      return TimingResult(
        grade: TimingGrade.normal,
        comboBonus: 0,
        position: t.position,
        auto: t.auto,
      );
    }
    return t;
  }

  /// 지금 화면에 그릴 게이지 표시 자리(모래시계가 있으면 퍼펙트 구간에서 느려진다).
  double markerAt(Duration elapsed) => timing.markerAt(elapsed, gaugePeriod);

  /// 타이밍 판정 [t]의 보정을 넣어 망치를 내리친다.
  AttemptResult? strike(TimingResult t) {
    final result = hammer(bonus: bonusFor(t));
    if (result != null) {
      _lastTiming = t;
      // 불붙은 숯: 퍼펙트가 3번 이어질 때마다 다음 시도 파괴 0%.
      if (t.grade == TimingGrade.perfect &&
          !result.isDestroyed &&
          charms.armShieldIfEarned(timing.perfectStreak)) {
        _lastCharmNote = _joinNote(_lastCharmNote, '불붙은 숯: 다음 시도는 파괴되지 않아요');
      }
    }
    return result;
  }

  static String _joinNote(String? a, String b) => a == null ? b : '$a · $b';

  /// 망치를 한 번 내리친다. [bonus]는 성공 확률 보정(%p).
  /// 보통은 [judgeTiming] → [strike] 순서로 쓰고, 이 함수는 보정을 직접 넣을 때 쓴다.
  ///
  /// 기획안 순서 그대로: 먼저 시도 비용을 내고, 엔진이 결과를 정하면
  /// 단계를 바꾼다. 파괴되면 무기가 사라지고 주문은 위약금과 함께 끝난다
  /// (목표를 넘겨 '한 번 더' 가다 깨져도 보수는 없고 위약금만 남는다).
  /// 목표에 닿아도 바로 납품하지 않는다. [isAtDecision]이 켜지고, 플레이어가
  /// [deliver]를 누르거나 한 번 더 두드린다.
  /// 두드릴 수 없는 상태면 아무것도 하지 않고 null을 돌려준다.
  AttemptResult? hammer({int bonus = 0}) {
    if (!canHammer) return null;

    // 시간의 모래가 있으면 되돌릴 수 있게 지금 상태를 적어 둔다.
    _undo = charms.undoLeft > 0 ? _snapshot() : null;
    // 광고 되돌리기: 이번 망치질로 파괴되면 이 상태로 돌아갈 수 있게 적어 둔다.
    final beforeHammer = adReviveUsed ? null : (_undo ?? _snapshot());
    _revive = null;

    final cost = nextCost; // 부적(숯 한 줌)으로 깎인 비용
    final guarantee = charms.guaranteeReason(
      level: _level,
      day: _day,
      heatFull: engine.isHeatFull,
      maxLevel: table.maxLevel,
    );
    final raw = engine.attempt(
      _level,
      bonus: bonus + charms.successBonus(_level, day: _day) + successBonus,
      destroyBonus: charms.destroyBonus(_level),
      adjust: _adjustOdds,
    );
    _gold -= cost;
    _orderSpent += cost;
    _hammerCount++;
    _lastCharmNote = null;

    // 엔진이 정한 결과에 부적이 끼어든다.
    var outcome = raw.outcome;
    var toLevel = raw.toLevel;
    int? insurance;
    if (guarantee != null) _lastCharmNote = '$guarantee: 반드시 성공!';
    // 도박왕의 반지: 성공 못 하면 20% 확률로 파괴(원래 파괴가 없는 단계는 그대로).
    if ((outcome == EnhanceOutcome.keep || outcome == EnhanceOutcome.down) &&
        charms.rollFailToDestroy(table.stepAt(raw.fromLevel).odds.destroy)) {
      outcome = EnhanceOutcome.destroy;
      toLevel = raw.fromLevel;
      _lastCharmNote = '도박왕의 반지: 실패가 파괴로 바뀌었어요';
    }
    if (outcome == EnhanceOutcome.success && charms.rollDoubleSuccess()) {
      // 쌍둥이 불꽃: 한 단계 더(최고 단계는 넘지 않는다).
      if (toLevel < table.maxLevel) {
        toLevel++;
        _lastCharmNote = '쌍둥이 불꽃! 2단계 올랐어요';
      }
    } else if (outcome == EnhanceOutcome.destroy) {
      final down = raw.fromLevel > 0 ? raw.fromLevel - 1 : 0;
      switch (charms.rescueDestroy(_day, target: raw.fromLevel + 1)) {
        case DestroyRescue.catPaw:
          outcome = EnhanceOutcome.down;
          toLevel = down;
          _lastCharmNote = '고양이 발바닥이 파괴를 하락으로 바꿨어요';
        case DestroyRescue.phoenix:
          outcome = EnhanceOutcome.down;
          toLevel = down;
          _lastCharmNote = '불사조의 재! 무기가 +$down으로 되살아났어요';
        case DestroyRescue.none:
          insurance = charms.takeDestroyPayout();
          if (insurance != null) {
            _lastCharmNote = '녹슨 보험증서: 위약금 대신 $insurance골드를 받았어요';
          }
          final scrap = charms.scrapGoldFor(raw.fromLevel);
          if (scrap > 0) {
            _lastCharmNote = _joinNote(
              _lastCharmNote,
              '연금술사의 돌: 부서진 쇠로 $scrap골드',
            );
          }
      }
    }
    // 낡은 앞치마: 하락하면 그 망치질 비용을 돌려받는다.
    var paid = cost;
    if (outcome == EnhanceOutcome.down && charms.refundOnDown && cost > 0) {
      _gold += cost;
      _orderSpent -= cost;
      paid = 0;
      _lastCharmNote = _joinNote(_lastCharmNote, '낡은 앞치마: 비용 $cost골드를 돌려받았어요');
    }
    charms.afterAttempt(
      success: outcome == EnhanceOutcome.success,
      keep: outcome == EnhanceOutcome.keep,
      day: _day,
      guaranteed: guarantee,
    );

    final result = AttemptResult(
      fromLevel: raw.fromLevel,
      toLevel: toLevel,
      outcome: outcome,
      odds: raw.odds,
      cost: paid,
      heatBonusUsed: raw.heatBonusUsed,
      roll: raw.roll,
    );

    if (result.isDestroyed) {
      _hasWeapon = false;
      _finishOrder(OrderOutcome.destroyed, insurancePayout: insurance);
      _revive = beforeHammer;
      _reviveCost = cost;
    } else {
      _level = result.toLevel;
      if (_level > _bestLevel) _bestLevel = _level;
      // 도박사의 주사위: 다음 시도 눈을 미리 굴려 둔다(계속 두드릴지 고르게).
      if (_order != null && _level < table.maxLevel) charms.rollDiceIfNeeded();
    }

    _lastResult = result;
    return result;
  }

  // ───────────────────────── 부적 ─────────────────────────

  // ───────────────────────── 되돌리기(시간의 모래) ─────────────────────────

  /// 방금 망치질을 되돌릴 수 있는지(시간의 모래가 남았고, 그 뒤로 다른 행동을 안 했을 때).
  bool get canUndo => _undo != null && charms.undoLeft > 0;

  /// 방금 망치질을 없던 일로 한다. 비용도 돌려받는다(판당 1번).
  /// 파괴로 주문이 끝났어도 그 주문이 되살아난다. 되돌렸으면 true.
  bool undoLast() {
    final snap = _undo;
    if (snap == null || charms.undoLeft <= 0) return false;
    _gold = snap.gold;
    _level = snap.level;
    _hasWeapon = snap.hasWeapon;
    _order = snap.order;
    _orderSpent = snap.orderSpent;
    _hammerCount = snap.hammerCount;
    _bestLevel = snap.bestLevel;
    reputation = snap.reputation; // 파괴로 잃은 평판도 되돌린다.
    _records.removeRange(snap.recordCount, _records.length);
    _lastResult = null;
    _lastTiming = null;
    engine.restoreHeat(snap.heat);
    charms.restore(snap.charms);
    charms.useUndo();
    _clearUndo();
    _applyTimingCharms(); // 되살아난 주문이 왕실 주문이면 판정 창도 다시 좁힌다.
    _lastCharmNote = '시간의 모래: 방금 시도를 되돌렸어요';
    return true;
  }

  // ───────────────────────── 광고 되돌리기(15단계) ─────────────────────────
  //
  // 기획안: "보상형 · 되돌리기: 파괴 직후 광고를 보면 파괴 전 단계로 돌아간다. 판당 1번."
  // 시간의 모래와 달리 그 망치질 비용은 돌려받지 않는다(무기와 주문, 평판만 되살린다).

  /// 지금 광고를 보고 파괴를 되돌릴 수 있는지(방금 파괴됐고, 이번 판에 아직 안 씀).
  bool get canAdRevive => _revive != null && !adReviveUsed;

  /// 광고를 끝까지 본 뒤 부른다. 파괴 직전 상태로 돌아간다. 되돌렸으면 true.
  bool reviveFromAd() {
    final snap = _revive;
    if (snap == null || adReviveUsed) return false;
    _gold = max(0, snap.gold - _reviveCost); // 그 망치질 비용은 낸 채로 둔다.
    _level = snap.level;
    _hasWeapon = snap.hasWeapon;
    _order = snap.order;
    _orderSpent = snap.orderSpent + _reviveCost;
    _hammerCount = snap.hammerCount + 1;
    _bestLevel = snap.bestLevel;
    reputation = snap.reputation; // 파괴로 잃은 평판도 되돌린다.
    _records.removeRange(snap.recordCount, _records.length);
    _lastResult = null;
    _lastTiming = null;
    engine.restoreHeat(snap.heat);
    charms.restore(snap.charms);
    adReviveUsed = true;
    _clearUndo();
    _applyTimingCharms();
    _lastCharmNote = '광고 보상: 파괴 전 +$_level로 되돌렸어요';
    return true;
  }

  _Snapshot _snapshot() => _Snapshot(
    gold: _gold,
    level: _level,
    hasWeapon: _hasWeapon,
    order: _order,
    orderSpent: _orderSpent,
    hammerCount: _hammerCount,
    bestLevel: _bestLevel,
    reputation: reputation,
    recordCount: _records.length,
    heat: engine.failStreak,
    charms: charms.memo(),
  );

  // ───────────────────────── 자동 저장(14단계) ─────────────────────────
  //
  // 기획안: "망치질 한 번마다 자동 저장. 앱을 꺼도 그 자리에서 다시 시작한다.
  // 결과가 나온 뒤에 저장하므로 앱을 껐다 켜서 파괴를 없던 일로 만들 수 없다."
  // 그래서 저장 값에는 결과가 이미 반영된 골드·단계·기록이 들어간다.
  // 저장하지 않는 것: 난수의 속(다시 켜면 새로 굴린다), 방금 결과 한 줄·타이밍 판정
  // (화면 꾸밈), 시간의 모래로 되돌릴 직전 상태(다시 켜면 되돌리기는 사라진다.
  // 남은 사용 횟수는 그대로).

  /// 저장용 값. 화면이 아니라 이 객체가 "무엇을 저장할지"를 안다.
  Map<String, Object?> toSave() => {
    'gold': _gold,
    'day': _day,
    'level': _level,
    'hasWeapon': _hasWeapon,
    'hammerCount': _hammerCount,
    'bestLevel': _bestLevel,
    'reputation': reputation,
    'offer': _offer?.toSave(),
    'order': _order?.toSave(),
    'orderSpent': _orderSpent,
    'records': [for (final r in _records) r.toSave()],
    'interest': {for (final e in _interest.entries) '${e.key}': e.value},
    'tax': {for (final e in _tax.entries) '${e.key}': e.value},
    'rent': {for (final e in _rent.entries) '${e.key}': e.value},
    'rentUnpaid': {for (final e in _rentUnpaid.entries) '${e.key}': e.value},
    'heat': engine.failStreak,
    'perfectStreak': timing.perfectStreak,
    'charms': charms.toSave(),
    'adReviveUsed': adReviveUsed,
    'maxReputation': maxReputation,
    'successBonus': successBonus,
  };

  /// [toSave]로 저장한 값을 이 객체에 되살린다. 새로 만든 영업 상태에 한 번 부른다.
  /// [catalog]는 부적을 id로 다시 찾을 목록이다.
  void loadSave(Map<String, Object?> json, CharmCatalog catalog) {
    int i(String k) => (json[k] as num?)?.toInt() ?? 0;
    Order? order(String k) {
      final m = json[k];
      return m == null ? null : Order.fromSave((m as Map).cast());
    }

    _gold = i('gold');
    _day = i('day');
    _level = i('level');
    _hasWeapon = json['hasWeapon'] as bool? ?? false;
    _hammerCount = i('hammerCount');
    _bestLevel = i('bestLevel');
    reputation = (json['reputation'] as num?)?.toInt() ?? startReputation;
    adReviveUsed = json['adReviveUsed'] as bool? ?? false;
    maxReputation = (json['maxReputation'] as num?)?.toInt() ?? startReputation;
    successBonus = (json['successBonus'] as num?)?.toInt() ?? 0;
    _offer = order('offer');
    _order = order('order');
    _orderSpent = i('orderSpent');
    _records
      ..clear()
      ..addAll([
        for (final r in (json['records'] as List? ?? const []))
          OrderRecord.fromSave((r as Map).cast()),
      ]);
    _interest
      ..clear()
      ..addAll({
        for (final e in ((json['interest'] as Map?) ?? const {}).entries)
          int.parse(e.key as String): (e.value as num).toInt(),
      });
    _tax
      ..clear()
      ..addAll({
        for (final e in ((json['tax'] as Map?) ?? const {}).entries)
          int.parse(e.key as String): (e.value as num).toInt(),
      });
    // 임대료(19단계). 이 키가 없는 옛 저장 파일은 낸 임대료가 없는 것으로 읽는다.
    Map<int, int> days(String k) => {
      for (final e in ((json[k] as Map?) ?? const {}).entries)
        int.parse(e.key as String): (e.value as num).toInt(),
    };
    _rent
      ..clear()
      ..addAll(days('rent'));
    _rentUnpaid
      ..clear()
      ..addAll(days('rentUnpaid'));
    engine.restoreHeat(i('heat'));
    timing.restoreStreak(i('perfectStreak'));
    charms.loadSave(
      ((json['charms'] as Map?) ?? const {}).cast<String, Object?>(),
      catalog,
    );
    _clearUndo();
    _lastResult = null;
    _lastTiming = null;
    _lastCharmNote = null;
    // 부적이 바꾸는 타이밍 값(정 맞은 모루, 왕실 주문 판정 창 절반 등)을 다시 맞춘다.
    _applyTimingCharms();
  }

  // ───────────────────────── 하루 정산 ─────────────────────────

  /// 하루를 마감할 때 한 번 부른다. 비밀 금고 이자를 더하고 그 값을 돌려준다.
  /// 같은 날 두 번 불러도 한 번만 받는다.
  ///
  /// 순서: 비밀 금고 이자 → 세금 징수관 → 대장간 임대료([rent], 19단계).
  /// 임대료는 판 구성([DayPlan.rent])이 정하고, 판 정보([RunState.closeDay])가 넘겨준다.
  /// 가진 골드가 임대료보다 적으면 한 푼도 내지 않고 "못 냄"으로 적는다
  /// (그러면 [evicted]가 true가 되고, 판은 실패로 끝난다).
  int settleDay({int rent = 0}) {
    if (_day == 0) return 0;
    final done = _interest[_day];
    if (done != null) return done;
    final interest = charms.interestFor(_gold);
    _gold += interest;
    _interest[_day] = interest;
    // 세금 징수관(하드 모드 제약): 이자를 받은 뒤 가진 골드의 10%를 낸다.
    final tax = charms.taxFor(_gold);
    _gold -= tax;
    _tax[_day] = tax;
    // 대장간 임대료(19단계): 다 낼 수 있을 때만 낸다. 모자라면 쫓겨난다.
    if (rent > 0) {
      if (_gold >= rent) {
        _gold -= rent;
        _rent[_day] = rent;
      } else {
        _rentUnpaid[_day] = rent;
      }
    }
    _clearUndo();
    return interest;
  }

  /// [day]일째 낸 임대료(없으면 0).
  int rentOn(int day) => _rent[day] ?? 0;

  /// [day]일째 내지 못한 임대료(냈거나 임대료가 없던 날이면 null).
  int? rentUnpaidOn(int day) => _rentUnpaid[day];

  /// 임대료를 한 번이라도 못 내 대장간에서 쫓겨났는지.
  bool get evicted => _rentUnpaid.isNotEmpty;

  /// 쫓겨난 날(쫓겨나지 않았으면 null).
  int? get evictedDay => _rentUnpaid.isEmpty
      ? null
      : _rentUnpaid.keys.reduce((a, b) => a < b ? a : b);

  /// 오늘 하루 정산(마감)을 이미 했는지. 그러면 앱을 다시 켤 때 하루 정산 화면으로 간다.
  bool get isDaySettled => _day > 0 && _interest.containsKey(_day);

  /// [day]일째 낸 세금(세금 징수관, 없으면 0).
  int taxOn(int day) => _tax[day] ?? 0;

  /// [day]일째 받은 이자(없으면 0).
  int interestOn(int day) => _interest[day] ?? 0;

  /// 영업 밖에서 골드를 더하거나 뺀다(부적 상점에서 사고팔기, 10단계).
  /// 골드는 0 아래로 내려가지 않는다. 바뀐 만큼을 돌려준다.
  int changeGold(int delta) {
    final before = _gold;
    _gold = max(0, _gold + delta);
    return _gold - before;
  }

  /// 부적을 빈 칸에 끼운다. 칸이 다 찼거나 이미 가진 부적이면 false.
  bool addCharm(Charm charm) {
    final ok = charms.add(charm);
    if (ok) _afterCharmsChanged();
    return ok;
  }

  /// 하드 모드 제약을 하나 받는다(17단계). 게이지 같은 미리 반영한 값을 다시 맞춘다.
  /// 이미 가진 제약이면 false.
  bool addCurse(Curse curse) {
    final ok = charms.addCurse(curse);
    if (ok) _afterCharmsChanged();
    return ok;
  }

  /// [index]번 칸의 부적을 강화한다(떠돌이 상인 '부적 강화'). 못 하면 false.
  bool empowerCharmAt(int index) {
    final ok = charms.empowerAt(index);
    if (ok) _afterCharmsChanged(); // 게이지·풀무처럼 미리 반영해 둔 값을 다시 읽는다.
    return ok;
  }

  /// [index]번 칸의 부적을 뺀다.
  Charm removeCharmAt(int index) {
    final removed = charms.removeAt(index);
    _afterCharmsChanged();
    return removed;
  }

  void _afterCharmsChanged() {
    _clearUndo();
    _applyTimingCharms();
    if (_order != null && canHammer) charms.rollDiceIfNeeded();
  }

  /// 오늘 아침 사건 카드의 효과를 붙인다(20단계). 판 정보가 날마다 부른다.
  /// 타이밍 폭·열기 게이지 같은 값도 다시 맞춘다.
  void setDayEffects(List<CharmEffect> effects) {
    charms.dayEffects = List.unmodifiable(effects);
    _applyTimingCharms();
  }

  /// 타이밍에 닿는 부적(정 맞은 모루, 대장장이의 혼)을 게이지 규칙에 반영한다.
  void _applyTimingCharms() {
    final factor = charms.perfectWidthFactor;
    var zones = factor == 1 ? _baseZones : _baseZones.withPerfectScaled(factor);
    // 미끄러운 손잡이(하드 모드 제약): 빗나감을 넓히고 안쪽을 고르게 좁힌다.
    final missFactor = charms.missWidthFactor;
    if (missFactor != 1) zones = zones.withMissScaled(missFactor);
    // 수습생의 메모: 좋음 구역을 넓힌다(넓어진 만큼 빗나감이 준다).
    final goodFactor = charms.goodWidthFactor;
    if (goodFactor != 1) zones = zones.withGoodScaled(goodFactor);
    // 왕실 주문 "판정 창 절반": 받은 왕실 주문을 두드리는 동안만.
    if (_order?.royalRule == RoyalRule.halfWindow) zones = zones.scaled(0.5);
    timing.zones = zones;
    timing.perfectSlowdown = charms.perfectSlowdown;
    // 풀무: 열기 게이지가 실패 한 번 덜 해도 찬다.
    engine.heatStreakReduce = charms.heatStreakReduce;
    // 상한을 없앤다는 것은 사실상 아주 큰 수로 둔다는 뜻이다.
    // 끊긴 흐름(하드 모드 제약)은 연속 보너스를 0으로 막는다(대장장이의 혼보다 우선).
    timing.comboCap = charms.comboDisabled
        ? 0
        : (charms.comboUncapped ? 1 << 20 : _baseComboCap);
  }
}

/// 되돌리기용으로 적어 둔 영업 상태 한 장.
class _Snapshot {
  const _Snapshot({
    required this.gold,
    required this.level,
    required this.hasWeapon,
    required this.order,
    required this.orderSpent,
    required this.hammerCount,
    required this.bestLevel,
    required this.reputation,
    required this.recordCount,
    required this.heat,
    required this.charms,
  });

  final int gold;
  final int level;
  final bool hasWeapon;
  final Order? order;
  final int orderSpent;
  final int hammerCount;
  final int bestLevel;
  final int reputation;
  final int recordCount;
  final int heat;
  final LoadoutMemo charms;
}
