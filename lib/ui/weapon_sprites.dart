import 'package:material_ui/material_ui.dart';

import '../logic/weapon.dart';
import 'palette.dart';

/// 무기 5종의 픽셀 지도와 등급별 색. 모두 코드로 그린다(그림 파일 없음, 저작권 걱정 없음).
///
/// 픽셀 지도는 글자 하나가 픽셀 하나다. 위가 무기 끝, 아래가 손잡이 끝이다.
/// 같은 글자라도 등급(녹슨 쇠, 문양 강철, 보석 장식, 전설)에 따라 다른 색으로 칠해서
/// 지도 하나로 세 등급(+0~+9)을 그리고, 전설(+10)은 모양이 다른 지도를 따로 쓴다.
///
/// 글자 뜻
///   .  빈칸
///   E  외곽선
///   B  쇠 밝은 면,  b  쇠 어두운 면
///   R  녹 얼룩(밝은 면),  r  녹 얼룩(어두운 면). 녹슨 등급에서만 녹색이고, 다른 등급에선 쇠 색
///   P  새긴 무늬. 문양 강철부터 무늬 색, 녹슨 등급에선 쇠 색
///   G  테두리·칼막이 장식. 녹슨: 칙칙한 쇠, 문양 강철: 은빛 강철, 보석 장식·전설: 금
///   J  보석 자리. 보석 장식·전설에서만 보석 색, 아래 등급에선 G와 같은 색
///   H  손잡이 밝은 면,  h  손잡이 어두운 면
class WeaponSprites {
  WeaponSprites._();

  /// [kind] 무기를 [tier] 등급으로 그릴 픽셀 지도.
  static List<String> mapFor(WeaponKind kind, WeaponTier tier) {
    final legendary = tier == WeaponTier.legendary;
    return switch (kind) {
      WeaponKind.sword => legendary ? _swordLegend : _sword,
      WeaponKind.hammer => legendary ? _hammerLegend : _hammer,
      WeaponKind.mace => legendary ? _maceLegend : _mace,
      WeaponKind.axe => legendary ? _axeLegend : _axe,
      WeaponKind.shield => legendary ? _shieldLegend : _shield,
    };
  }

  /// [kind] 무기를 [tier] 등급으로 그릴 때 글자별 색. 빈칸('.')은 들어 있지 않다.
  static Map<String, Color> colorsFor(WeaponKind kind, WeaponTier tier) {
    final gem = _gemColor[kind]!;
    switch (tier) {
      case WeaponTier.rusty:
        // 녹슨 쇠: 칙칙한 회색 쇠에 주황·갈색 녹 얼룩.
        const light = Color(0xFFB4ADA4);
        const dark = Color(0xFF77706A);
        const trim = Color(0xFF857563);
        return {
          'E': Palette.nightDeep,
          'B': light,
          'b': dark,
          'R': const Color(0xFFB0602E),
          'r': const Color(0xFF7E3F1E),
          'P': light,
          'G': trim,
          'J': trim,
          'H': const Color(0xFF6B3A1E),
          'h': const Color(0xFF4A2812),
        };
      case WeaponTier.patterned:
        // 문양 강철: 푸른빛 도는 깨끗한 강철, 짙은 파랑 무늬.
        const light = Color(0xFFDCE6F4);
        const dark = Color(0xFF8C9DBA);
        const trim = Color(0xFFB4C4D8);
        return {
          'E': Palette.nightDeep,
          'B': light,
          'b': dark,
          'R': light,
          'r': dark,
          'P': const Color(0xFF4F72A8),
          'G': trim,
          'J': trim,
          'H': const Color(0xFF6B3A1E),
          'h': const Color(0xFF4A2812),
        };
      case WeaponTier.jeweled:
        // 보석과 금장식: 밝은 강철에 보랏빛 무늬, 금테, 보석.
        const light = Color(0xFFEDEFF8);
        const dark = Color(0xFF9EA4C4);
        return {
          'E': Palette.nightDeep,
          'B': light,
          'b': dark,
          'R': light,
          'r': dark,
          'P': const Color(0xFF7B63B8),
          'G': const Color(0xFFE8B83A),
          'J': gem,
          'H': const Color(0xFF5A2A3A),
          'h': const Color(0xFF3A1626),
        };
      case WeaponTier.legendary:
        // 전설: 금빛 쇠, 빛나는 무늬, 금테와 큰 보석.
        return {
          'E': const Color(0xFF2A1A08),
          'B': const Color(0xFFFFF3D2),
          'b': const Color(0xFFD9A846),
          'R': const Color(0xFFFFF3D2),
          'r': const Color(0xFFD9A846),
          'P': const Color(0xFFFFD45A),
          'G': const Color(0xFFFFC22E),
          'J': gem,
          'H': const Color(0xFF8A1E2E),
          'h': const Color(0xFF5A1420),
        };
    }
  }

  /// 무기마다 박히는 보석 색(보석 장식·전설 등급).
  static const Map<WeaponKind, Color> _gemColor = {
    WeaponKind.sword: Color(0xFFE8405A), // 루비
    WeaponKind.hammer: Color(0xFF3FD07A), // 에메랄드
    WeaponKind.mace: Color(0xFFB45AF0), // 자수정
    WeaponKind.axe: Color(0xFFFF9A2E), // 호박
    WeaponKind.shield: Color(0xFF3A9CFF), // 사파이어
  };

  // ───────────────── 검 ─────────────────
  static const List<String> _sword = [
    '.....EE....',
    '....EBbE...',
    '...EBBbE...',
    '...EBRbE...',
    '...EBBbE...',
    '...EPBbE...',
    '...EBPbE...',
    '...EBBrE...',
    '...EBBbE...',
    '...EPBbE...',
    '...EBPbE...',
    '...ERBbE...',
    '...EBBbE...',
    '...EBBbE...',
    '...EBBrE...',
    '...EBBbE...',
    'EEEEEEEEEEE',
    'EGGGGJGGGGE',
    'EEEEHHHEEEE',
    '...EHhHE...',
    '...EHhHE...',
    '...EHhHE...',
    '...EHhHE...',
    '...EGGGE...',
    '..EGGJGGE..',
    '...EEEEE...',
  ];

  // 전설의 검: 넓은 칼날, 날개 모양 칼막이, 칼날 가운데 빛나는 홈.
  static const List<String> _swordLegend = [
    '.......E.......',
    '......EBE......',
    '.....EBPbE.....',
    '.....EBPbE.....',
    '....EBBPbbE....',
    '....EBBPbbE....',
    '....EBBPbbE....',
    '....EBBPbbE....',
    '....EBBPbbE....',
    '....EBBPbbE....',
    '....EBBPbbE....',
    '....EBBPbbE....',
    '....EBBJbbE....',
    'EE..EBBPbbE..EE',
    'EGEEEEEEEEEEEGE',
    'EGGGGGGJGGGGGGE',
    '.EEGGGGGGGGGEE.',
    '...EEEEHEEEE...',
    '......EHhE.....',
    '......EHhE.....',
    '......EHhE.....',
    '......EHhE.....',
    '.....EGGGGE....',
    '.....EGJJGE....',
    '......EEEE.....',
  ];

  // ───────────────── 망치 ─────────────────
  static const List<String> _hammer = [
    '.EEEEEEEEEEE.',
    'EBBBBBBBBBBbE',
    'EBRBBPGPBBBbE',
    'EBBBBGJGBBRbE',
    'EBBBBBGBBBBbE',
    'EbbbbbbbbbrbE',
    '.EEEEEEEEEEE.',
    '....EGGGE....',
    '....EHhHE....',
    '....EHhHE....',
    '....EHhHE....',
    '....EHhHE....',
    '....EHhHE....',
    '....EHhHE....',
    '....EHhHE....',
    '....EHhHE....',
    '....EHhHE....',
    '....EHhHE....',
    '....EHhHE....',
    '....EHhHE....',
    '....EGGGE....',
    '...EGGJGGE...',
    '....EEEEE....',
  ];

  // 전설의 망치: 위로 솟은 뿔 두 개, 큰 보석이 박힌 머리, 넓은 손잡이 받침.
  static const List<String> _hammerLegend = [
    '...EE...EE...',
    '..EBE...EBE..',
    '.EEBEEEEEBEE.',
    'EBBBBBGBBBBbE',
    'EBPBBGJGBBPbE',
    'EBBBGJJJGBBbE',
    'EBPBBGJGBBPbE',
    'EBBBBBGBBBBbE',
    'EbbbbbbbbbbbE',
    '.EEEEEEEEEEE.',
    '...EEGGGEE...',
    '....EGJGE....',
    '....EHhHE....',
    '....EHhHE....',
    '....EHhHE....',
    '....EHhHE....',
    '....EHhHE....',
    '....EHhHE....',
    '....EHhHE....',
    '....EGGGE....',
    '...EGGJGGE...',
    '..EGGGGGGGE..',
    '...EEEEEEE...',
  ];

  // ───────────────── 철퇴 ─────────────────
  static const List<String> _mace = [
    '......E......',
    '.....EBE.....',
    '...EEEBEEE...',
    '..EBBBBBBbE..',
    '.EBBRBPBBbbE.',
    'EEBBBBBBBbbEE',
    'EBBPBBJBBPbbE',
    'EEBBBBBBBbbEE',
    '.EBBBBPBRbbE.',
    '..EbbbbbbbE..',
    '...EEEGEEE...',
    '....EGGGE....',
    '....EHhHE....',
    '....EHhHE....',
    '....EHhHE....',
    '....EHhHE....',
    '....EHhHE....',
    '....EHhHE....',
    '....EHhHE....',
    '....EHhHE....',
    '....EGGGE....',
    '....EGJGE....',
    '....EEEEE....',
  ];

  // 전설의 철퇴: 가시가 사방으로 뻗은 별 모양 머리, 가운데 큰 보석.
  static const List<String> _maceLegend = [
    '..E...E...E..',
    '..EE.EBE.EE..',
    '...EEBBbEE...',
    '.EEBBBBBBbEE.',
    'EBBBPBBBPbbbE',
    '.EBBBGGGBbbE.',
    'EEBBGJJJGbbEE',
    '.EBBBGGGBbbE.',
    'EBBBPBBBPbbbE',
    '.EEbbbbbbbEE.',
    '...EEbbbEE...',
    '..E.EEGEE.E..',
    '....EGJGE....',
    '....EHhHE....',
    '....EHhHE....',
    '....EHhHE....',
    '....EHhHE....',
    '....EHhHE....',
    '....EHhHE....',
    '....EGGGE....',
    '...EGGJGGE...',
    '....EEEEE....',
  ];

  // ───────────────── 도끼 ─────────────────
  // 도끼: 쐐기 모양 큰 날(바깥 날은 밝고 손잡이 쪽은 어둡게), 손잡이 묶음 두 줄, 뒤쪽 작은 뿔.
  static const List<String> _axe = [
    '.EEE...EEEEE..',
    'EBBbE..EGJGE..',
    'EBBBbE.EGGGE..',
    'EBBBbbEEHhHE..',
    'EBRBBbbEHhHEE.',
    'EBBPBbbEGGGEBE',
    'EBBBPbbEHhHEbE',
    'EBBBBbrEGGGEE.',
    'EBBBBbbEHhHE..',
    'EBBBbbEEHhHE..',
    'EBBBbE.EHhHE..',
    'EBBbE..EHhHE..',
    '.EEE...EHhHE..',
    '.......EHhHE..',
    '.......EHhHE..',
    '.......EHhHE..',
    '.......EHhHE..',
    '.......EHhHE..',
    '.......EHhHE..',
    '.......EHhHE..',
    '.......EHhHE..',
    '.......EGGGE..',
    '......EGGJGGE.',
    '.......EEEEE..',
  ];

  // 전설의 도끼: 양쪽에 쐐기 날이 달린 쌍날 도끼, 위로 솟은 창끝, 손잡이에 보석 두 개.
  static const List<String> _axeLegend = [
    '.......E.......',
    '......EBE......',
    '......EBE......',
    '.EE..EEBEE..EE.',
    'EBbE.EGJGE.EbBE',
    'EBBbEEGGGEEbBBE',
    'EBBbbEHhHEbbBBE',
    'EBPbbEGGGEbbPBE',
    'EBBPbEGJGEbPBBE',
    'EBPbbEGGGEbbPBE',
    'EBBbbEHhHEbbBBE',
    'EBBbEEHhHEEbBBE',
    'EBbE.EHhHE.EbBE',
    '.EE..EHhHE..EE.',
    '.....EHhHE.....',
    '.....EHhHE.....',
    '.....EHhHE.....',
    '.....EHhHE.....',
    '.....EHhHE.....',
    '.....EHhHE.....',
    '.....EHhHE.....',
    '.....EHhHE.....',
    '.....EGGGE.....',
    '....EGGJGGE....',
    '.....EEEEE.....',
  ];

  // ───────────────── 방패 ─────────────────
  static const List<String> _shield = [
    'EEEEEEEEEEEEE',
    'EGGGGGGGGGGGE',
    'EGBBBBBBBBbGE',
    'EGBRBBPBBBbGE',
    'EGBBBPJPBBbGE',
    'EGBBBBPBBRbGE',
    'EGBPBBBBBPbGE',
    'EGBBBBBBBBbGE',
    '.EGBRBBBBbGE.',
    '.EGBBBPBBbGE.',
    '..EGBBBBbGE..',
    '..EGBBRbbGE..',
    '...EGBBbGE...',
    '....EGbGE....',
    '.....EGE.....',
    '......E......',
  ];

  // 전설의 방패: 위에 보석 왕관, 양옆 날개, 한가운데 큰 보석 문장.
  static const List<String> _shieldLegend = [
    '......EEE......',
    '.....EGJGE.....',
    'EE.EEEGGGEEE.EE',
    'EGEGGGGGGGGGEGE',
    'EGGBBBBBBBBbGGE',
    'EGBBPBBBBBPbbGE',
    '.EGBBPBJBPBbGE.',
    '.EGBBBPJPBBbGE.',
    '.EGBJJJJJJJbGE.',
    '.EGBBBPJPBBbGE.',
    '..EGBBBJBBbGE..',
    '..EGBPBBBPbGE..',
    '...EGBBBBbGE...',
    '....EGBBbGE....',
    '.....EGbGE.....',
    '......EGE......',
    '.......E.......',
  ];

  /// 모든 픽셀 지도(검사용). 줄 길이가 고르고 모르는 글자가 없는지 테스트에서 본다.
  static Iterable<List<String>> get allMaps => [
    for (final kind in WeaponKind.values)
      for (final tier in [WeaponTier.rusty, WeaponTier.legendary])
        mapFor(kind, tier),
  ];
}
