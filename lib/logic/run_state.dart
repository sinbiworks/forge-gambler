import 'charm.dart';
import 'charm_shop.dart';
import 'forge_session.dart';

/// 한 판을 어떤 규칙으로 할지. 모드 선택 화면에서 고른다.
///
/// [days]는 한 판이 며칠인지. null이면 끝이 없다(무한 모드).
/// 하드·무한 모드의 실제 규칙은 17~18단계에서 채운다. 지금은 일수만 다르다.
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
/// 자동 저장(14단계)이 생기면 이 객체를 통째로 저장하면 된다.
class RunState {
  RunState({this.mode = RunMode.normal, this.session});

  final RunMode mode;

  /// 지금 며칠째인지. 1일부터 시작한다.
  int day = 1;

  /// 영업 화면이 처음 열릴 때 확률표를 읽어 만든다. 다음 날에도 같은 것을 쓴다.
  ForgeSession? session;

  /// 화면 맨 위에 보여 줄 일차 글자. 무한 모드는 끝이 없으니 "N일째"로 쓴다.
  String get dayLabel => mode.days == null ? '$day일째' : '$day/${mode.days}일';

  /// 오늘이 이 판의 마지막 날인지. 무한 모드는 늘 false.
  bool get isLastDay => mode.days != null && day >= mode.days!;

  /// 하루를 넘긴다. 마지막 날 다음으로는 넘어가지 않는다.
  void nextDay() {
    if (isLastDay) return;
    day++;
  }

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
  /// 모드마다 규칙이 다르다(docs/CHARMS.md 1절). 지금은 세 모드 모두 일반 규칙이고,
  /// 하드 제약은 17단계, 무한 모드의 무작위 진열·버리고 사기는 18단계에서 끼운다.
  CharmShop? get shop {
    final catalog = _charmCatalog;
    if (catalog == null) return null;
    return _shop ??= CharmShop(catalog: catalog, rules: shopRulesFor(mode));
  }

  /// [mode]의 상점 규칙.
  static ShopRules shopRulesFor(RunMode mode) => switch (mode) {
    RunMode.normal ||
    RunMode.hard ||
    RunMode.endless => const NormalShopRules(),
  };

  /// 오늘 상점 진열. 상점이 없으면 빈 목록.
  List<Charm> shopStock() => shop?.stock(session, day: day) ?? const [];

  /// [charm]을 지금 살 수 있는지.
  BuyResult canBuy(Charm charm) =>
      shop?.check(session, charm, day: day) ?? BuyResult.noSession;

  /// 상점에서 [charm]을 골드로 산다.
  BuyResult buyCharm(Charm charm, {int? discardIndex}) =>
      shop?.buy(session, charm, day: day, discardIndex: discardIndex) ??
      BuyResult.noSession;

  /// [charm]의 지금 값(상인의 저울 같은 할인 반영). 상점이 없으면 등급 값.
  int priceOf(Charm charm) =>
      shop?.priceOf(charm, session) ?? charm.rarity.price;

  /// [index]번 칸의 부적을 판다. 받은 골드, 팔 수 없으면 null.
  int? sellCharm(int index) => shop?.sell(session, index);
}
