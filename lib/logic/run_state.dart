import 'dart:math';

import 'charm.dart';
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

  // ───────────────────────── 부적(9단계) ─────────────────────────

  /// 부적 목록(charms.json). 영업 화면이 처음 열릴 때 확률표와 함께 읽는다.
  CharmCatalog? charmCatalog;

  /// 상점 진열을 정하는 난수. 테스트에서 바꿔 끼울 수 있다.
  Random shopRandom = Random();

  /// 오늘 상점에 놓인 부적과 그 날짜. 화면을 다시 열어도 같은 부적이 보이게 기억한다.
  List<Charm> _shopOffers = const [];
  int _shopDay = 0;

  /// 오늘 부적을 이미 받았는지(지금은 하루 1장 무료. 10단계에서 골드로 사게 바뀐다).
  bool _pickedToday = false;
  int _pickedDay = 0;

  /// 오늘 상점에 놓일 부적 3장. 이미 가진 부적은 나오지 않는다.
  List<Charm> shopOffers() {
    final catalog = charmCatalog;
    if (catalog == null) return const [];
    if (_shopDay != day) {
      _shopDay = day;
      _shopOffers = catalog.randomOffer(
        shopRandom,
        exclude: session?.charms.charms ?? const [],
      );
    }
    return _shopOffers;
  }

  /// 오늘 부적을 받을 수 있는지.
  bool get canPickCharm => !(_pickedToday && _pickedDay == day);

  /// 상점의 부적 [charm]을 받는다. 칸이 다 찼으면 [replaceIndex]번 칸을 비우고 넣는다.
  /// 받았으면 true.
  bool pickCharm(Charm charm, {int? replaceIndex}) {
    final s = session;
    if (s == null || !canPickCharm) return false;
    if (s.charms.isFull) {
      if (replaceIndex == null) return false;
      s.removeCharmAt(replaceIndex);
    }
    if (!s.addCharm(charm)) return false;
    _pickedToday = true;
    _pickedDay = day;
    return true;
  }
}
