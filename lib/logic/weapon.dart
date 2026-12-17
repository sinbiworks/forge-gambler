// 무기 5종과 강화 단계별 모습(등급).
//
// 기획안: 무기는 검·망치·철퇴·도끼·방패 다섯 가지이고, 강화 확률표는 다섯 종류가
// 모두 똑같다. 종류는 손님이 들고 오는 주문이 정한다(손님마다 무작위). 그래서
// 무기가 파괴되면 다음 손님이 들고 오는 무기는 또 무작위 종류가 된다.
//
// 모습은 단계에 따라 네 등급으로 바뀐다.
//   +0~+3 녹슨 쇠 → +4~+6 문양 강철 → +7~+9 보석과 금장식 → +10 전설(모양 자체가 바뀜)
// 그림은 lib/ui/weapon_painter.dart가 이 등급을 보고 코드로 그린다.
//
// 순수 Dart 코드라 Flutter 없이 테스트할 수 있다.

/// 무기 종류. 강화 확률은 모두 같고, 이름과 모양만 다르다.
enum WeaponKind {
  sword('검'),
  hammer('망치'),
  mace('철퇴'),
  axe('도끼'),
  shield('방패');

  const WeaponKind(this.label);

  /// 화면에 보여 줄 짧은 이름(예: '검').
  final String label;
}

/// 강화 단계에 따른 무기 모습 등급.
enum WeaponTier {
  /// +0~+3: 녹슨 쇠. 칙칙한 회색에 녹 얼룩.
  rusty('녹슨', 0, 3),

  /// +4~+6: 문양 강철. 푸른 강철에 새긴 무늬.
  patterned('문양 강철', 4, 6),

  /// +7~+9: 보석과 금장식. 금테와 보석이 박힌다.
  jeweled('보석 장식', 7, 9),

  /// +10: 전설. 모양 자체가 바뀌고 금빛으로 빛난다.
  legendary('전설의', 10, 10);

  const WeaponTier(this.prefix, this.minLevel, this.maxLevel);

  /// 무기 이름 앞에 붙는 말(예: '녹슨' 검).
  final String prefix;

  /// 이 등급이 되는 가장 낮은 단계와 가장 높은 단계(둘 다 포함).
  final int minLevel;
  final int maxLevel;

  /// [level] 단계의 무기가 어떤 등급인지 알려 준다.
  /// 범위를 벗어나면 가까운 끝 등급으로 본다(음수 → 녹슨, 10 초과 → 전설).
  static WeaponTier forLevel(int level) {
    for (final tier in values) {
      if (level <= tier.maxLevel) return tier;
    }
    return legendary;
  }
}

/// [kind] 무기가 [level] 단계일 때의 이름. 예) 녹슨 검, 문양 강철 도끼, 전설의 방패.
String weaponDisplayName(WeaponKind kind, int level) =>
    '${WeaponTier.forLevel(level).prefix} ${kind.label}';
