// 부적 카드: 이번 판에만 쓰는 패시브 효과(9단계).
//
// 순수 Dart 코드라 Flutter 없이 돌아간다. 부적 목록은 assets/data/charms.json에 있고,
// 부적 하나는 "효과(CharmEffect) 목록"으로 정의한다. 효과 종류는 아래
// [CharmEffectType]에 있는 것만 쓸 수 있다. 이미 있는 종류를 조합하면
// 코드를 고치지 않고 JSON만 바꿔서 새 부적을 더할 수 있다(기획안 '데이터 주도 설계').
//
// 효과가 언제 끼어드는지:
//   - 시도 전: 비용(costDelta), 성공 보정(failStreakBonus, dice, highTargetGamble),
//              타이밍(perfectWidth, gaugeSlow, comboUncapped)
//   - 성공 때: doubleSuccess
//   - 파괴 때: destroyToDown → revive → destroyPayout 순서로 확인
//   - 돈 계산: payPercent, penaltyPercent, tipMultiplier
//   - 수집가 주문(16단계): exactTolerance
//
// 10-1단계에서 부적이 40종, 등급이 4개(일반·희귀·에픽·전설)가 되면서 효과 종류 21개를 더했다.
//   - 시도 전 성공 보정: firstHitBonus, afterHoldBonus, successFlat
//   - 확률 모양 바꾸기([CharmLoadout.adjustOdds]): downToHoldPercent, destroyReduceRange,
//     comboShield, heatGuarantee, dailyFirstGuarantee
//   - 타이밍: missToNormal, goodWidth, perfectSlowdown, heatFaster
//   - 시도 뒤: refundOnDown, failToDestroy, undo
//   - 돈: deliverBonusGold, scrapGold, dailyInterest, shopDiscount
//   - 아직 없는 기능에 기대는 것: extraCustomer(하루 손님, 지금도 효과 남),
//     freeReject(평판, 13단계부터 효과 남)

import 'dart:math';

import 'customer.dart';
import 'day_event.dart';
import 'enhance_table.dart';

/// 부적 등급. 상점 가격(10단계)도 등급을 따른다.
/// 10-1단계에서 4등급이 됐다: 일반 30 · 희귀 60 · 에픽 100 · 전설 150골드(docs/CHARMS.md).
enum CharmRarity {
  common('일반', 30),
  rare('희귀', 60),
  epic('에픽', 100),
  legendary('전설', 150);

  const CharmRarity(this.label, this.price);

  final String label;

  /// 상점 가격(골드). 10단계 상점에서 쓴다.
  final int price;

  static CharmRarity parse(String raw) => switch (raw) {
    'common' => CharmRarity.common,
    'rare' => CharmRarity.rare,
    'epic' => CharmRarity.epic,
    'legendary' => CharmRarity.legendary,
    _ => throw FormatException('모르는 부적 등급이에요: $raw'),
  };
}

/// 부적 효과의 종류. JSON의 "type" 글자와 이름이 같다.
enum CharmEffectType {
  /// 망치질 비용을 value만큼 바꾼다(최소 min골드).
  costDelta,

  /// 퍼펙트 판정 폭을 percent%만큼 넓힌다.
  perfectWidth,

  /// 하루 첫 파괴(perDay번)를 하락으로 바꾼다.
  destroyToDown,

  /// 보수를 percent%만큼 바꾼다. customer가 있으면 그 손님에게만.
  payPercent,

  /// 위약금을 percent%만큼 바꾼다.
  penaltyPercent,

  /// 성공 못 한 시도가 streak번 이어지면 다음 시도 성공 +bonus%p.
  failStreakBonus,

  /// 성공할 때 chance% 확률로 한 단계 더 오른다.
  doubleSuccess,

  /// 시도 전에 min~max%p 주사위를 굴려 성공 확률에 더한다.
  dice,

  /// 수집가 주문의 '정확히' 조건을 ±levels단계 허용한다(수집가는 16단계).
  exactTolerance,

  /// 파괴되면 위약금 대신 gold골드를 받는다(판당 perRun번).
  destroyPayout,

  /// 타이밍 게이지를 percent% 느리게 한다.
  gaugeSlow,

  /// 목표(지금+1)가 fromTarget 이상인 시도에서 성공 +success%p, 파괴 +destroy%p.
  highTargetGamble,

  /// 목표를 넘긴 단계의 팁을 factor배로.
  tipMultiplier,

  /// 퍼펙트 연속 보너스 상한을 없앤다.
  comboUncapped,

  /// 판당 perRun번, 파괴된 무기를 한 단계 아래로 되살린다.
  revive,

  // ───── 10-1단계에서 더한 효과 21종 ─────

  /// 주문마다 첫 망치질 성공 +bonus%p(기름 먹인 숫돌).
  firstHitBonus,

  /// 하락하면 그 망치질 비용을 돌려받는다(낡은 앞치마).
  refundOnDown,

  /// 유지가 나오면 다음 시도 성공 +bonus%p, 쌓이지 않는다(행운의 편자).
  afterHoldBonus,

  /// 빗나감 판정이 보통(보정 0)으로 바뀐다(굵은 장갑).
  missToNormal,

  /// 열기 게이지가 실패 steps번 덜 해도 가득 찬다(풀무).
  heatFaster,

  /// 납품할 때마다 gold골드를 더 받는다(동전 주머니).
  deliverBonusGold,

  /// 좋음 판정 폭이 percent% 넓어진다(수습생의 메모).
  goodWidth,

  /// 하락 확률의 percent%가 유지로 바뀐다(쇠사슬).
  downToHoldPercent,

  /// 목표가 fromTarget~toTarget인 시도에서 파괴 points%p를 유지로(담금질 기름).
  destroyReduceRange,

  /// 표시가 퍼펙트 구간을 지날 때 절반 속도로 느려진다(모래시계).
  perfectSlowdown,

  /// 상점 값을 percent% 깎는다(상인의 저울).
  shopDiscount,

  /// 하루 정산 때 가진 골드의 percent% 이자, 최대 max골드(비밀 금고).
  dailyInterest,

  /// 하루 손님 +count명(단골 명함).
  extraCustomer,

  /// 하루 perDay번까지 거절해도 평판이 줄지 않는다(대장간 고양이).
  freeReject,

  /// 모든 시도 성공 +bonus%p(흑철 모루).
  successFlat,

  /// 퍼펙트 streak연속마다 다음 시도 파괴 0%(불붙은 숯).
  comboShield,

  /// 무기가 파괴되면 그 단계 × perLevel골드를 받는다(연금술사의 돌).
  scrapGold,

  /// 열기 게이지가 가득 차면 다음 시도는 반드시 성공. 목표가 maxTarget보다 크면 빼고(용의 숨결).
  heatGuarantee,

  /// 판당 perRun번, 방금 시도를 없던 일로 되돌린다(시간의 모래).
  undo,

  /// 성공 못 하면 chance% 확률로 파괴. 원래 파괴 확률이 없는 단계는 그대로(도박왕의 반지).
  failToDestroy,

  /// 매일 첫 시도는 반드시 성공(별똥별).
  dailyFirstGuarantee,

  // ───── 17단계 하드 모드 제약(대가)이 쓰는 효과 9종 ─────
  // 제약은 부적과 같은 효과 목록으로 만든다(assets/data/curses.json). 대부분은 위의
  // 부적 효과에 음수 값을 넣으면 되고(무딘 정 = perfectWidth -15), 반대 효과가 없는 것만
  // 새 종류를 더했다.

  /// 빗나감 구간을 percent% 넓힌다. 넓어진 만큼 안쪽 구간이 고르게 좁아진다(미끄러운 손잡이).
  missWidth,

  /// 팁을 percent%만큼 바꾼다(짠 손님: -20).
  tipPercent,

  /// 하루 정산 때 가진 골드의 percent%를 낸다(세금 징수관).
  dailyTax,

  /// 파괴로 주문이 끝날 때 위약금을 factor배로(피의 계약: 2).
  destroyPenaltyFactor,

  /// 퍼펙트 연속 보너스가 없어진다(끊긴 흐름).
  comboDisabled,

  /// 유지 확률에서 points%p를 하락으로 옮긴다(헐거운 집게).
  keepToDown,

  /// 매일 첫 시도 성공 확률을 bonus%p 바꾼다(덜 마른 장작: -10).
  dailyFirstBonus,

  /// 부적 칸 count칸이 잠긴다(깨진 슬롯).
  lockSlot,

  /// 보통 손님 목표 단계 +levels(+10을 넘지 않음, 가혹한 주문).
  targetUp,
}

/// 부적 효과 하나: 종류와 숫자 값들.
class CharmEffect {
  const CharmEffect(this.type, [this.params = const {}]);

  factory CharmEffect.fromJson(Map<String, dynamic> json) {
    final raw = json['type'] as String;
    final type = CharmEffectType.values.firstWhere(
      (t) => t.name == raw,
      orElse: () => throw FormatException('모르는 부적 효과예요: $raw'),
    );
    final params = Map<String, Object>.of(
      json.map((k, v) => MapEntry(k, v as Object)),
    )..remove('type');
    return CharmEffect(type, params);
  }

  final CharmEffectType type;
  final Map<String, Object> params;

  /// 정수 값 읽기. 없으면 [fallback].
  int intParam(String key, [int fallback = 0]) =>
      (params[key] as num?)?.toInt() ?? fallback;

  /// 글자 값 읽기. 없으면 null.
  String? stringParam(String key) => params[key] as String?;
}

/// 부적 카드 한 장.
class Charm {
  const Charm({
    required this.id,
    required this.name,
    required this.glyph,
    required this.rarity,
    required this.text,
    required this.effects,
    this.startsUnlocked = true,
    this.empoweredText,
    this.empowered = false,
  });

  factory Charm.fromJson(Map<String, dynamic> json) => Charm(
    id: json['id'] as String,
    name: json['name'] as String,
    glyph: json['glyph'] as String,
    rarity: CharmRarity.parse(json['rarity'] as String),
    text: json['text'] as String,
    effects: [
      for (final e in json['effects'] as List<dynamic>)
        CharmEffect.fromJson(e as Map<String, dynamic>),
    ],
    startsUnlocked: !((json['locked'] as bool?) ?? false),
    empoweredText: json['empoweredText'] as String?,
  );

  /// 저장(14단계)과 테스트에서 쓰는 영어 이름.
  final String id;

  /// 화면에 보이는 이름(예: '고양이 발바닥').
  final String name;

  /// 슬롯 칸에 크게 그리는 한 글자.
  final String glyph;

  final CharmRarity rarity;

  /// 한 줄 설명(길게 누르면 보임).
  final String text;

  final List<CharmEffect> effects;

  /// 처음부터 상점에 나오는지. JSON에 "locked": true면 false.
  /// 10-1단계에서 더하는 새 25종은 locked로 두고, 16단계(명성 상점)에서 명성으로 연다.
  final bool startsUnlocked;

  /// 강화하면 바뀌는 설명(charms.json의 "empoweredText"). 강화할 수 없는 부적은 null.
  final String? empoweredText;

  /// 떠돌이 상인에게 강화받은 부적인지(11단계 '부적 강화'). 한 부적은 한 번만 강화한다.
  final bool empowered;

  /// 이 부적의 [type] 효과들.
  Iterable<CharmEffect> effectsOf(CharmEffectType type) =>
      effects.where((e) => e.type == type);

  // ───────────────────────── 부적 강화(떠돌이 상인, 11단계) ─────────────────────────
  //
  // 강화는 "부적의 이로운 수치를 1.5배"로 키운다(docs/CHARMS.md 7절).
  //   - 반올림은 0에서 먼 쪽으로(7.5 → 8, -1.5 → -2).
  //   - 대가로 붙은 나쁜 수치(흑철 모루의 비용 +2, 도박왕의 반지의 파괴 20% 같은 것)는 그대로 둔다.
  //   - 조건 값(언제 켜지는지: '+7 이상', '실패 2번')도 그대로 둔다.
  //   - 작을수록 좋은 조건(불붙은 숯의 '퍼펙트 2연속')은 1.5로 나눈다(2 → 1, 3이면 2).
  //   - 수치가 없는 부적(굵은 장갑, 별똥별 같은 켜고 끄는 효과)은 강화할 수 없다.

  /// 효과 종류마다 강화할 값 이름과 방법. 여기 없는 종류·값은 강화해도 그대로다.
  static const Map<CharmEffectType, Map<String, EmpowerRule>> empowerRules = {
    CharmEffectType.costDelta: {'value': EmpowerRule.upIfNegative},
    CharmEffectType.perfectWidth: {'percent': EmpowerRule.up},
    CharmEffectType.destroyToDown: {'perDay': EmpowerRule.up},
    CharmEffectType.payPercent: {'percent': EmpowerRule.upIfPositive},
    CharmEffectType.penaltyPercent: {'percent': EmpowerRule.upIfNegative},
    CharmEffectType.failStreakBonus: {'bonus': EmpowerRule.up},
    CharmEffectType.doubleSuccess: {'chance': EmpowerRule.up},
    CharmEffectType.dice: {'max': EmpowerRule.up},
    CharmEffectType.exactTolerance: {'levels': EmpowerRule.up},
    CharmEffectType.destroyPayout: {
      'gold': EmpowerRule.up,
      'perRun': EmpowerRule.up,
    },
    CharmEffectType.gaugeSlow: {'percent': EmpowerRule.up},
    CharmEffectType.highTargetGamble: {'success': EmpowerRule.up},
    CharmEffectType.tipMultiplier: {'factor': EmpowerRule.up},
    CharmEffectType.revive: {'perRun': EmpowerRule.up},
    CharmEffectType.firstHitBonus: {'bonus': EmpowerRule.up},
    CharmEffectType.afterHoldBonus: {'bonus': EmpowerRule.up},
    CharmEffectType.heatFaster: {'steps': EmpowerRule.up},
    CharmEffectType.deliverBonusGold: {'gold': EmpowerRule.up},
    CharmEffectType.goodWidth: {'percent': EmpowerRule.up},
    CharmEffectType.downToHoldPercent: {'percent': EmpowerRule.up},
    CharmEffectType.destroyReduceRange: {'points': EmpowerRule.up},
    CharmEffectType.shopDiscount: {'percent': EmpowerRule.up},
    CharmEffectType.dailyInterest: {
      'percent': EmpowerRule.up,
      'max': EmpowerRule.up,
    },
    CharmEffectType.extraCustomer: {'count': EmpowerRule.up},
    CharmEffectType.freeReject: {'perDay': EmpowerRule.up},
    CharmEffectType.successFlat: {'bonus': EmpowerRule.up},
    CharmEffectType.comboShield: {'streak': EmpowerRule.down},
    CharmEffectType.scrapGold: {'perLevel': EmpowerRule.up},
    CharmEffectType.undo: {'perRun': EmpowerRule.up},
  };

  /// 강화한 효과 목록. 바뀌는 값이 하나도 없으면 원래 목록과 같다.
  List<CharmEffect> get empoweredEffects => [
    for (final e in effects) _empowerEffect(e),
  ];

  static CharmEffect _empowerEffect(CharmEffect e) {
    final rules = empowerRules[e.type];
    if (rules == null) return e;
    final params = Map<String, Object>.of(e.params);
    for (final MapEntry(key: key, value: rule) in rules.entries) {
      final raw = params[key];
      if (raw is! num) continue;
      final next = rule.apply(raw.toInt());
      if (next != null) params[key] = next;
    }
    return CharmEffect(e.type, params);
  }

  /// 강화할 수 있는지: 아직 강화하지 않았고, 강화하면 바뀌는 수치가 있어야 한다.
  bool get canEmpower {
    if (empowered) return false;
    final next = empoweredEffects;
    for (var i = 0; i < effects.length; i++) {
      for (final entry in next[i].params.entries) {
        if (effects[i].params[entry.key] != entry.value) return true;
      }
    }
    return false;
  }

  /// 강화한 부적을 새로 만든다(id·이름·등급은 같고, 효과 수치와 설명만 바뀐다).
  /// 강화할 수 없으면 자기 자신을 그대로 돌려준다.
  Charm empower() {
    if (!canEmpower) return this;
    return Charm(
      id: id,
      name: name,
      glyph: glyph,
      rarity: rarity,
      text: empoweredText ?? text,
      effects: empoweredEffects,
      startsUnlocked: startsUnlocked,
      empoweredText: empoweredText,
      empowered: true,
    );
  }

  @override
  String toString() => '$name(${rarity.label})';
}

// ───────────────────────── 하드 모드 제약(17단계) ─────────────────────────

/// 제약의 무게. 하드 모드에서 부적을 살 때 그 부적 등급에 맞는 무게의 제약이 붙는다
/// (일반 → 가벼움, 희귀 → 중간, 에픽 → 무거움, 전설 → 아주 무거움. docs/CHARMS.md 4절).
enum CurseWeight {
  light('가벼운'),
  medium('중간'),
  heavy('무거운'),
  severe('아주 무거운');

  const CurseWeight(this.label);

  final String label;

  /// [rarity] 부적에 붙는 무게. 등급 순서와 무게 순서가 같다.
  static CurseWeight forRarity(CharmRarity rarity) => values[rarity.index];

  static CurseWeight parse(String raw) => values.firstWhere(
    (w) => w.name == raw,
    orElse: () => throw FormatException('모르는 제약 무게예요: $raw'),
  );
}

/// 하드 모드 제약(대가) 하나. 부적처럼 효과 목록으로 정의하고, 부적 칸 옆 따로 쌓인다.
/// 부적 계산이 부적과 제약의 효과를 함께 더하므로 새 계산 코드가 거의 필요 없다.
class Curse {
  const Curse({
    required this.id,
    required this.name,
    required this.glyph,
    required this.weight,
    required this.text,
    required this.effects,
  });

  factory Curse.fromJson(Map<String, dynamic> json) => Curse(
    id: json['id'] as String,
    name: json['name'] as String,
    glyph: json['glyph'] as String,
    weight: CurseWeight.parse(json['weight'] as String),
    text: json['text'] as String,
    effects: [
      for (final e in json['effects'] as List<dynamic>)
        CharmEffect.fromJson(e as Map<String, dynamic>),
    ],
  );

  final String id;
  final String name;

  /// 영업 화면 하트 줄 옆 작은 표시에 쓰는 한 글자.
  final String glyph;
  final CurseWeight weight;
  final String text;
  final List<CharmEffect> effects;

  @override
  String toString() => '$name(${weight.label})';
}

/// 부적 강화(1.5배) 때 값 하나를 바꾸는 방법.
enum EmpowerRule {
  /// 늘 1.5배(성공 +5%p → +8%p, 판당 1번 → 2번).
  up,

  /// 0보다 클 때만 1.5배(보수 +30% → +45%). 보수 -10% 같은 대가는 그대로.
  upIfPositive,

  /// 0보다 작을 때만 1.5배(비용 -1 → -2, 위약금 -50% → -75%). 비용 +2 같은 대가는 그대로.
  upIfNegative,

  /// 작을수록 좋은 조건 값이라 1.5로 나눈다(퍼펙트 3연속 → 2연속). 1 아래로는 안 내려간다.
  down;

  /// [value]를 바꾼 값. 이 규칙으로는 바꾸지 않는 값이면 null.
  int? apply(int value) => switch (this) {
    EmpowerRule.up => _scale(value),
    EmpowerRule.upIfPositive => value > 0 ? _scale(value) : null,
    EmpowerRule.upIfNegative => value < 0 ? _scale(value) : null,
    EmpowerRule.down => max(1, (value / 1.5).round()),
  };

  /// 1.5배 하고 0에서 먼 쪽으로 반올림한다(Dart의 round가 그렇게 한다).
  static int _scale(int value) => (value * 1.5).round();
}

/// 부적 목록 전체(charms.json).
class CharmCatalog {
  CharmCatalog({
    required List<Charm> charms,
    this.slots = 5,
    List<Curse> curses = const [],
    EventCatalog? events,
  }) : events = events ?? EventCatalog.empty,
       charms = List.unmodifiable(charms),
       curses = List.unmodifiable(curses) {
    final ids = <String>{};
    for (final c in charms) {
      if (!ids.add(c.id)) throw FormatException('부적 id가 겹쳐요: ${c.id}');
    }
  }

  /// [json]은 charms.json, [cursesJson]은 curses.json(없으면 제약 없음),
  /// [eventsJson]은 아침 사건 카드 events.json(없으면 사건 없음, 20단계).
  factory CharmCatalog.fromJson(
    Map<String, dynamic> json, [
    Map<String, dynamic>? cursesJson,
    Map<String, dynamic>? eventsJson,
  ]) => CharmCatalog(
    events: EventCatalog.fromJson(eventsJson),
    slots: (json['slots'] as int?) ?? 5,
    charms: [
      for (final c in json['charms'] as List<dynamic>)
        Charm.fromJson(c as Map<String, dynamic>),
    ],
    curses: [
      for (final c in (cursesJson?['curses'] as List<dynamic>? ?? const []))
        Curse.fromJson(c as Map<String, dynamic>),
    ],
  );

  final List<Charm> charms;

  /// 하드 모드 제약 목록(curses.json, 17단계).
  final List<Curse> curses;

  /// 아침 사건 카드 목록(events.json, 20단계). 부적과 같은 효과 종류를 써서
  /// 부적 목록과 함께 읽는다.
  final EventCatalog events;

  /// id로 제약 찾기. 없으면 null.
  Curse? curseById(String id) {
    for (final c in curses) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// 부적 슬롯 수(기획안: 5칸으로 시작).
  final int slots;

  /// id로 부적 찾기. 없으면 null.
  Charm? byId(String id) {
    for (final c in charms) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// 처음부터 열린 부적(locked가 아닌 것). 해금(16단계) 전까지 상점에 나오는 목록.
  List<Charm> get startingUnlocked =>
      charms.where((c) => c.startsUnlocked).toList();

  /// 상점에 놓을 부적 [count]장을 무작위로 고른다. [exclude]에 든 부적(이미 가진 것)은 빼고,
  /// 같은 부적은 두 번 나오지 않는다. 남은 부적이 모자라면 있는 만큼만.
  List<Charm> randomOffer(
    Random random, {
    int count = 3,
    Iterable<Charm> exclude = const [],
  }) {
    final skip = exclude.map((c) => c.id).toSet();
    final pool = charms.where((c) => !skip.contains(c.id)).toList()
      ..shuffle(random);
    return pool.take(count).toList();
  }
}

/// 파괴됐을 때 부적이 바꾼 결과.
enum DestroyRescue {
  /// 부적이 끼어들지 않았다(그냥 파괴).
  none,

  /// 고양이 발바닥: 파괴가 하락으로 바뀌었다.
  catPaw,

  /// 불사조의 재: 부서진 무기가 한 단계 아래로 되살아났다.
  phoenix,
}

/// 이번 판에 끼운 부적들과, 부적이 쓰는 횟수 기록(하루 1번, 판당 2번 같은 것).
///
/// 영업 상태([ForgeSession])가 하나를 들고 있고, 망치질 앞뒤로 이 객체에 물어본다.
/// 부적끼리 효과가 겹치면 더한다(예: 보수 +50%와 -10%가 함께면 +40%).
class CharmLoadout {
  CharmLoadout({this.slots = 5, Random? random}) : _random = random ?? Random();

  /// 끼울 수 있는 칸 수.
  final int slots;

  /// 쌍둥이 불꽃·주사위처럼 부적이 직접 굴리는 운. 강화 엔진의 난수와 따로 쓴다
  /// (부적을 끼워도 같은 시드의 강화 결과 순서가 바뀌지 않게).
  final Random _random;

  final List<Charm> _charms = [];

  /// 하드 모드에서 부적을 사며 받은 제약(17단계). 팔아도 남고 판이 끝날 때까지 간다.
  final List<Curse> _curses = [];

  /// 오늘 아침 사건 카드의 효과(20단계). 그날 하루만 붙고, 판 정보([RunState])가
  /// 날마다 새로 넣는다. 저장하지 않는다(되살릴 때 사건 기록으로 다시 넣는다).
  List<CharmEffect> dayEffects = const [];

  // 쓴 횟수 기록
  int _catPawDay = 0; // 고양이 발바닥을 마지막으로 쓴 날
  int _catPawUsedToday = 0;
  int _insuranceUsed = 0;
  int _reviveUsed = 0;
  int _failStreak = 0; // 식은 물통용: 성공 못 한 시도가 이어진 횟수
  int? _dice; // 도박사의 주사위: 다음 시도에 쓸 눈(%p). 굴리기 전이면 null.
  int _orderAttempts = 0; // 기름 먹인 숫돌: 지금 주문에서 두드린 횟수
  bool _lastWasKeep = false; // 행운의 편자: 바로 전 결과가 유지였는지
  bool _shieldArmed = false; // 불붙은 숯: 다음 시도 파괴 0%가 걸려 있는지
  int _lastAttemptDay = 0; // 덜 마른 장작: 마지막으로 두드린 날
  int _starDay = 0; // 별똥별: 반드시 성공을 마지막으로 쓴 날(24단계)
  int _undoUsed = 0; // 시간의 모래: 이번 판에 되돌린 횟수

  /// 지금 끼운 부적(왼쪽 칸부터).
  List<Charm> get charms => List.unmodifiable(_charms);

  bool get isFull => _charms.length >= openSlots;

  /// 지금 쓸 수 있는 칸 수: 칸 수 - 깨진 슬롯으로 잠긴 칸(최소 1칸).
  int get openSlots => max(1, slots - lockedSlots);

  /// 깨진 슬롯 같은 제약으로 잠긴 칸 수.
  int get lockedSlots => _sum(CharmEffectType.lockSlot, 'count', 1);

  /// 받은 제약(받은 순서).
  List<Curse> get curses => List.unmodifiable(_curses);

  bool hasCurse(String id) => _curses.any((c) => c.id == id);

  /// 제약을 하나 더한다. 이미 가진 제약이면 false.
  bool addCurse(Curse curse) {
    if (hasCurse(curse.id)) return false;
    _curses.add(curse);
    return true;
  }

  bool has(String id) => _charms.any((c) => c.id == id);

  /// 부적을 빈 칸에 끼운다. 칸이 다 찼거나 이미 가진 부적이면 false.
  bool add(Charm charm) {
    if (isFull || has(charm.id)) return false;
    _charms.add(charm);
    return true;
  }

  /// [index]번 칸의 부적을 뺀다. 빠진 부적을 돌려준다.
  Charm removeAt(int index) => _charms.removeAt(index);

  /// [index]번 칸의 부적을 강화한 부적으로 바꾼다(떠돌이 상인, 11단계).
  /// 같은 칸에 그대로 두고, 쓴 횟수 기록(하루 1번 같은 것)도 이어진다.
  /// 강화할 수 없거나 칸 번호가 틀리면 false.
  bool empowerAt(int index) {
    if (index < 0 || index >= _charms.length) return false;
    final charm = _charms[index];
    if (!charm.canEmpower) return false;
    _charms[index] = charm.empower();
    return true;
  }

  /// 부적과 제약의 [type] 효과 전부. 제약은 대부분 부적 효과의 음수 값이라 함께 더하면 된다.
  Iterable<CharmEffect> _effects(CharmEffectType type) => [
    ..._charms.expand((c) => c.effectsOf(type)),
    ..._curses.expand((c) => c.effects.where((e) => e.type == type)),
    ...dayEffects.where((e) => e.type == type),
  ];

  bool _hasEffect(CharmEffectType type) => _effects(type).isNotEmpty;

  /// [type] 효과들의 [key] 값을 모두 더한다. 같은 효과 부적 두 장은 없지만,
  /// 서로 다른 부적이 같은 효과를 가질 수 있어서(흑철 모루 + 다른 부적) 더한다.
  int _sum(CharmEffectType type, String key, [int fallback = 0]) {
    var total = 0;
    for (final e in _effects(type)) {
      total += e.intParam(key, fallback);
    }
    return total;
  }

  /// [type] 효과가 있는지. 화면과 영업 상태가 묻는다.
  bool hasEffect(CharmEffectType type) => _hasEffect(type);

  // ───────────────────────── 주문·하루 ─────────────────────────

  /// 손님 주문을 받았을 때 부른다(기름 먹인 숫돌의 '첫 망치질'을 새로 센다).
  void startOrder() => _orderAttempts = 0;

  /// 하루 손님 수에 더할 값(단골 명함).
  int get extraCustomers => _sum(CharmEffectType.extraCustomer, 'count', 1);

  /// 하루에 벌칙 없이 거절할 수 있는 횟수(대장간 고양이). 부적이 없으면 0.
  /// 기본 공짜 거절 1번과는 더하지 않고 큰 쪽을 쓴다(ForgeSession.freeRejectsPerDay):
  /// 설명이 "하루 2번까지"라서.
  int get freeRejectsPerDay => _sum(CharmEffectType.freeReject, 'perDay', 1);

  /// 하루 정산 때 [gold]에 붙는 이자(비밀 금고: 5%, 최대 30골드). 없으면 0.
  int interestFor(int gold) {
    var total = 0;
    for (final e in _effects(CharmEffectType.dailyInterest)) {
      final cap = e.intParam('max', 30);
      total += min(cap, gold * e.intParam('percent', 5) ~/ 100);
    }
    return total;
  }

  /// 상점 할인(%). 상인의 저울: 20. 90%를 넘게 깎지는 않는다.
  /// 바가지 상인(제약) 같은 음수는 값을 올린다(-20 → 20% 비싸짐).
  int get shopDiscountPercent =>
      _sum(CharmEffectType.shopDiscount, 'percent').clamp(-100, 90);

  /// 세금 징수관: 하루 정산 때 [gold]에서 내는 골드. 없으면 0.
  int taxFor(int gold) =>
      gold * _sum(CharmEffectType.dailyTax, 'percent').clamp(0, 100) ~/ 100;

  /// 빗나감 구간 배율(미끄러운 손잡이: 1.2). 제약이 없으면 1.0.
  double get missWidthFactor =>
      1 + _sum(CharmEffectType.missWidth, 'percent') / 100;

  /// 퍼펙트 연속 보너스가 없어졌는지(끊긴 흐름).
  bool get comboDisabled => _hasEffect(CharmEffectType.comboDisabled);

  /// 가혹한 주문: 보통 손님 목표에 더할 단계.
  int get targetUp => _sum(CharmEffectType.targetUp, 'levels', 1);

  /// 빗나감을 보통으로 바꾸는지(굵은 장갑).
  bool get missToNormal => _hasEffect(CharmEffectType.missToNormal);

  /// 좋음 판정 폭 배율(수습생의 메모: 1.3). 부적이 없으면 1.0.
  double get goodWidthFactor =>
      1 + _sum(CharmEffectType.goodWidth, 'percent') / 100;

  /// 퍼펙트 구간에서 표시가 느려지는지(모래시계).
  bool get perfectSlowdown => _hasEffect(CharmEffectType.perfectSlowdown);

  /// 열기 게이지가 차는 데 덜 필요한 실패 횟수(풀무: 1).
  int get heatStreakReduce => _sum(CharmEffectType.heatFaster, 'steps', 1);

  /// 퍼펙트가 몇 번 이어질 때마다 다음 시도를 지켜 주는지(불붙은 숯: 3). 없으면 null.
  int? get comboShieldEvery {
    final list = _effects(CharmEffectType.comboShield);
    if (list.isEmpty) return null;
    return max(1, list.first.intParam('streak', 3));
  }

  /// 불붙은 숯: 퍼펙트가 [perfectStreak]번 이어졌을 때 다음 시도 파괴 0%를 건다.
  /// 걸었으면 true.
  bool armShieldIfEarned(int perfectStreak) {
    final every = comboShieldEvery;
    if (every == null || perfectStreak <= 0 || perfectStreak % every != 0) {
      return false;
    }
    _shieldArmed = true;
    return true;
  }

  /// 다음 시도에 불붙은 숯 보호가 걸려 있는지.
  bool get shieldArmed => _shieldArmed;

  // ───────────────────────── 시도 전 ─────────────────────────

  /// 부적을 넣은 망치질 비용. 숯 한 줌: -1골드, 최소 1골드.
  int adjustCost(int cost) {
    var result = cost;
    var floor = 0;
    for (final e in _effects(CharmEffectType.costDelta)) {
      result += e.intParam('value');
      floor = max(floor, e.intParam('min'));
    }
    // 원래 비용이 최소보다 싸면(그럴 일은 없지만) 원래 비용을 지킨다.
    return max(result, min(cost, floor));
  }

  /// 퍼펙트 판정 폭 배율(정 맞은 모루: 1.5). 부적이 없으면 1.0.
  double get perfectWidthFactor {
    var percent = 0;
    for (final e in _effects(CharmEffectType.perfectWidth)) {
      percent += e.intParam('percent');
    }
    return 1 + percent / 100;
  }

  /// 타이밍 게이지 왕복 시간 배율(거인의 망치: 20% 느려짐 → 1/0.8 = 1.25배).
  ///
  /// "속도 20% 느려짐"을 속도 0.8배로 읽었다. 그래서 같은 거리를 가는 시간은 1.25배.
  double get gaugePeriodFactor {
    var percent = 0;
    for (final e in _effects(CharmEffectType.gaugeSlow)) {
      percent += e.intParam('percent');
    }
    if (percent == 0) return 1;
    // 성급한 게이지(제약, -15): 속도 1.15배 → 시간은 1/1.15배.
    if (percent < 0) return 100 / (100 - percent);
    return 100 / max(10, 100 - percent);
  }

  /// 퍼펙트 연속 보너스 상한을 없애는지(대장장이의 혼).
  bool get comboUncapped => _hasEffect(CharmEffectType.comboUncapped);

  /// 식은 물통: 지금 다음 시도에 붙는 성공 보정(%p). 조건이 안 되면 0.
  int get coolBonus {
    var bonus = 0;
    for (final e in _effects(CharmEffectType.failStreakBonus)) {
      if (_failStreak >= e.intParam('streak', 2)) bonus += e.intParam('bonus');
    }
    return bonus;
  }

  /// 도박사의 주사위가 있는지.
  bool get hasDice => _hasEffect(CharmEffectType.dice);

  /// 다음 시도에 쓸 주사위 눈(%p). 주사위가 없거나 아직 안 굴렸으면 null.
  int? get dice => hasDice ? _dice : null;

  /// 주사위를 아직 안 굴렸으면 굴린다(다음 시도 전에 한 번).
  /// 굴린 눈은 그 시도에 쓰일 때까지 그대로다(다시 굴려 고르기는 안 된다).
  void rollDiceIfNeeded() {
    if (!hasDice || _dice != null) return;
    final e = _effects(CharmEffectType.dice).first;
    final lo = e.intParam('min', -10);
    final hi = e.intParam('max', 10);
    _dice = lo + _random.nextInt(hi - lo + 1);
  }

  /// [targetLevel](이번에 노리는 단계)을 시도할 때 붉은 달이 더하는 (성공, 파괴) %p.
  (int, int) highTargetBonus(int targetLevel) {
    var success = 0;
    var destroy = 0;
    for (final e in _effects(CharmEffectType.highTargetGamble)) {
      if (targetLevel >= e.intParam('fromTarget', 7)) {
        success += e.intParam('success');
        destroy += e.intParam('destroy');
      }
    }
    return (success, destroy);
  }

  /// 기름 먹인 숫돌: 지금 주문의 첫 망치질이면 붙는 보정(%p).
  int get firstHitBonus =>
      _orderAttempts == 0 ? _sum(CharmEffectType.firstHitBonus, 'bonus', 5) : 0;

  /// 행운의 편자: 바로 전이 유지였으면 붙는 보정(%p). 여러 번 유지가 나와도 쌓이지 않는다.
  int get afterHoldBonus {
    if (!_lastWasKeep) return 0;
    var best = 0;
    for (final e in _effects(CharmEffectType.afterHoldBonus)) {
      best = max(best, e.intParam('bonus', 3));
    }
    return best;
  }

  /// [level]에서 시도할 때 부적이 더하는 성공 보정의 합(%p):
  /// 식은 물통 + 주사위 + 붉은 달 + 기름 먹인 숫돌 + 행운의 편자 + 흑철 모루.
  /// [day]는 오늘(덜 마른 장작의 '매일 첫 시도'를 가린다. 0이면 보지 않는다).
  int successBonus(int level, {int day = 0}) =>
      coolBonus +
      (dice ?? 0) +
      highTargetBonus(level + 1).$1 +
      firstHitBonus +
      afterHoldBonus +
      _sum(CharmEffectType.successFlat, 'bonus') +
      dailyFirstBonus(day);

  /// 덜 마른 장작: [day]의 첫 시도면 붙는 보정(%p, 음수). 아니면 0.
  int dailyFirstBonus(int day) => day > 0 && _lastAttemptDay != day
      ? _sum(CharmEffectType.dailyFirstBonus, 'bonus')
      : 0;

  /// 보정이 다 들어간 확률을 부적 규칙으로 한 번 더 바꾼다(엔진의 adjust 자리).
  ///
  /// [level]: 지금 단계, [day]: 오늘, [heatFull]: 열기 게이지가 가득 찼는지,
  /// [maxLevel]: 최고 단계(+10).
  /// 순서: 쇠사슬(하락 → 유지) → 담금질 기름(파괴 → 유지) → 불붙은 숯(파괴 0%)
  ///       → 용의 숨결·별똥별(반드시 성공).
  EnhanceOdds adjustOdds(
    EnhanceOdds odds, {
    required int level,
    required int day,
    required bool heatFull,
    int maxLevel = 10,
  }) {
    final target = level + 1;
    // 헐거운 집게(제약): 유지에서 하락으로 먼저 옮기고, 그다음 부적 보호를 적용한다.
    var result = odds.withKeepToDown(
      _sum(CharmEffectType.keepToDown, 'points'),
    );
    result = result.withDownToKeep(
      _sum(CharmEffectType.downToHoldPercent, 'percent', 50),
    );
    for (final e in _effects(CharmEffectType.destroyReduceRange)) {
      if (target >= e.intParam('fromTarget', 4) &&
          target <= e.intParam('toTarget', 6)) {
        result = result.withDestroyToKeep(e.intParam('points', 3));
      }
    }
    if (_shieldArmed) result = result.withDestroyToKeep(result.destroy);
    if (guaranteeReason(
          level: level,
          day: day,
          heatFull: heatFull,
          maxLevel: maxLevel,
        ) !=
        null) {
      return EnhanceOdds.guaranteed;
    }
    return result;
  }

  /// 이번 시도가 반드시 성공이라면 그 이유(부적 이름), 아니면 null.
  String? guaranteeReason({
    required int level,
    required int day,
    required bool heatFull,
    int maxLevel = 10,
  }) {
    final target = level + 1;
    if (target > maxLevel) return null;
    // 별똥별(24단계에서 바꿈): 매일 fromTarget 이상을 노리는 첫 시도는 반드시 성공.
    // 예전에는 '매일 첫 시도'라 +0 → +1(원래 95%)에 쓰여 전설인데도 거의 쓸모가 없었다.
    if (_starDay != day) {
      for (final e in _effects(CharmEffectType.dailyFirstGuarantee)) {
        if (target >= e.intParam('fromTarget', 1)) return '별똥별';
      }
    }
    if (heatFull) {
      for (final e in _effects(CharmEffectType.heatGuarantee)) {
        if (target <= e.intParam('maxTarget', 9)) return '용의 숨결';
      }
    }
    return null;
  }

  /// [level]에서 시도할 때 부적이 더하는 파괴 확률(%p): 붉은 달.
  int destroyBonus(int level) => highTargetBonus(level + 1).$2;

  // ───────────────────────── 시도 뒤 ─────────────────────────

  /// 시도가 끝나면 부른다. 식은 물통 횟수, 주사위, 첫 망치질, 편자, 숯 보호, 날을 정리한다.
  /// [success]: 이번 시도가 (부적 적용 뒤) 성공이었는지. [keep]: 유지였는지.
  /// [day]: 시도한 날(별똥별의 '매일 첫 시도'를 센다).
  ///
  /// [guaranteed]: 이번 시도가 부적의 '반드시 성공'이었는지. 별똥별이었으면 오늘 쓴 것으로 적는다.
  void afterAttempt({
    required bool success,
    bool keep = false,
    int day = 0,
    String? guaranteed,
  }) {
    if (guaranteed == '별똥별') _starDay = day;
    _orderAttempts++;
    _lastWasKeep = keep;
    _shieldArmed = false;
    _lastAttemptDay = day;
    final usedCool = coolBonus > 0;
    if (success || usedCool) {
      // 성공하거나, 식은 물통 보너스를 한 번 썼으면 처음부터 다시 센다
      // (보너스를 쓰고 또 실패해도, 다음 보너스는 다시 2번 실패한 뒤).
      _failStreak = 0;
    } else {
      _failStreak++;
    }
    _dice = null;
  }

  /// 성공 못 한 시도가 도박왕의 반지로 파괴가 되는지 굴린다.
  /// [baseDestroy]: 그 단계의 원래(확률표) 파괴 확률. 0이면 굴리지 않는다.
  bool rollFailToDestroy(int baseDestroy) {
    if (baseDestroy <= 0) return false;
    final chance = _sum(CharmEffectType.failToDestroy, 'chance');
    if (chance <= 0) return false;
    return _random.nextInt(100) < chance;
  }

  /// 낡은 앞치마: 하락하면 비용을 돌려받는지.
  bool get refundOnDown => _hasEffect(CharmEffectType.refundOnDown);

  /// 연금술사의 돌: [level]에서 파괴됐을 때 받는 골드. 없으면 0.
  int scrapGoldFor(int level) =>
      level * _sum(CharmEffectType.scrapGold, 'perLevel', 10);

  /// 시간의 모래: 이번 판에 남은 되돌리기 횟수.
  int get undoLeft =>
      max(0, _sum(CharmEffectType.undo, 'perRun', 1) - _undoUsed);

  /// 되돌리기를 한 번 쓴다.
  void useUndo() => _undoUsed++;

  /// 되돌리기용으로 지금 사용 기록을 적어 둔다(되돌리기 횟수와 부적 목록은 빼고).
  LoadoutMemo memo() => LoadoutMemo._(
    catPawDay: _catPawDay,
    catPawUsedToday: _catPawUsedToday,
    insuranceUsed: _insuranceUsed,
    reviveUsed: _reviveUsed,
    failStreak: _failStreak,
    dice: _dice,
    orderAttempts: _orderAttempts,
    lastWasKeep: _lastWasKeep,
    shieldArmed: _shieldArmed,
    lastAttemptDay: _lastAttemptDay,
    starDay: _starDay,
  );

  // ───────────────────────── 자동 저장(14단계) ─────────────────────────

  /// 저장용 값: 끼운 부적(id, 강화 여부)과 쓴 횟수 기록 전부.
  /// 부적의 효과 수치는 저장하지 않는다(불러올 때 charms.json에서 다시 만든다).
  Map<String, Object?> toSave() => {
    'charms': [
      for (final c in _charms) {'id': c.id, 'empowered': c.empowered},
    ],
    'catPawDay': _catPawDay,
    'catPawUsedToday': _catPawUsedToday,
    'insuranceUsed': _insuranceUsed,
    'reviveUsed': _reviveUsed,
    'failStreak': _failStreak,
    'dice': _dice,
    'orderAttempts': _orderAttempts,
    'lastWasKeep': _lastWasKeep,
    'shieldArmed': _shieldArmed,
    'lastAttemptDay': _lastAttemptDay,
    'starDay': _starDay,
    'undoUsed': _undoUsed,
    'curses': [for (final c in _curses) c.id],
  };

  /// [toSave]로 저장한 값을 되살린다. [catalog]에 없는 부적 id는 건너뛴다
  /// (나중 버전에서 부적이 빠져도 저장 파일 때문에 앱이 멈추지 않게).
  void loadSave(Map<String, Object?> json, CharmCatalog catalog) {
    _charms.clear();
    _curses.clear();
    // 제약을 먼저 되살린다(깨진 슬롯이 있으면 칸 수가 줄어서).
    for (final id in (json['curses'] as List? ?? const [])) {
      final curse = catalog.curseById(id as String);
      if (curse != null) addCurse(curse);
    }
    for (final raw in (json['charms'] as List? ?? const [])) {
      final m = raw as Map;
      final base = catalog.byId(m['id'] as String);
      if (base == null || has(base.id) || isFull) continue;
      final empowered = (m['empowered'] as bool? ?? false) && base.canEmpower;
      _charms.add(empowered ? base.empower() : base);
    }
    int i(String k) => (json[k] as num?)?.toInt() ?? 0;
    _catPawDay = i('catPawDay');
    _catPawUsedToday = i('catPawUsedToday');
    _insuranceUsed = i('insuranceUsed');
    _reviveUsed = i('reviveUsed');
    _failStreak = i('failStreak');
    _dice = (json['dice'] as num?)?.toInt();
    _orderAttempts = i('orderAttempts');
    _lastWasKeep = json['lastWasKeep'] as bool? ?? false;
    _shieldArmed = json['shieldArmed'] as bool? ?? false;
    _lastAttemptDay = i('lastAttemptDay');
    // 옛 저장 파일에는 없다: 예전 별똥별은 '마지막으로 두드린 날'을 썼으니 그 값으로 읽는다.
    _starDay = (json['starDay'] as num?)?.toInt() ?? _lastAttemptDay;
    _undoUsed = i('undoUsed');
  }

  /// [memo] 때의 사용 기록으로 돌아간다.
  void restore(LoadoutMemo memo) {
    _catPawDay = memo.catPawDay;
    _catPawUsedToday = memo.catPawUsedToday;
    _insuranceUsed = memo.insuranceUsed;
    _reviveUsed = memo.reviveUsed;
    _failStreak = memo.failStreak;
    _dice = memo.dice;
    _orderAttempts = memo.orderAttempts;
    _lastWasKeep = memo.lastWasKeep;
    _shieldArmed = memo.shieldArmed;
    _lastAttemptDay = memo.lastAttemptDay;
    _starDay = memo.starDay;
  }

  /// 성공했을 때 쌍둥이 불꽃으로 한 단계 더 오르는지 굴린다.
  bool rollDoubleSuccess() {
    var chance = 0;
    for (final e in _effects(CharmEffectType.doubleSuccess)) {
      chance += e.intParam('chance');
    }
    if (chance <= 0) return false;
    return _random.nextInt(100) < chance;
  }

  /// [day]일째에 무기가 파괴됐을 때, 부적이 막아 주는지 확인하고 횟수를 쓴다.
  /// 순서: 고양이 발바닥(하루 1번) → 불사조의 재(판당 1번).
  ///
  /// [target]: 파괴된 시도가 노리던 단계. 고양이 발바닥은 maxTarget까지만 막는다(24단계:
  /// 일반 30골드인데 기사·왕실 주문까지 매일 막아 줘서 전설 불사조의 재보다 셌다).
  DestroyRescue rescueDestroy(int day, {int target = 1}) {
    if (_catPawDay != day) {
      _catPawDay = day;
      _catPawUsedToday = 0;
    }
    var catLimit = 0;
    for (final e in _effects(CharmEffectType.destroyToDown)) {
      if (target <= e.intParam('maxTarget', 10)) {
        catLimit += e.intParam('perDay', 1);
      }
    }
    if (_catPawUsedToday < catLimit) {
      _catPawUsedToday++;
      return DestroyRescue.catPaw;
    }
    var reviveLimit = 0;
    for (final e in _effects(CharmEffectType.revive)) {
      reviveLimit += e.intParam('perRun', 1);
    }
    if (_reviveUsed < reviveLimit) {
      _reviveUsed++;
      return DestroyRescue.phoenix;
    }
    return DestroyRescue.none;
  }

  /// 파괴로 주문이 끝날 때 녹슨 보험증서가 주는 골드. 없거나 다 썼으면 null(위약금을 낸다).
  int? takeDestroyPayout() {
    var limit = 0;
    var gold = 0;
    for (final e in _effects(CharmEffectType.destroyPayout)) {
      limit += e.intParam('perRun', 2);
      gold = max(gold, e.intParam('gold'));
    }
    if (_insuranceUsed >= limit) return null;
    _insuranceUsed++;
    return gold;
  }

  /// 녹슨 보험증서를 이번 판에 몇 번 더 쓸 수 있는지.
  int get insuranceLeft {
    var limit = 0;
    for (final e in _effects(CharmEffectType.destroyPayout)) {
      limit += e.intParam('perRun', 2);
    }
    return max(0, limit - _insuranceUsed);
  }

  // ───────────────────────── 돈 계산 ─────────────────────────

  /// [order]의 보수(부적 반영). 단골 장부(동네 주민 +50%), 사채업자의 도장(-10%).
  int payFor(Order order) {
    var percent = 0;
    for (final e in _effects(CharmEffectType.payPercent)) {
      final only = e.stringParam('customer');
      if (only != null && only != order.kind.name) continue;
      percent += e.intParam('percent');
    }
    return max(0, (order.pay * (100 + percent) / 100).round());
  }

  /// [order]의 위약금(부적 반영). 사채업자의 도장: -50%.
  /// customer가 있으면 그 손님에게만(왕의 서약: 왕실 주문 위약금 2배).
  int penaltyFor(Order order) {
    var percent = 0;
    for (final e in _effects(CharmEffectType.penaltyPercent)) {
      final only = e.stringParam('customer');
      if (only != null && only != order.kind.name) continue;
      percent += e.intParam('percent');
    }
    return max(0, (order.penalty * (100 + percent) / 100).round());
  }

  /// [order]의 초과 단계당 팁(부적 반영). 황금 집게: 2배.
  ///
  /// 팁은 기획안대로 '원래 보수 × 팁 비율'로 세고, 그 뒤에 배율을 곱한다.
  int tipPerLevelFor(Order order) {
    var factor = 1;
    for (final e in _effects(CharmEffectType.tipMultiplier)) {
      factor *= e.intParam('factor', 1);
    }
    // 짠 손님(제약): 팁 -20%. 0 아래로는 내려가지 않는다.
    final percent = _sum(CharmEffectType.tipPercent, 'percent');
    final tip = order.tipPerLevel * factor;
    if (percent == 0) return tip;
    return max(0, (tip * (100 + percent) / 100).round());
  }

  /// 파괴로 끝난 [order]의 위약금: 보통 위약금 × 피의 계약 배율(제약).
  int destroyPenaltyFor(Order order) {
    var factor = 1;
    for (final e in _effects(CharmEffectType.destroyPenaltyFactor)) {
      factor *= max(1, e.intParam('factor', 2));
    }
    return penaltyFor(order) * factor;
  }

  /// 납품할 때마다 더 받는 골드(동전 주머니).
  int get deliverBonus => _sum(CharmEffectType.deliverBonusGold, 'gold', 5);

  /// [level]에서 [order]를 납품하면 받는 돈(부적 반영 보수 + 팁 + 동전 주머니).
  int payoutAt(Order order, int level) =>
      payFor(order) +
      max(0, level - order.target) * tipPerLevelFor(order) +
      deliverBonus;

  /// 수집가 주문 '정확히' 조건의 허용 폭(정밀 저울: ±1). 수집가는 16단계에서 쓴다.
  int get exactTolerance {
    var levels = 0;
    for (final e in _effects(CharmEffectType.exactTolerance)) {
      levels += e.intParam('levels');
    }
    return levels;
  }
}

/// 되돌리기(시간의 모래)용으로 적어 둔 부적 사용 기록. [CharmLoadout.memo]가 만든다.
class LoadoutMemo {
  const LoadoutMemo._({
    required this.catPawDay,
    required this.catPawUsedToday,
    required this.insuranceUsed,
    required this.reviveUsed,
    required this.failStreak,
    required this.dice,
    required this.orderAttempts,
    required this.lastWasKeep,
    required this.shieldArmed,
    required this.lastAttemptDay,
    required this.starDay,
  });

  final int catPawDay;
  final int catPawUsedToday;
  final int insuranceUsed;
  final int reviveUsed;
  final int failStreak;
  final int? dice;
  final int orderAttempts;
  final bool lastWasKeep;
  final bool shieldArmed;
  final int lastAttemptDay;
  final int starDay;
}
