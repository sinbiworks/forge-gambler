// 한 판(5일 영업)의 구성: 날마다 손님이 몇 명 오고, 어떤 손님이 얼마나 자주 오는지,
// 그날 영업이 끝나면 무슨 일이 있는지.
//
// 기획안 '부적 카드와 판 구성 > 판 구성'을 그대로 옮겼다.
// - 1~2일차: 손님 3명, 동네 주민과 모험가 위주. 규칙을 손에 익히는 구간.
// - 3일차: 손님 3명, 기사 등장. 영업이 끝나면 떠돌이 상인 이벤트.
// - 4일차: 손님 3명, 기사(와 해금된 특수 손님) 비중이 오른다.
// - 5일차: 손님 2명 뒤에 왕실 주문(12단계).
//
// 순수 Dart 코드라 Flutter 없이 테스트할 수 있다. 숫자를 바꾸고 싶으면 이 파일의
// [RunPlan.standard]만 고치면 된다(밸런스 조정은 22단계).

import 'customer.dart';

/// 하루 영업의 구성.
class DayPlan {
  const DayPlan({
    required this.day,
    required this.customers,
    required this.weights,
    required this.intro,
    this.royalOrder = false,
    this.merchantAfter = false,
  });

  /// 며칠째인지(1일부터).
  final int day;

  /// 그날 받는 보통 손님 수(거절한 손님도 한 명으로 센다). 왕실 주문은 따로 센다.
  final int customers;

  /// 손님 종류별로 나올 비중(합이 100일 필요는 없다). 0이거나 빠진 손님은 오지 않는다.
  final Map<CustomerKind, int> weights;

  /// 영업 화면에 잠깐 띄우는 그날 소개 한 줄. 예) "기사가 찾아오기 시작했어요".
  final String intro;

  /// 보통 손님 다음에 왕실 주문이 오는 날인지(5일째, 12단계).
  final bool royalOrder;

  /// 그날 하루 정산 뒤에 떠돌이 상인이 찾아오는지(3일째).
  final bool merchantAfter;

  /// 왕실 주문까지 넣은, 그날 오는 손님 전부의 수.
  int get totalCustomers => customers + (royalOrder ? 1 : 0);
}

/// 한 판 전체의 구성. [days]가 null이면 끝이 없는 판(무한 모드)이다.
class RunPlan {
  const RunPlan({required this.days, required this.plans});

  /// 한 판이 며칠인지. null이면 끝이 없다.
  final int? days;

  /// 날짜 순서대로 늘어놓은 하루 구성. 마지막 것 뒤로는 마지막 것을 되풀이한다.
  final List<DayPlan> plans;

  // 1~2일차: 주민과 모험가 반반.
  static const Map<CustomerKind, int> _earlyWeights = {
    CustomerKind.villager: 50,
    CustomerKind.adventurer: 50,
  };

  // 3일차: 기사 등장(4명 중 1명꼴).
  static const Map<CustomerKind, int> _day3Weights = {
    CustomerKind.villager: 30,
    CustomerKind.adventurer: 45,
    CustomerKind.knight: 25,
  };

  // 4일차부터: 기사 비중이 오른다. 수집가·급한 손님은 해금(16단계) 뒤 여기에 더한다.
  static const Map<CustomerKind, int> _lateWeights = {
    CustomerKind.villager: 20,
    CustomerKind.adventurer: 45,
    CustomerKind.knight: 35,
  };

  /// 일반·하드 모드의 5일 판.
  static const RunPlan standard = RunPlan(
    days: 5,
    plans: [
      DayPlan(
        day: 1,
        customers: 3,
        weights: _earlyWeights,
        intro: '동네 주민과 모험가가 찾아와요',
      ),
      DayPlan(
        day: 2,
        customers: 3,
        weights: _earlyWeights,
        intro: '소문을 듣고 손님이 이어져요',
      ),
      DayPlan(
        day: 3,
        customers: 3,
        weights: _day3Weights,
        intro: '기사가 찾아오기 시작했어요',
        merchantAfter: true,
      ),
      DayPlan(
        day: 4,
        customers: 3,
        weights: _lateWeights,
        intro: '어려운 주문이 늘어나요',
      ),
      DayPlan(
        day: 5,
        customers: 2,
        weights: _lateWeights,
        intro: '마지막 날, 손님 2명 뒤에 왕실 주문이 와요',
        royalOrder: true,
      ),
    ],
  );

  /// 무한 모드 판(끝이 없다). 손님 없이 강화하는 진짜 규칙은 18단계에서 바꾼다.
  /// 그때까지는 1~4일차 구성을 쓰고, 5일째부터는 4일차 구성을 되풀이한다(왕실 주문 없음).
  static final RunPlan endless = RunPlan(
    days: null,
    plans: [for (final p in standard.plans.take(4)) p],
  );

  /// [day]일째 구성. 판이 끝난 뒤(또는 무한 모드에서 목록을 넘어가면) 마지막 날 구성을 쓴다.
  DayPlan dayPlan(int day) {
    if (day < 1) return plans.first;
    if (day <= plans.length) return plans[day - 1];
    final last = plans.last;
    // 마지막 구성을 되풀이하되, 날짜만 맞춘다.
    return DayPlan(
      day: day,
      customers: last.customers,
      weights: last.weights,
      intro: last.intro,
      royalOrder: last.royalOrder,
      merchantAfter: false,
    );
  }

  /// [day]일째가 이 판의 마지막 날인지.
  bool isLastDay(int day) => days != null && day >= days!;
}
