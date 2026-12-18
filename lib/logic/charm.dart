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

import 'dart:math';

import 'customer.dart';

/// 부적 등급. 상점 가격(10단계)도 등급을 따른다(기획안: 일반 30, 희귀 60, 전설 120).
enum CharmRarity {
  common('일반', 30),
  rare('희귀', 60),
  legendary('전설', 120);

  const CharmRarity(this.label, this.price);

  final String label;

  /// 상점 가격(골드). 10단계 상점에서 쓴다.
  final int price;

  static CharmRarity parse(String raw) => switch (raw) {
    'common' => CharmRarity.common,
    'rare' => CharmRarity.rare,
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

  /// 이 부적의 [type] 효과들.
  Iterable<CharmEffect> effectsOf(CharmEffectType type) =>
      effects.where((e) => e.type == type);

  @override
  String toString() => '$name(${rarity.label})';
}

/// 부적 목록 전체(charms.json).
class CharmCatalog {
  CharmCatalog({required List<Charm> charms, this.slots = 5})
    : charms = List.unmodifiable(charms) {
    final ids = <String>{};
    for (final c in charms) {
      if (!ids.add(c.id)) throw FormatException('부적 id가 겹쳐요: ${c.id}');
    }
  }

  factory CharmCatalog.fromJson(Map<String, dynamic> json) => CharmCatalog(
    slots: (json['slots'] as int?) ?? 5,
    charms: [
      for (final c in json['charms'] as List<dynamic>)
        Charm.fromJson(c as Map<String, dynamic>),
    ],
  );

  final List<Charm> charms;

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

  // 쓴 횟수 기록
  int _catPawDay = 0; // 고양이 발바닥을 마지막으로 쓴 날
  int _catPawUsedToday = 0;
  int _insuranceUsed = 0;
  int _reviveUsed = 0;
  int _failStreak = 0; // 식은 물통용: 성공 못 한 시도가 이어진 횟수
  int? _dice; // 도박사의 주사위: 다음 시도에 쓸 눈(%p). 굴리기 전이면 null.

  /// 지금 끼운 부적(왼쪽 칸부터).
  List<Charm> get charms => List.unmodifiable(_charms);

  bool get isFull => _charms.length >= slots;

  bool has(String id) => _charms.any((c) => c.id == id);

  /// 부적을 빈 칸에 끼운다. 칸이 다 찼거나 이미 가진 부적이면 false.
  bool add(Charm charm) {
    if (isFull || has(charm.id)) return false;
    _charms.add(charm);
    return true;
  }

  /// [index]번 칸의 부적을 뺀다. 빠진 부적을 돌려준다.
  Charm removeAt(int index) => _charms.removeAt(index);

  Iterable<CharmEffect> _effects(CharmEffectType type) =>
      _charms.expand((c) => c.effectsOf(type));

  bool _hasEffect(CharmEffectType type) => _effects(type).isNotEmpty;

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
    if (percent <= 0) return 1;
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

  /// [level]에서 시도할 때 부적이 더하는 성공 보정의 합(%p): 식은 물통 + 주사위 + 붉은 달.
  int successBonus(int level) =>
      coolBonus + (dice ?? 0) + highTargetBonus(level + 1).$1;

  /// [level]에서 시도할 때 부적이 더하는 파괴 확률(%p): 붉은 달.
  int destroyBonus(int level) => highTargetBonus(level + 1).$2;

  // ───────────────────────── 시도 뒤 ─────────────────────────

  /// 시도가 끝나면 부른다. 식은 물통 횟수와 주사위를 정리한다.
  /// [success]: 이번 시도가 (부적 적용 뒤) 성공이었는지.
  void afterAttempt({required bool success}) {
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
  DestroyRescue rescueDestroy(int day) {
    if (_catPawDay != day) {
      _catPawDay = day;
      _catPawUsedToday = 0;
    }
    var catLimit = 0;
    for (final e in _effects(CharmEffectType.destroyToDown)) {
      catLimit += e.intParam('perDay', 1);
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
  int penaltyFor(Order order) {
    var percent = 0;
    for (final e in _effects(CharmEffectType.penaltyPercent)) {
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
    return order.tipPerLevel * factor;
  }

  /// [level]에서 [order]를 납품하면 받는 돈(부적 반영 보수 + 팁).
  int payoutAt(Order order, int level) =>
      payFor(order) + max(0, level - order.target) * tipPerLevelFor(order);

  /// 수집가 주문 '정확히' 조건의 허용 폭(정밀 저울: ±1). 수집가는 16단계에서 쓴다.
  int get exactTolerance {
    var levels = 0;
    for (final e in _effects(CharmEffectType.exactTolerance)) {
      levels += e.intParam('levels');
    }
    return levels;
  }
}
