// 아침 사건 카드(20단계).
//
// 하루를 시작할 때 사건 카드 한 장이 나온다. 사건은 그날 하루만 효과가 있다.
// 사건 내용은 부적·제약처럼 데이터 파일(assets/data/events.json)에 있고,
// 효과는 부적과 같은 효과 종류([CharmEffectType])를 그대로 쓴다.
// 그래서 새 사건을 넣을 때 코드를 고칠 필요 없이 JSON에 한 줄만 더하면 된다.
//
// 고르는 사건(세금 징수관처럼 "골드 10% 내기 / 평판 -1")은 [DayEvent.options]가 있고,
// 둘 중 하나를 골라야 그날 영업을 시작할 수 있다.
//
// 순수 Dart 코드라 Flutter 없이 테스트할 수 있다.

import 'dart:math';

import 'charm.dart';

/// 사건의 느낌. 카드 테두리 색을 정한다.
enum EventTone {
  good,
  bad,
  choice,
  calm;

  /// JSON 글자를 읽는다. 없거나 모르는 글자면 [calm].
  static EventTone parse(String? raw) =>
      values.firstWhere((t) => t.name == raw, orElse: () => calm);
}

/// 고르는 사건의 선택지 하나.
class DayEventOption {
  const DayEventOption({
    required this.label,
    required this.text,
    this.gold = 0,
    this.goldPercent = 0,
    this.reputation = 0,
    this.effects = const [],
  });

  factory DayEventOption.fromJson(Map<String, dynamic> json) => DayEventOption(
    label: json['label'] as String,
    text: json['text'] as String,
    gold: (json['gold'] as num?)?.toInt() ?? 0,
    goldPercent: (json['goldPercent'] as num?)?.toInt() ?? 0,
    reputation: (json['reputation'] as num?)?.toInt() ?? 0,
    effects: [
      for (final e in (json['effects'] as List<dynamic>? ?? const []))
        CharmEffect.fromJson(e as Map<String, dynamic>),
    ],
  );

  /// 버튼 글자. 예) "세금 내기".
  final String label;

  /// 버튼 아래 설명. 예) "가진 골드의 10%를 내요".
  final String text;

  /// 고르면 바로 더하는(음수면 내는) 골드.
  final int gold;

  /// 고르면 바로 더하는(음수면 내는) 가진 골드의 %.
  final int goldPercent;

  /// 고르면 바로 더하는(음수면 잃는) 평판 하트.
  final int reputation;

  /// 고르면 그날 하루 붙는 효과.
  final List<CharmEffect> effects;

  /// 가진 골드 [gold]일 때 이 선택지로 바뀌는 골드(음수면 내는 골드).
  /// 가진 골드보다 많이 내지는 않는다(%는 내림해서 낸다).
  int goldChangeFor(int goldNow) {
    var change = gold;
    if (goldPercent != 0) change += (goldNow * goldPercent / 100).truncate();
    return max(-goldNow, change);
  }
}

/// 아침 사건 카드 한 장.
class DayEvent {
  const DayEvent({
    required this.id,
    required this.name,
    required this.icon,
    required this.text,
    this.tone = EventTone.calm,
    this.minDay = 1,
    this.weight = 1,
    this.effects = const [],
    this.options = const [],
  });

  factory DayEvent.fromJson(Map<String, dynamic> json) => DayEvent(
    id: json['id'] as String,
    name: json['name'] as String,
    icon: json['icon'] as String,
    text: json['text'] as String,
    tone: EventTone.parse(json['tone'] as String?),
    minDay: (json['minDay'] as num?)?.toInt() ?? 1,
    weight: (json['weight'] as num?)?.toInt() ?? 1,
    effects: [
      for (final e in (json['effects'] as List<dynamic>? ?? const []))
        CharmEffect.fromJson(e as Map<String, dynamic>),
    ],
    options: [
      for (final o in (json['options'] as List<dynamic>? ?? const []))
        DayEventOption.fromJson(o as Map<String, dynamic>),
    ],
  );

  final String id;
  final String name;

  /// 코드로 그리는 그림 이름(lib/ui/event_card.dart). 모르는 이름이면 기본 그림.
  final String icon;

  /// 카드에 쓰는 설명 한두 줄.
  final String text;

  /// 좋은 일인지 나쁜 일인지(카드 테두리 색).
  final EventTone tone;

  /// 이 사건이 나올 수 있는 가장 이른 날. 1일째는 규칙을 익히는 날이라
  /// 나쁜 사건은 2일째부터 나오게 한다.
  final int minDay;

  /// 뽑힐 비중(클수록 자주 나온다).
  final int weight;

  /// 그날 하루 붙는 효과(고르는 사건이면 보통 비어 있다).
  final List<CharmEffect> effects;

  /// 고르는 사건의 선택지. 비어 있으면 고르지 않는 사건이다.
  final List<DayEventOption> options;

  /// 둘 중 하나를 골라야 하는 사건인지.
  bool get hasChoice => options.isNotEmpty;

  @override
  String toString() => name;
}

/// 사건 카드 목록(events.json).
class EventCatalog {
  EventCatalog(List<DayEvent> events) : events = List.unmodifiable(events) {
    final ids = <String>{};
    for (final e in events) {
      if (!ids.add(e.id)) throw FormatException('사건 id가 겹쳐요: ${e.id}');
    }
  }

  factory EventCatalog.fromJson(Map<String, dynamic>? json) => EventCatalog([
    for (final e in (json?['events'] as List<dynamic>? ?? const []))
      DayEvent.fromJson(e as Map<String, dynamic>),
  ]);

  /// 사건이 하나도 없는 목록(사건 파일을 못 읽었거나 테스트).
  static final EventCatalog empty = EventCatalog(const []);

  final List<DayEvent> events;

  DayEvent? byId(String id) {
    for (final e in events) {
      if (e.id == id) return e;
    }
    return null;
  }

  /// [day]일째 사건 한 장을 뽑는다. 비중([DayEvent.weight])대로 뽑고,
  /// 이번 판에 이미 나온 사건([seen])은 될 수 있으면 다시 뽑지 않는다
  /// (나올 수 있는 사건을 다 봤으면 다시 나온다). 나올 사건이 없으면 null.
  DayEvent? draw(int day, {Set<String> seen = const {}, Random? random}) {
    final able = [
      for (final e in events)
        if (e.minDay <= day && e.weight > 0) e,
    ];
    if (able.isEmpty) return null;
    final fresh = [
      for (final e in able)
        if (!seen.contains(e.id)) e,
    ];
    final pool = fresh.isEmpty ? able : fresh;
    final total = pool.fold<int>(0, (sum, e) => sum + e.weight);
    var roll = (random ?? Random()).nextInt(total);
    for (final e in pool) {
      roll -= e.weight;
      if (roll < 0) return e;
    }
    return pool.last;
  }
}
