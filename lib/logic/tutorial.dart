// 튜토리얼(23단계).
//
// 기획안: "튜토리얼은 따로 두지 않고 첫 판의 손님 3명이 가르친다.
// 말풍선은 한 번에 한 줄, 모두 합쳐 3줄 이내."
//
// 그래서 튜토리얼 화면이나 긴 설명 창을 만들지 않는다. 처음 하는 판의 1일째에
// 첫 손님, 둘째 손님, 셋째 손님이 각자 한 줄씩 말해 준다.
// - 1번 손님: 망치 타이밍(가장 먼저 손에 익혀야 하는 것)
// - 2번 손님: 목표 단계에서 납품하거나 더 올려 팁 받기(이 게임의 도박)
// - 3번 손님: 파괴되면 위약금과 평판 하트, 그리고 매일 임대료(판이 끝나는 까닭)
//
// 어느 판이 튜토리얼 판인지는 [RunState.tutorial]에 담고, 한 번 본 뒤에는
// 명성 기록(Profile.tutorialDone)에 남겨 다음 판부터는 나오지 않는다.
// 설정 화면의 "튜토리얼 다시 보기"로 다시 켤 수 있다.

/// 첫 판 손님들이 가르치는 말 세 줄과, 지금 보여 줄 줄을 고르는 규칙.
class Tutorial {
  Tutorial._();

  /// 손님 순서대로 한 줄씩. 기획안의 "모두 합쳐 3줄 이내"를 지킨다.
  /// 한 줄이 휴대폰 폭에 들어가게 짧게 쓴다.
  static const List<String> lines = [
    '바늘이 가운데 밝은 칸에 올 때 망치를 치면 성공 확률이 올라가요!',
    '목표 단계면 납품! 더 올리면 팁이 붙지만 부서질 수도 있어요.',
    '부서지면 위약금에 하트가 줄어요. 밤마다 임대료도 남겨 두세요!',
  ];

  /// 튜토리얼이 나오는 날. 첫날 손님 셋이 가르친다.
  static const int day = 1;

  /// 지금 보여 줄 한 줄. 없으면 null.
  ///
  /// [active]: 이 판이 튜토리얼 판인지. [today]: 오늘이 며칠째인지.
  /// [customerNumber]: 오늘 몇 번째 손님이 카운터에 있는지(1부터, 없으면 0).
  static String? lineFor({
    required bool active,
    required int today,
    required int customerNumber,
  }) {
    if (!active || today != day) return null;
    if (customerNumber < 1 || customerNumber > lines.length) return null;
    return lines[customerNumber - 1];
  }
}
