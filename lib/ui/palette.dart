import 'dart:ui' show Color;

/// 대장간 도박사의 기본 색.
///
/// 기획안의 아트 방향대로 "용광로 불빛 주황"과 "밤 대장간 남색" 두 축으로 간다.
/// 화면(Flutter 위젯)과 게임 그림(Flame)이 같은 색을 쓰도록 한곳에 모아 둔다.
class Palette {
  Palette._();

  // 밤 대장간 남색 (어두운 순서)
  static const Color nightDeep = Color(0xFF0B1026);
  static const Color night = Color(0xFF141B3D);
  static const Color nightMid = Color(0xFF1E2A5A);
  static const Color nightLight = Color(0xFF2E3D78);

  // 용광로 불빛 주황 (어두운 순서)
  static const Color emberDark = Color(0xFF7A2410);
  static const Color ember = Color(0xFFC2451B);
  static const Color forge = Color(0xFFF07A1F);
  static const Color forgeLight = Color(0xFFFFB347);
  static const Color spark = Color(0xFFFFE08A);

  // 돌과 쇠
  static const Color stoneDark = Color(0xFF231F2E);
  static const Color stone = Color(0xFF3A3448);
  static const Color stoneLight = Color(0xFF524A63);
  static const Color iron = Color(0xFF2B2B33);
  static const Color ironLight = Color(0xFF55566A);

  // 글자
  static const Color text = Color(0xFFFFF4E0);
  static const Color textDim = Color(0xFFB9B3C9);

  // 강화 결과 색 (확률 막대와 결과 문구가 같은 색을 쓴다)
  static const Color success = Color(0xFF5FD068);
  static const Color keep = Color(0xFF8C90A8);
  static const Color down = Color(0xFFF2B33D);
  static const Color destroy = Color(0xFFE5484D);

  // 무기 단계별 빛 (기획안 아트 방향: +4~+6 푸른 빛, +7~+9 보라 빛, +10 금빛 불꽃)
  static const Color glowBlue = Color(0xFF5AB4FF);
  static const Color glowPurple = Color(0xFFB878FF);
  static const Color glowGold = Color(0xFFFFD34D);

  // 평판 하트
  static const Color heart = Color(0xFFE5484D);
}
