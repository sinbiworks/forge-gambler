// 한 판(5일 영업)의 구성: 날마다 손님이 몇 명 오고, 어떤 손님이 얼마나 자주 오는지,
// 그날 영업이 끝나면 무슨 일이 있는지.
//
// 기획안 '부적 카드와 판 구성 > 판 구성'을 그대로 옮겼다.
// - 1~2일차: 손님 3명, 동네 주민과 모험가 위주. 규칙을 손에 익히는 구간.
// - 3일차: 손님 3명, 기사 등장. 영업이 끝나면 떠돌이 상인 이벤트.
// - 4일차: 손님 3명, 기사(와 해금된 특수 손님) 비중이 오른다.
// - 5일차: 손님 2명 뒤에 왕실 주문(12단계).
// - 날마다 하루 정산 때 대장간 임대료를 낸다: 40 → 70 → 120 → 170 → 210골드
//   (19단계에서 30 → 50 → 80 → 120 → 170으로 넣고, 24단계 밸런스 조정에서 올림).
//   못 내면 판 실패. 하드 모드도 같고, 무한 모드는 5일째부터 하루 50골드씩 오른다.
//
// 순수 Dart 코드라 Flutter 없이 테스트할 수 있다. 숫자를 바꾸고 싶으면 이 파일의
// [RunPlan.standard]만 고치면 된다(밸런스 조정은 24단계).

import 'dart:math';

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
    this.targetUp = 0,
    this.penaltyPercent = 0,
    this.rent = 0,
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

  /// 보통 손님 목표에 더하는 단계(무한 모드 난이도, 18단계). +10을 넘지는 않는다.
  final int targetUp;

  /// 보통 손님 위약금에 더하는 %(무한 모드 난이도, 18단계).
  final int penaltyPercent;

  /// 그날 하루 정산 때 내는 대장간 임대료(19단계). 0이면 내지 않는다.
  /// 못 내면 대장간에서 쫓겨나 판이 실패로 끝난다.
  final int rent;

  /// 왕실 주문까지 넣은, 그날 오는 손님 전부의 수.
  int get totalCustomers => customers + (royalOrder ? 1 : 0);
}

/// 한 판 전체의 구성. [days]가 null이면 끝이 없는 판(무한 모드)이다.
class RunPlan {
  const RunPlan({
    required this.days,
    required this.plans,
    this.growing = false,
  });

  /// 목록을 넘어간 날마다 난이도가 오르는지(무한 모드, 18단계).
  final bool growing;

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
        rent: 40,
        customers: 3,
        weights: _earlyWeights,
        intro: '동네 주민과 모험가가 찾아와요',
      ),
      DayPlan(
        day: 2,
        rent: 70,
        customers: 3,
        weights: _earlyWeights,
        intro: '소문을 듣고 손님이 이어져요',
      ),
      DayPlan(
        day: 3,
        rent: 120,
        customers: 3,
        weights: _day3Weights,
        intro: '기사가 찾아오기 시작했어요',
        merchantAfter: true,
      ),
      DayPlan(
        day: 4,
        rent: 170,
        customers: 3,
        weights: _lateWeights,
        intro: '어려운 주문이 늘어나요',
      ),
      DayPlan(
        day: 5,
        rent: 210,
        customers: 2,
        weights: _lateWeights,
        intro: '마지막 날, 손님 2명 뒤에 왕실 주문이 와요',
        royalOrder: true,
      ),
    ],
  );

  /// 무한 모드 판(끝이 없다, 18단계). 1~4일차는 5일 판과 같고, 5일째부터는 4일차 구성을
  /// 되풀이하며 날마다 난이도가 오른다(왕실 주문 없음, 떠돌이 상인은 3일째 한 번).
  /// 난이도 곡선은 [endlessTargetUp], [endlessPenaltyPercent]에 있다(24단계에서 다시 본다).
  static final RunPlan endless = RunPlan(
    days: null,
    plans: [for (final p in standard.plans.take(4)) p],
    growing: true,
  );

  /// 무한 모드 [day]일째 보통 손님 목표에 더하는 단계: 6일째 +1, 9일째 +2, 12일째 +3 …
  /// (3일마다 한 단계). 손님 목표는 +10을 넘지 않는다.
  static int endlessTargetUp(int day) => day < 6 ? 0 : (day - 3) ~/ 3;

  /// 무한 모드 [day]일째 위약금 오름(%): 5일째부터 하루 10%씩, 최대 +200%.
  static int endlessPenaltyPercent(int day) =>
      day < 5 ? 0 : min(200, (day - 4) * 10);

  /// 무한 모드 [day]일째 임대료(19단계, 24단계 조정): 1~4일째는 5일 판과 같고(40·70·120·170),
  /// 5일째는 5일 판 마지막 날 값(210)부터 하루 50골드씩 오른다(6일째 260, 7일째 310 …).
  static int endlessRent(int day) {
    if (day < 5) return standard.dayPlan(day).rent;
    return standard.dayPlan(5).rent + (day - 5) * 50;
  }

  /// [day]일째 구성. 판이 끝난 뒤(또는 무한 모드에서 목록을 넘어가면) 마지막 날 구성을 쓴다.
  DayPlan dayPlan(int day) {
    if (day < 1) return plans.first;
    if (day <= plans.length) return plans[day - 1];
    final last = plans.last;
    if (growing) {
      // 무한 모드: 마지막 구성을 되풀이하며 날마다 목표와 위약금이 오른다.
      final up = endlessTargetUp(day);
      final penalty = endlessPenaltyPercent(day);
      return DayPlan(
        day: day,
        customers: last.customers,
        weights: last.weights,
        intro: up > 0 ? '손님 목표 +$up · 위약금 +$penalty%' : '위약금이 $penalty% 올랐어요',
        targetUp: up,
        penaltyPercent: penalty,
        rent: endlessRent(day),
      );
    }
    // 마지막 구성을 되풀이하되, 날짜만 맞춘다.
    return DayPlan(
      day: day,
      customers: last.customers,
      weights: last.weights,
      intro: last.intro,
      royalOrder: last.royalOrder,
      merchantAfter: false,
      rent: last.rent,
    );
  }

  /// [day]일째가 이 판의 마지막 날인지.
  bool isLastDay(int day) => days != null && day >= days!;
}
