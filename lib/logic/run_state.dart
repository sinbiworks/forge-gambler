import 'dart:math';

import '../meta/upgrades.dart';
import 'charm.dart';
import 'charm_shop.dart';
import 'day_event.dart';
import 'enhance_engine.dart';
import 'enhance_table.dart';
import 'forge_session.dart';
import 'run_plan.dart';
import 'tutorial.dart';

/// 한 판을 어떤 규칙으로 할지. 모드 선택 화면에서 고른다.
///
/// [days]는 한 판이 며칠인지. null이면 끝이 없다(무한 모드).
/// 하드 모드는 부적을 살 때마다 제약이 붙는다(17단계). 무한 모드는 끝이 없고 날마다
/// 난이도가 오르며, 상점이 무작위 진열이다(18단계).
enum RunMode {
  normal('일반 모드', 5),
  hard('하드 모드', 5),
  endless('무한 모드', null);

  const RunMode(this.label, this.days);

  final String label;
  final int? days;
}

/// 지금 진행 중인 한 판의 상태: 모드, 며칠째인지, 대장간 영업 상태.
///
/// 화면을 옮겨 다녀도(영업 → 하루 정산 → 상점 → 다음 날 영업) 같은 객체를
/// 넘겨주기 때문에 골드와 무기가 이어진다. 화면은 이 객체를 읽고 쓰기만 한다.
/// 자동 저장(14단계)은 [RunSave]가 이 객체를 JSON 하나로 바꿔 저장한다.
class RunState {
  RunState({
    this.mode = RunMode.normal,
    ForgeSession? session,
    RunPerks perks = RunPerks.none,
  }) // 이름 있는 매개변수는 _로 시작할 수 없어서 따로 넘긴다.
    // ignore: prefer_initializing_formals
    : _perks = perks {
    _reputation = maxReputation;
    this.session = session;
  }

  /// 명성 상점의 영구 강화와 해금을 이 판에 적용한 값(16단계).
  /// 새 판의 영업 화면이 처음 열릴 때([applyPerks]) 정하고, 판 저장에 함께 넣는다
  /// (판 도중에 명성 상점에서 더 사도 진행 중인 판은 바뀌지 않는다).
  RunPerks get perks => _perks;
  RunPerks _perks;

  /// 새 판에 영구 강화를 적용한다. 영업 상태를 끼우기 전에 부른다.
  void applyPerks(RunPerks perks) {
    _perks = perks;
    _reputation = maxReputation;
    _shop = null; // 해금 목록이 바뀌었으니 상점을 새로 만든다.
  }

  /// 이 판의 평판 하트 최대치(기본 3, 믿음직한 간판이면 4).
  int get maxReputation => startReputation + perks.extraHearts;

  final RunMode mode;

  /// 튜토리얼 판인지(23단계). 처음 하는 판이면 1일째 손님 셋이 한 줄씩 가르친다.
  /// 영업 화면이 새 판을 열 때 명성 기록을 보고 정하고, 판 저장에 함께 넣는다.
  bool tutorial = false;

  /// 지금 카운터에 있는 손님이 할 튜토리얼 한 줄. 없으면 null.
  String? get tutorialLine {
    final s = session;
    if (s == null || (s.offer == null && s.order == null)) return null;
    return Tutorial.lineFor(
      active: tutorial,
      today: day,
      customerNumber: s.customersSeenToday,
    );
  }

  /// 지금 며칠째인지. 1일부터 시작한다.
  int day = 1;

  /// 영업 화면이 처음 열릴 때 확률표를 읽어 만든다. 다음 날에도 같은 것을 쓴다.
  /// 영업 상태를 끼우면, 그 전에 바뀐 평판을 영업 상태로 옮긴다.
  ForgeSession? get session => _session;
  set session(ForgeSession? value) {
    // 같은 영업 상태를 다시 끼우면(다음 날 영업 화면) 아무것도 옮기지 않는다.
    // 옮기면 영업 중에 잃은 하트가 되살아난다.
    if (identical(value, _session)) return;
    final old = _session;
    if (old != null) _reputation = old.reputation;
    _session = value;
    if (value != null) {
      value.maxReputation = maxReputation;
      value.successBonus = perks.successBonus;
      value.reputation = _reputation;
    }
  }

  ForgeSession? _session;

  /// 화면 맨 위에 보여 줄 일차 글자. 무한 모드는 끝이 없으니 "N일째"로 쓴다.
  String get dayLabel => mode.days == null ? '$day일째' : '$day/${mode.days}일';

  /// 이 판의 구성(날마다 손님 수·비중, 떠돌이 상인, 왕실 주문). 영업 화면이
  /// 영업 상태([session])를 만들 때 넘겨준다.
  RunPlan get plan => switch (mode) {
    RunMode.normal || RunMode.hard => RunPlan.standard,
    RunMode.endless => RunPlan.endless,
  };

  /// 오늘 영업 구성.
  DayPlan get todayPlan => plan.dayPlan(day);

  /// 평판 하트. 기획안: 판을 하트 3개로 시작하고, 0이 되면 폐업, 판이 끝난다.
  ///
  /// 실제 값은 영업 상태([ForgeSession.reputation])에 있다. 영업 중 파괴·포기·
  /// 두 번째 거절의 -1을 그쪽이 바로 반영하기 때문이다. 이 판 정보는 떠돌이 상인
  /// (-1)과 왕실 주문(판 끝 +1/-1)을 반영할 때 같은 값을 읽고 쓴다.
  int get reputation => _session?.reputation ?? _reputation;
  set reputation(int value) {
    _reputation = value;
    _session?.reputation = value;
  }

  late int _reputation;

  /// 판을 시작할 때 평판 하트 수.
  static const int startReputation = ForgeSession.startReputation;

  /// 평판 하트를 다 잃어 대장간 문을 닫았는지(폐업). 그러면 판이 실패로 끝난다.
  bool get isClosed => reputation <= 0;

  /// 폐업했을 때 결과 화면에 보여 줄 까닭.
  static const String closedReason = '평판 하트를 모두 잃어 대장간 문을 닫았어요';

  // ───────────────────────── 매일 임대료(19단계) ─────────────────────────
  //
  // 하루 정산 때 대장간 임대료를 낸다. 임대료는 날마다 오른다(run_plan.dart의 [DayPlan.rent]).
  // 가진 골드가 모자라면 대장간에서 쫓겨나고, 그 판은 실패로 끝난다.
  // 일반·하드 모드는 40 → 70 → 120 → 170 → 210골드(24단계 조정), 무한 모드는 5일째부터 하루 50골드씩 오른다.

  /// 오늘 밤(하루 정산 때) 낼 임대료.
  int get rentToday => todayPlan.rent;

  /// 내일 밤 낼 임대료. 마지막 날이면 null(다음 날이 없다).
  int? get rentTomorrow => isLastDay ? null : plan.dayPlan(day + 1).rent;

  /// 오늘 영업을 마감한다: 비밀 금고 이자, 세금, 임대료를 한 번에 정산한다.
  /// 같은 날 두 번 불러도 한 번만 한다.
  void closeDay() => session?.settleDay(rent: rentToday);

  /// 임대료를 못 내 대장간에서 쫓겨났는지. 그러면 판이 실패로 끝난다.
  bool get isEvicted => session?.evicted ?? false;

  /// 쫓겨났을 때 결과 화면에 보여 줄 까닭.
  String get evictedReason {
    final s = session;
    final d = s?.evictedDay;
    final rent = d == null ? null : s!.rentUnpaidOn(d);
    if (d == null || rent == null) return '임대료를 내지 못해 대장간에서 쫓겨났어요';
    return '$d일째 임대료 $rent골드를 내지 못해\n대장간에서 쫓겨났어요';
  }

  // ───────────────────────── 아침 사건 카드(20단계) ─────────────────────────
  //
  // 하루를 시작할 때(영업 화면이 그날 처음 열릴 때) 사건 카드 한 장을 뽑는다.
  // 사건 효과는 그날 하루만 붙는다. 고르는 사건은 둘 중 하나를 골라야 영업을 시작한다.
  // 뽑은 사건과 고른 선택지는 판 저장에 들어가서, 앱을 다시 켜도 같은 사건이 나온다
  // (다시 켜서 나쁜 사건을 피할 수 없다).

  final Map<int, String> _events = {}; // 날 → 사건 id
  final Map<int, int> _eventChoices = {}; // 날 → 고른 선택지 번호
  final Set<int> _eventSeen = {}; // 사건 카드를 보고 닫은 날

  /// 오늘 아침 사건. 아직 뽑지 않았거나 사건 목록이 없으면 null.
  DayEvent? get eventToday => eventOn(day);

  /// [d]일째 아침 사건.
  DayEvent? eventOn(int d) {
    final id = _events[d];
    return id == null ? null : charmCatalog?.events.byId(id);
  }

  /// 오늘 고른 선택지(고르는 사건이 아니거나 아직 안 골랐으면 null).
  DayEventOption? get eventChoiceToday {
    final e = eventToday;
    final i = _eventChoices[day];
    if (e == null || i == null || i < 0 || i >= e.options.length) return null;
    return e.options[i];
  }

  /// 오늘 사건이 골라야 하는 사건인데 아직 고르지 않았는지. 그러면 영업을 시작할 수 없다.
  bool get eventNeedsChoice =>
      eventToday?.hasChoice == true && eventChoiceToday == null;

  /// 오늘 사건 카드를 화면에 띄워야 하는지(아직 닫지 않았거나 골라야 할 때).
  bool get eventCardPending =>
      eventToday != null && (!_eventSeen.contains(day) || eventNeedsChoice);

  /// 오늘 사건 카드를 닫는다(고르는 사건은 고른 뒤에만 닫힌다).
  void dismissEventCard() {
    if (eventNeedsChoice) return;
    _eventSeen.add(day);
  }

  /// 오늘 하루를 준비한다: 아직 뽑지 않았으면 아침 사건을 뽑고, 그 효과를 영업 상태에 붙인다.
  /// 영업 화면이 그날 손님을 부르기 전에(장터 날의 손님 +1 때문에) 부른다.
  /// 같은 날 여러 번 불러도 사건은 한 번만 뽑는다.
  void prepareDay({Random? random}) {
    final catalog = charmCatalog?.events;
    if (catalog != null && !_events.containsKey(day)) {
      final seen = _events.values.toSet();
      final e = catalog.draw(day, seen: seen, random: random);
      if (e != null) _events[day] = e.id;
    }
    _applyDayEffects();
  }

  /// 오늘 사건(과 고른 선택지)의 효과를 영업 상태에 붙인다.
  void _applyDayEffects() {
    final s = session;
    if (s == null) return;
    s.setDayEffects([...?eventToday?.effects, ...?eventChoiceToday?.effects]);
  }

  /// 오늘 사건의 [index]번 선택지를 고를 수 있는지. 고를 수 없으면 그 까닭, 되면 null.
  /// 평판을 잃는 선택지는 하트가 1개면 고를 수 없다(하트를 다 잃으면 폐업이라서).
  /// 골드를 정해서 내는 선택지는 골드가 모자라면 고를 수 없다.
  String? eventOptionBlock(int index) {
    final e = eventToday;
    if (e == null || index < 0 || index >= e.options.length) return '고를 수 없어요';
    if (!eventNeedsChoice) return '이미 골랐어요';
    final o = e.options[index];
    if (o.reputation < 0 && reputation + o.reputation <= 0) {
      return '평판 하트가 모자라요';
    }
    if (o.gold < 0 && gold < -o.gold) return '골드가 모자라요';
    return null;
  }

  /// 오늘 사건의 [index]번 선택지를 고른다. 골드·평판은 바로 한 번 반영하고,
  /// 효과는 그날 하루 붙는다. 골랐으면 true.
  bool chooseEvent(int index) {
    if (eventOptionBlock(index) != null) return false;
    final s = session;
    if (s == null) return false;
    final o = eventToday!.options[index];
    final change = o.goldChangeFor(s.gold);
    if (change != 0) s.changeGold(change);
    if (o.reputation != 0) {
      reputation = (reputation + o.reputation).clamp(0, maxReputation);
    }
    _eventChoices[day] = index;
    _eventSeen.add(day);
    _applyDayEffects();
    return true;
  }

  /// 오늘이 이 판의 마지막 날인지. 무한 모드는 늘 false.
  bool get isLastDay => mode.days != null && day >= mode.days!;

  // ───────────────────────── 판 끝(12단계 왕실 주문) ─────────────────────────

  RunOutcome? _outcome;

  /// 마지막 날 마감 뒤 이 판의 결과. 처음 부를 때 한 번만 평판에 반영한다.
  ///
  /// 기획안: "5일째 왕실 주문을 넘기면 판 클리어, 실패하면 평판 -1 후 판이 끝난다".
  /// 그리고 평판 규칙 "왕실 주문을 넘기면 +1"(하트는 3개를 넘지 않는다).
  /// 왕실 주문이 없는 판(구성에 없음)은 마지막 날까지 영업하면 성공이다.
  RunOutcome finishRun() {
    final done = _outcome;
    if (done != null) return done;
    final record = session?.royalRecord;
    final RunOutcome outcome;
    if (isEvicted) {
      // 임대료를 못 냈으면 왕실 주문을 넘겼어도 실패다(19단계). 평판은 바꾸지 않는다.
      // 왕실 주문에 실패한 뒤 위약금 때문에 임대료를 못 낸 판이 많다(24단계 시뮬레이터).
      // 그때는 진짜 까닭인 왕실 주문 실패를 먼저 보여 준다.
      final royalFailed =
          record != null && record.outcome != OrderOutcome.delivered;
      outcome = RunOutcome(
        success: false,
        reason: royalFailed
            ? '${_royalFailText(record)}\n위약금을 물고 나니 마지막 밤 임대료도 모자랐어요'
            : evictedReason,
      );
    } else if (record == null && isClosed) {
      // 왕실 주문 전에 평판 0으로 폐업한 판.
      outcome = const RunOutcome(success: false, reason: closedReason);
    } else if (record == null) {
      outcome = RunOutcome(
        success: true,
        reason: '${mode.days ?? day}일 영업을 모두 마쳤어요',
      );
    } else if (record.outcome == OrderOutcome.delivered) {
      reputation = min(maxReputation, reputation + 1);
      outcome = RunOutcome(
        success: true,
        reason: '왕실 주문을 +${record.level}로 납품했어요!\n대장간 이름이 왕국에 퍼졌어요',
      );
    } else {
      reputation = max(0, reputation - 1);
      outcome = RunOutcome(success: false, reason: _royalFailText(record));
    }
    return _outcome = outcome;
  }

  /// 왕실 주문에 실패한 까닭 한 줄.
  static String _royalFailText(OrderRecord record) =>
      record.outcome == OrderOutcome.destroyed
      ? '왕실 주문 무기가 +${record.level}에서 부서졌어요'
      : '왕실 주문을 끝내지 못했어요';

  /// 하루를 넘긴다. 마지막 날 다음으로는 넘어가지 않는다.
  /// 떠돌이 상인을 만나지 않고 넘어가면 그 상인은 떠난다.
  void nextDay() {
    if (isLastDay || isEvicted) return;
    if (merchantHere) leaveMerchant();
    day++;
    // 어제 사건 효과를 뗀다. 오늘 사건은 영업 화면이 [prepareDay]로 뽑는다.
    session?.setDayEffects(const []);
  }

  // ───────────────────────── 떠돌이 상인(3일째 마감 뒤, 11단계) ─────────────────────────
  //
  // 기획안: "3일차 영업이 끝나면 떠돌이 상인 이벤트(부적 하나를 강화하거나,
  // 평판 1을 내고 전설 부적 1장을 고른다)".
  // 두 선택지 중 하나만 고른다. 어느 쪽을 고르든 상인은 떠난다.
  //   1. 평판 하트 1개를 내고 전설 부적 1장 받기([takeFromMerchant])
  //   2. 가진 부적 하나를 공짜로 강화하기([empowerAtMerchant]): 이로운 수치 1.5배.
  //      기획안대로 값은 따로 없고, 전설 부적을 못 받는 것이 대가다.
  //      평판이 하트 1개여도 강화는 할 수 있다(하트를 내지 않으니까).

  /// 상인이 늘어놓는 전설 부적 수.
  static const int merchantOfferCount = 3;

  final Set<int> _merchantDone = {};
  final Map<int, List<Charm>> _merchantOffers = {};

  /// 오늘 마감 뒤에 떠돌이 상인이 와 있는지(이미 만났거나 보냈으면 false).
  bool get merchantHere =>
      todayPlan.merchantAfter && !_merchantDone.contains(day);

  /// 상인의 전설 부적: 해금한 전설 부적 중 가진 것을 뺀 것에서 최대 3장.
  /// 같은 날 다시 물어도 같은 부적이 나온다. 상인이 없으면 빈 목록.
  List<Charm> merchantOffers({Random? random}) {
    if (!todayPlan.merchantAfter) return const [];
    final cached = _merchantOffers[day];
    if (cached != null) return cached;
    final owned = session?.charms;
    final pool =
        (shop?.unlocked ?? const <Charm>[])
            .where((c) => c.rarity == CharmRarity.legendary)
            .where((c) => owned == null || !owned.has(c.id))
            .toList()
          ..shuffle(random ?? Random());
    return _merchantOffers[day] = List.unmodifiable(
      pool.take(merchantOfferCount),
    );
  }

  /// 상인에게 전설 부적을 받을 수 있는지. 받을 수 없으면 그 까닭.
  /// 평판이 1이면 받을 수 없다(하트를 다 잃으면 폐업이라서).
  MerchantResult canTakeFromMerchant(Charm charm) {
    if (!merchantHere) return MerchantResult.gone;
    final s = session;
    if (s == null) return MerchantResult.gone;
    if (!merchantOffers().any((c) => c.id == charm.id)) {
      return MerchantResult.notOffered;
    }
    if (reputation <= 1) return MerchantResult.lowReputation;
    return MerchantResult.ok;
  }

  /// 평판 1을 내고 상인의 전설 부적 [charm]을 받는다.
  /// 칸이 꽉 찼으면 [replaceIndex]번 칸의 부적을 버리고 그 자리에 넣는다
  /// (버린 부적은 골드를 돌려받지 않는다). 받으면 상인은 떠난다.
  MerchantResult takeFromMerchant(Charm charm, {int? replaceIndex}) {
    final check = canTakeFromMerchant(charm);
    if (check != MerchantResult.ok) return check;
    final s = session!;
    if (s.charms.isFull) {
      if (replaceIndex == null ||
          replaceIndex < 0 ||
          replaceIndex >= s.charms.charms.length) {
        return MerchantResult.needReplace;
      }
      s.removeCharmAt(replaceIndex);
    }
    if (!s.addCharm(charm)) return MerchantResult.notOffered;
    _charmsSeen.add(charm.id); // 도감(21단계)
    reputation--;
    leaveMerchant();
    return MerchantResult.ok;
  }

  /// 상인에게 [index]번 칸의 부적을 강화받을 수 있는지. 받을 수 없으면 그 까닭.
  MerchantResult canEmpowerAtMerchant(int index) {
    if (!merchantHere) return MerchantResult.gone;
    final s = session;
    if (s == null) return MerchantResult.gone;
    final owned = s.charms.charms;
    if (owned.isEmpty) return MerchantResult.noCharm;
    if (index < 0 || index >= owned.length) return MerchantResult.noCharm;
    final charm = owned[index];
    if (charm.empowered) return MerchantResult.alreadyEmpowered;
    if (!charm.canEmpower) return MerchantResult.cannotEmpower;
    return MerchantResult.ok;
  }

  /// 상인에게 [index]번 칸의 부적을 강화받는다(평판·골드는 들지 않는다).
  /// 강화하면 상인은 떠난다(전설 부적은 더 받을 수 없다).
  MerchantResult empowerAtMerchant(int index) {
    final check = canEmpowerAtMerchant(index);
    if (check != MerchantResult.ok) return check;
    if (!session!.empowerCharmAt(index)) return MerchantResult.cannotEmpower;
    leaveMerchant();
    return MerchantResult.ok;
  }

  /// 상인을 그냥 보낸다(또는 부적을 받은 뒤 상인이 떠난다).
  void leaveMerchant() => _merchantDone.add(day);

  /// 지금 골드. 영업을 한 번도 열지 않았으면 0.
  int get gold => session?.gold ?? 0;

  // ───────────────────────── 부적(9단계)과 상점(10단계) ─────────────────────────

  /// 부적 목록(charms.json). 영업 화면이 처음 열릴 때 확률표와 함께 읽는다.
  CharmCatalog? get charmCatalog => _charmCatalog;
  set charmCatalog(CharmCatalog? catalog) {
    _charmCatalog = catalog;
    _shop = null; // 목록이 바뀌면 상점을 새로 만든다.
  }

  CharmCatalog? _charmCatalog;
  CharmShop? _shop;

  /// 이 판의 부적 상점. 부적 목록을 아직 못 읽었으면 null.
  ///
  /// 모드마다 규칙이 다르다(docs/CHARMS.md 1절). 하드 모드는 살 때마다 제약이 붙고(17단계),
  /// 무한 모드는 무작위 진열 4장·새로고침·꽉 차면 버리고 사기다(18단계).
  CharmShop? get shop {
    final catalog = _charmCatalog;
    if (catalog == null) return null;
    return _shop ??= CharmShop(catalog: catalog, rules: shopRulesFor(mode))
      ..unlockedIds = perks.unlockedCharmIds;
  }

  /// [mode]의 상점 규칙.
  static ShopRules shopRulesFor(RunMode mode) => switch (mode) {
    RunMode.hard => const HardShopRules(), // 살 때마다 제약(17단계)
    RunMode.endless => const EndlessShopRules(), // 무작위 진열·새로고침(18단계)
    RunMode.normal => const NormalShopRules(),
  };

  /// 하드 모드에서 [charm]을 사면 붙는 제약. 하드 모드가 아니거나 남은 제약이 없으면 null.
  Curse? curseFor(Charm charm) => shop?.curseOffer(session, charm, day: day);

  /// 오늘 상점 진열. 상점이 없으면 빈 목록.
  List<Charm> shopStock() => shop?.stock(session, day: day) ?? const [];

  /// [charm]을 지금 살 수 있는지.
  BuyResult canBuy(Charm charm) =>
      shop?.check(session, charm, day: day) ?? BuyResult.noSession;

  /// 상점에서 [charm]을 골드로 산다.
  BuyResult buyCharm(Charm charm, {int? discardIndex}) {
    final result =
        shop?.buy(session, charm, day: day, discardIndex: discardIndex) ??
        BuyResult.noSession;
    // 도감(21단계): 판 도중에 팔아 버린 부적도 '가져 본 부적'으로 남긴다.
    if (result == BuyResult.bought) _charmsSeen.add(charm.id);
    return result;
  }

  // ───────────────────────── 도감(21단계) ─────────────────────────

  /// 이 판에서 한 번이라도 가져 본 부적 id(산 것·상인에게 받은 것).
  /// 판 끝에 가진 부적과 합쳐 도감에 기록한다.
  final Set<String> _charmsSeen = {};
  Iterable<String> get charmsSeen => _charmsSeen;

  /// 이 판에서 나온 아침 사건 id.
  Iterable<String> get eventIdsSeen => _events.values.toSet();

  /// [charm]의 지금 값(상인의 저울 같은 할인 반영). 상점이 없으면 등급 값.
  int priceOf(Charm charm) =>
      shop?.priceOf(charm, session) ?? charm.rarity.price;

  /// 무한 모드 상점 새로고침 값. 새로고침이 없는 모드면 null.
  int? get refreshCost => shop?.refreshCostNow(day: day);

  /// 무한 모드 상점 진열을 새로 굴린다.
  BuyResult refreshShop() =>
      shop?.refresh(session, day: day) ?? BuyResult.noSession;

  /// [index]번 칸의 부적을 판다. 받은 골드, 팔 수 없으면 null.
  int? sellCharm(int index) => shop?.sell(session, index);
}

// ───────────────────────── 자동 저장(14단계) ─────────────────────────

/// 한 판을 저장 파일 하나(JSON)로 바꾸고 되살린다.
///
/// 저장 파일 모양이 바뀌면 [version]을 올린다. 다른 버전 파일은 읽지 않고 버린다
/// (이어하기 버튼이 사라질 뿐, 앱은 멈추지 않는다).
class RunSave {
  RunSave._();

  /// 저장 파일 모양 번호.
  static const int version = 1;

  /// [run]을 저장용 값으로 바꾼다. 영업을 한 번도 열지 않았으면(영업 상태 없음) null.
  static Map<String, Object?>? encode(RunState run) {
    final session = run.session;
    if (session == null) return null;
    return {
      'version': version,
      'mode': run.mode.name,
      'day': run.day,
      'session': session.toSave(),
      'merchantDone': run._merchantDone.toList(),
      'merchantOffers': {
        for (final e in run._merchantOffers.entries)
          '${e.key}': [for (final c in e.value) c.id],
      },
      'shopPaid': run.shop?.paidPrices ?? const <String, int>{},
      'curseOffers': run.shop?.curseOffersToSave(),
      'rolled': run.shop?.rolledToSave(),
      'unlocked': run.shop?.unlockedIds?.toList(),
      'perks': run.perks.toSave(),
      // 아침 사건 카드(20단계). 없는 옛 저장 파일은 사건 없이 읽는다.
      'events': {for (final e in run._events.entries) '${e.key}': e.value},
      'eventChoices': {
        for (final e in run._eventChoices.entries) '${e.key}': e.value,
      },
      'eventSeen': run._eventSeen.toList(),
      // 도감(21단계): 이 판에서 가져 본 부적.
      'charmsSeen': run._charmsSeen.toList(),
      // 튜토리얼(23단계). 없는 옛 저장 파일은 튜토리얼 없이 읽는다.
      'tutorial': run.tutorial,
    };
  }

  /// [encode]로 만든 값을 한 판으로 되살린다. 버전이 다르거나 값이 깨졌으면 null.
  /// [table]과 [catalog]는 앱이 읽어 둔 확률표와 부적 목록이다.
  static RunState? decode(
    Map<String, Object?> json, {
    required EnhanceTable table,
    required CharmCatalog catalog,
  }) {
    try {
      if (json['version'] != version) return null;
      final run =
          RunState(
              mode: RunMode.values.byName(json['mode'] as String),
              perks: RunPerks.fromSave((json['perks'] as Map?)?.cast()),
            )
            ..day = (json['day'] as num).toInt()
            ..tutorial = (json['tutorial'] as bool?) ?? false
            ..charmCatalog = catalog;
      final session = ForgeSession(
        EnhanceEngine(table),
        charms: CharmLoadout(slots: catalog.slots + run.perks.extraSlots),
        plan: run.plan,
      )..loadSave((json['session'] as Map).cast(), catalog);
      // 영업 상태에 저장된 평판이 판의 평판이다(끼울 때 덮어쓰지 않게 먼저 맞춘다).
      run._reputation = session.reputation;
      run.session = session;
      run._merchantDone.addAll([
        for (final d in (json['merchantDone'] as List? ?? const []))
          (d as num).toInt(),
      ]);
      for (final e in ((json['merchantOffers'] as Map?) ?? const {}).entries) {
        run._merchantOffers[int.parse(e.key as String)] = List.unmodifiable([
          for (final id in e.value as List)
            if (catalog.byId(id as String) case final Charm c) c,
        ]);
      }
      final shop = run.shop!;
      final unlocked = json['unlocked'] as List?;
      if (unlocked != null) shop.unlockedIds = unlocked.cast<String>().toSet();
      shop.restoreCurseOffers((json['curseOffers'] as Map?)?.cast());
      shop.restoreRolled((json['rolled'] as Map?)?.cast());
      shop.restorePaid({
        for (final e in ((json['shopPaid'] as Map?) ?? const {}).entries)
          e.key as String: (e.value as num).toInt(),
      });
      for (final e in ((json['events'] as Map?) ?? const {}).entries) {
        run._events[int.parse(e.key as String)] = e.value as String;
      }
      for (final e in ((json['eventChoices'] as Map?) ?? const {}).entries) {
        run._eventChoices[int.parse(e.key as String)] = (e.value as num)
            .toInt();
      }
      run._eventSeen.addAll([
        for (final d in (json['eventSeen'] as List? ?? const []))
          (d as num).toInt(),
      ]);
      run._charmsSeen.addAll(
        ((json['charmsSeen'] as List?) ?? const []).cast<String>(),
      );
      // 오늘 사건 효과를 다시 붙인다(효과 자체는 저장하지 않는다).
      run._applyDayEffects();
      return run;
    } catch (_) {
      // 깨진 파일, 이름이 바뀐 손님·무기 같은 것: 이어하기를 포기한다.
      return null;
    }
  }
}

/// 떠돌이 상인에게 부적을 받거나 강화받을 때의 결과.
enum MerchantResult {
  ok('받았어요'),
  gone('상인이 떠났어요'),
  notOffered('상인이 가진 부적이 아니에요'),
  lowReputation('평판이 하트 1개라 받을 수 없어요'),
  needReplace('칸이 꽉 찼어요. 버릴 부적을 골라 주세요'),
  noCharm('강화할 부적이 없어요'),
  alreadyEmpowered('이미 강화한 부적이에요'),
  cannotEmpower('수치가 없는 부적이라 강화할 수 없어요');

  const MerchantResult(this.message);

  final String message;
}

/// 한 판이 끝났을 때: 성공했는지, 왜 끝났는지 한 줄.
class RunOutcome {
  const RunOutcome({required this.success, required this.reason});

  final bool success;
  final String reason;
}
