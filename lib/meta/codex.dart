// 도감(21단계): 판을 넘어 남는 수집 기록.
//
// 기획안: "무기 도감: 무기 종류마다 +10을 처음 납품하면 등록되고 명성 보너스를 준다."
// 그 밖에 만난 손님, 가져 본 부적, 겪은 아침 사건도 함께 모은다(빈칸이 채워지는 재미).
//
// 판이 끝날 때([Profile.finishRun]) 그 판의 기록을 한 번에 훑어 도감에 더한다.
// 이 파일은 규칙만 안다(화면·파일 없음). 저장은 Profile이 profile.json에 함께 넣는다.

import 'dart:math';

import '../logic/customer.dart';
import '../logic/forge_session.dart';
import '../logic/run_state.dart';
import '../logic/weapon.dart';

/// 도감 규칙 숫자. 처음 값이고 24단계(밸런스 조정)에서 다시 본다.
class CodexRules {
  CodexRules._();

  /// 무기 종류마다 +10을 처음 납품했을 때 주는 명성.
  static const int legendBonus = 30;

  /// 무기 5종을 모두 전설로 등록했을 때 한 번 더 주는 명성.
  static const int allLegendsBonus = 50;

  /// 전설로 등록되는 단계.
  static const int legendLevel = 10;
}

/// 판 하나가 도감에 새로 더한 것(결과 화면에 보여 준다).
class CodexUpdate {
  const CodexUpdate({
    this.newLegends = const [],
    this.newWeapons = const [],
    this.newCustomers = const [],
    this.newCharms = 0,
    this.newEvents = 0,
    this.completedLegends = false,
  });

  /// 이번 판에 처음 +10을 납품한 무기 종류(명성 보너스).
  final List<WeaponKind> newLegends;

  /// 이번 판에 처음 납품한 무기 종류.
  final List<WeaponKind> newWeapons;

  /// 이번 판에 처음 만난 손님 종류.
  final List<CustomerKind> newCustomers;

  /// 새로 기록한 부적과 사건 수.
  final int newCharms;
  final int newEvents;

  /// 이번 판으로 무기 5종 전설을 모두 모았는지.
  final bool completedLegends;

  /// 도감으로 얻는 명성(전설 등록 보너스 + 다 모은 보너스).
  int get fameBonus =>
      newLegends.length * CodexRules.legendBonus +
      (completedLegends ? CodexRules.allLegendsBonus : 0);

  /// 새로 채운 칸이 하나라도 있는지.
  bool get isEmpty =>
      newLegends.isEmpty &&
      newWeapons.isEmpty &&
      newCustomers.isEmpty &&
      newCharms == 0 &&
      newEvents == 0;

  /// 결과 화면 한 줄. 예) "도감 새 기록: 전설의 검 · 손님 1 · 부적 3"
  String summary() {
    final parts = [
      for (final k in newLegends) '전설의 ${k.label}',
      if (newWeapons.isNotEmpty) '무기 ${newWeapons.length}',
      if (newCustomers.isNotEmpty) '손님 ${newCustomers.length}',
      if (newCharms > 0) '부적 $newCharms',
      if (newEvents > 0) '사건 $newEvents',
    ];
    return '도감 새 기록: ${parts.join(' · ')}';
  }
}

/// 도감 기록.
class Codex {
  /// 무기 종류마다 가장 높게 납품한 단계(납품한 적이 있는 종류만).
  final Map<WeaponKind, int> _bestDelivered = {};

  /// 손님 종류마다 만난 횟수(거절한 손님도 만난 것으로 센다).
  final Map<CustomerKind, int> _customersMet = {};

  /// 가져 본 부적 id.
  final Set<String> _charms = {};

  /// 겪은 아침 사건 id.
  final Set<String> _events = {};

  int? bestDelivered(WeaponKind kind) => _bestDelivered[kind];

  /// [kind]를 +10으로 납품해 전설로 등록했는지.
  bool isLegend(WeaponKind kind) =>
      (_bestDelivered[kind] ?? -1) >= CodexRules.legendLevel;

  int get legendCount => WeaponKind.values.where(isLegend).length;

  int customerCount(CustomerKind kind) => _customersMet[kind] ?? 0;
  bool hasMet(CustomerKind kind) => customerCount(kind) > 0;

  bool hasCharm(String id) => _charms.contains(id);
  bool hasEvent(String id) => _events.contains(id);
  int get charmCount => _charms.length;
  int get eventCount => _events.length;

  /// 끝난 판 하나를 도감에 더하고, 새로 채운 것을 돌려준다.
  CodexUpdate recordRun(RunState run) => record(
    records: run.session?.records ?? const [],
    charmIds: [
      ...?run.session?.charms.charms.map((c) => c.id),
      ...run.charmsSeen,
    ],
    eventIds: run.eventIdsSeen,
  );

  /// [recordRun]의 속 내용. 판 없이 테스트할 수 있게 값으로 받는다.
  CodexUpdate record({
    required Iterable<OrderRecord> records,
    Iterable<String> charmIds = const [],
    Iterable<String> eventIds = const [],
  }) {
    final legendsBefore = legendCount;
    final newLegends = <WeaponKind>[];
    final newWeapons = <WeaponKind>[];
    final newCustomers = <CustomerKind>[];

    for (final r in records) {
      // 만난 손님
      final kind = r.order.kind;
      if (!hasMet(kind) && !newCustomers.contains(kind)) newCustomers.add(kind);
      _customersMet[kind] = customerCount(kind) + 1;

      // 납품한 무기
      if (r.outcome != OrderOutcome.delivered) continue;
      final w = r.order.weapon;
      final before = _bestDelivered[w];
      if (before == null && !newWeapons.contains(w)) newWeapons.add(w);
      final wasLegend = isLegend(w);
      _bestDelivered[w] = max(before ?? r.level, r.level);
      if (!wasLegend && isLegend(w)) newLegends.add(w);
    }

    var newCharms = 0;
    for (final id in charmIds) {
      if (_charms.add(id)) newCharms++;
    }
    var newEvents = 0;
    for (final id in eventIds) {
      if (_events.add(id)) newEvents++;
    }

    final all = WeaponKind.values.length;
    return CodexUpdate(
      newLegends: newLegends,
      newWeapons: newWeapons,
      newCustomers: newCustomers,
      newCharms: newCharms,
      newEvents: newEvents,
      completedLegends: legendsBefore < all && legendCount == all,
    );
  }

  // ───────────────────── 저장 ─────────────────────

  Map<String, Object?> toSave() => {
    'weapons': {for (final e in _bestDelivered.entries) e.key.name: e.value},
    'customers': {for (final e in _customersMet.entries) e.key.name: e.value},
    'charms': _charms.toList(),
    'events': _events.toList(),
  };

  /// 저장 값을 되살린다. 모르는 이름(빠진 무기·손님 종류)은 건너뛴다.
  void loadSave(Map<String, Object?>? json) {
    reset();
    if (json == null) return;
    for (final e in ((json['weapons'] as Map?) ?? const {}).entries) {
      final k = WeaponKind.values.asNameMap()[e.key];
      if (k != null) _bestDelivered[k] = (e.value as num).toInt();
    }
    for (final e in ((json['customers'] as Map?) ?? const {}).entries) {
      final k = CustomerKind.values.asNameMap()[e.key];
      if (k != null) _customersMet[k] = (e.value as num).toInt();
    }
    _charms.addAll(((json['charms'] as List?) ?? const []).cast<String>());
    _events.addAll(((json['events'] as List?) ?? const []).cast<String>());
  }

  void reset() {
    _bestDelivered.clear();
    _customersMet.clear();
    _charms.clear();
    _events.clear();
  }
}
