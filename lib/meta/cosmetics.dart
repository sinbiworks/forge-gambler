// 치장 아이템(16단계 치장 상점). 확률과 규칙에는 아무 영향이 없고 겉모습만 바꾼다.
//
// 기획안 표: 망치 4(80~250), 모루 3(100~250), 무기 외형 5종 각 1(150~300),
// 대장간 간판 3(하드 전용 1 포함, 100~200), 벽 장식 4(60~150). 모두 19종.
// 무작위 뽑기 없이 모두 정해진 가격. 하드 전용 간판과 무한 모드 처음 달성 보상은
// 상점에서 팔지 않고 조건을 채워야 얻는다(17·18단계에서 준다).
//
// 그림은 모두 코드로 그린다(외부 그림 파일 없음): 같은 그림 코드에 색만 바꿔 끼운다.
// 새 치장을 더하려면 [Cosmetics.all]에 한 줄만 더하면 된다.

import 'dart:ui' show Color;

import '../logic/weapon.dart';

/// 치장 종류. [label]은 상점에 보이는 이름, [where]는 보이는 곳.
enum CosmeticKind {
  hammer('망치', '망치 버튼'),
  anvil('모루', '영업 화면 가운데'),
  weaponSkin('무기 외형', '모루 위 무기'),
  sign('대장간 간판', '홈과 영업 화면 위'),
  wall('벽 장식', '영업 화면 배경');

  const CosmeticKind(this.label, this.where);

  final String label;
  final String where;
}

/// 어떻게 얻는지.
enum CosmeticSource {
  /// 처음부터 가지고 있음(종류마다 기본 하나).
  starter,

  /// 명성으로 삼.
  shop,

  /// 하드 모드 첫 클리어(17단계에서 준다).
  hardClear,

  /// 무한 모드 처음 달성(+15, +20, 18단계에서 준다).
  endlessRecord,
}

/// 치장 아이템 하나. 종류마다 쓰는 색 칸이 다르다:
/// - 망치: [colors] = [버튼, 눌림, 그림자]
/// - 모루: [colors] = [윗면 빛, 몸통, 그늘]
/// - 무기 외형: [colors] = [손잡이 밝음, 손잡이 어둠, 테두리 장식, 보석], [weapon]은 그 무기
/// - 간판: [colors] = [판, 테두리, 글자]
/// - 벽 장식: [colors] = [밝음, 어둠, 강조], [wallPattern]은 그림 모양
class Cosmetic {
  const Cosmetic({
    required this.id,
    required this.kind,
    required this.name,
    required this.price,
    required this.colors,
    this.source = CosmeticSource.shop,
    this.weapon,
    this.wallPattern,
    this.note,
  });

  final String id;
  final CosmeticKind kind;
  final String name;

  /// 명성 값. 상점에서 팔지 않으면 0.
  final int price;
  final List<Color> colors;
  final CosmeticSource source;
  final WeaponKind? weapon;
  final WallPattern? wallPattern;

  /// 상점에서 팔지 않는 아이템의 얻는 방법 한 줄.
  final String? note;

  bool get forSale => source == CosmeticSource.shop;
}

/// 벽 장식 그림 모양(lib/ui/forge_look.dart가 픽셀로 그린다).
enum WallPattern { crossedSwords, crest, potionShelf, royalBanner }

/// 치장 목록.
class Cosmetics {
  Cosmetics._();

  static const List<Cosmetic> all = [
    // ── 망치(버튼 색) ──
    Cosmetic(
      id: 'hammer_basic',
      kind: CosmeticKind.hammer,
      name: '대장장이 망치',
      price: 0,
      source: CosmeticSource.starter,
      colors: [Color(0xFFF07A1F), Color(0xFFC2451B), Color(0xFF7A2410)],
    ),
    Cosmetic(
      id: 'hammer_bronze',
      kind: CosmeticKind.hammer,
      name: '청동 망치',
      price: 80,
      colors: [Color(0xFFC98A45), Color(0xFF9A6330), Color(0xFF5E3A18)],
    ),
    Cosmetic(
      id: 'hammer_silver',
      kind: CosmeticKind.hammer,
      name: '은 망치',
      price: 140,
      colors: [Color(0xFF9FB0C8), Color(0xFF6F809A), Color(0xFF3E4A5E)],
    ),
    Cosmetic(
      id: 'hammer_blackiron',
      kind: CosmeticKind.hammer,
      name: '흑철 망치',
      price: 190,
      colors: [Color(0xFF4A4458), Color(0xFF2F2A3A), Color(0xFF17141F)],
    ),
    Cosmetic(
      id: 'hammer_dragon',
      kind: CosmeticKind.hammer,
      name: '용비늘 망치',
      price: 250,
      colors: [Color(0xFF3FAE7A), Color(0xFF247454), Color(0xFF103D2C)],
    ),
    Cosmetic(
      id: 'hammer_star',
      kind: CosmeticKind.hammer,
      name: '별빛 망치',
      price: 0,
      source: CosmeticSource.endlessRecord,
      note: '무한 모드에서 +15를 처음 넘기면 얻어요.',
      colors: [Color(0xFF7A8CFF), Color(0xFF4E5BD0), Color(0xFF262C78)],
    ),
    // ── 모루 ──
    Cosmetic(
      id: 'anvil_basic',
      kind: CosmeticKind.anvil,
      name: '쇠 모루',
      price: 0,
      source: CosmeticSource.starter,
      colors: [Color(0xFF55566A), Color(0xFF2B2B33), Color(0xFF231F2E)],
    ),
    Cosmetic(
      id: 'anvil_copper',
      kind: CosmeticKind.anvil,
      name: '구리 모루',
      price: 100,
      colors: [Color(0xFFD08A5A), Color(0xFF8E4E2C), Color(0xFF4E2A18)],
    ),
    Cosmetic(
      id: 'anvil_obsidian',
      kind: CosmeticKind.anvil,
      name: '흑요석 모루',
      price: 180,
      colors: [Color(0xFF8A6BC8), Color(0xFF241A38), Color(0xFF120C1E)],
    ),
    Cosmetic(
      id: 'anvil_gold',
      kind: CosmeticKind.anvil,
      name: '황금 모루',
      price: 250,
      colors: [Color(0xFFFFE08A), Color(0xFFC99528), Color(0xFF6E4A10)],
    ),
    Cosmetic(
      id: 'anvil_flame',
      kind: CosmeticKind.anvil,
      name: '불꽃 모루',
      price: 0,
      source: CosmeticSource.endlessRecord,
      note: '무한 모드에서 +20을 처음 넘기면 얻어요.',
      colors: [Color(0xFFFFB347), Color(0xFFC2451B), Color(0xFF5A1408)],
    ),
    // ── 무기 외형(무기 종류마다 하나, 기본은 원래 색) ──
    Cosmetic(
      id: 'skin_sword_frost',
      kind: CosmeticKind.weaponSkin,
      weapon: WeaponKind.sword,
      name: '서리 검',
      price: 150,
      colors: [
        Color(0xFF5AB4FF),
        Color(0xFF2A5E9A),
        Color(0xFFBFE6FF),
        Color(0xFF8AF0FF),
      ],
    ),
    Cosmetic(
      id: 'skin_hammer_lava',
      kind: CosmeticKind.weaponSkin,
      weapon: WeaponKind.hammer,
      name: '용암 망치',
      price: 200,
      colors: [
        Color(0xFF3A2A2A),
        Color(0xFF1E1414),
        Color(0xFFF07A1F),
        Color(0xFFFF5A2E),
      ],
    ),
    Cosmetic(
      id: 'skin_mace_thorn',
      kind: CosmeticKind.weaponSkin,
      weapon: WeaponKind.mace,
      name: '가시나무 철퇴',
      price: 180,
      colors: [
        Color(0xFF6E8A3A),
        Color(0xFF3E5220),
        Color(0xFF9BC45A),
        Color(0xFFE5484D),
      ],
    ),
    Cosmetic(
      id: 'skin_axe_north',
      kind: CosmeticKind.weaponSkin,
      weapon: WeaponKind.axe,
      name: '북방 도끼',
      price: 250,
      colors: [
        Color(0xFF8A6A4A),
        Color(0xFF54402A),
        Color(0xFFD9D2C4),
        Color(0xFF5AB4FF),
      ],
    ),
    Cosmetic(
      id: 'skin_shield_royal',
      kind: CosmeticKind.weaponSkin,
      weapon: WeaponKind.shield,
      name: '왕실 방패',
      price: 300,
      colors: [
        Color(0xFF7A1E3A),
        Color(0xFF4A1024),
        Color(0xFFFFC22E),
        Color(0xFF5AB4FF),
      ],
    ),
    // ── 대장간 간판 ──
    Cosmetic(
      id: 'sign_basic',
      kind: CosmeticKind.sign,
      name: '나무 간판',
      price: 0,
      source: CosmeticSource.starter,
      colors: [Color(0xFF6B4A2E), Color(0xFF3E2A18), Color(0xFFFFF4E0)],
    ),
    Cosmetic(
      id: 'sign_iron',
      kind: CosmeticKind.sign,
      name: '쇠 간판',
      price: 100,
      colors: [Color(0xFF55566A), Color(0xFF2B2B33), Color(0xFFDCE6F4)],
    ),
    Cosmetic(
      id: 'sign_lantern',
      kind: CosmeticKind.sign,
      name: '등불 간판',
      price: 200,
      colors: [Color(0xFF3A2A18), Color(0xFFFFB347), Color(0xFFFFE08A)],
    ),
    Cosmetic(
      id: 'sign_hard',
      kind: CosmeticKind.sign,
      name: '핏빛 간판',
      price: 0,
      source: CosmeticSource.hardClear,
      note: '하드 모드를 처음 클리어하면 얻어요.',
      colors: [Color(0xFF5A1420), Color(0xFFE5484D), Color(0xFFFFF4E0)],
    ),
    // ── 벽 장식(기본은 없음) ──
    Cosmetic(
      id: 'wall_swords',
      kind: CosmeticKind.wall,
      name: '교차한 검',
      price: 60,
      wallPattern: WallPattern.crossedSwords,
      colors: [Color(0xFFB4ADA4), Color(0xFF77706A), Color(0xFF6B3A1E)],
    ),
    Cosmetic(
      id: 'wall_crest',
      kind: CosmeticKind.wall,
      name: '방패 문장',
      price: 90,
      wallPattern: WallPattern.crest,
      colors: [Color(0xFF4F72A8), Color(0xFF2A3E66), Color(0xFFFFD34D)],
    ),
    Cosmetic(
      id: 'wall_potions',
      kind: CosmeticKind.wall,
      name: '약병 선반',
      price: 120,
      wallPattern: WallPattern.potionShelf,
      colors: [Color(0xFF8A6A4A), Color(0xFF5FD068), Color(0xFFB878FF)],
    ),
    Cosmetic(
      id: 'wall_banner',
      kind: CosmeticKind.wall,
      name: '왕실 깃발',
      price: 150,
      wallPattern: WallPattern.royalBanner,
      colors: [Color(0xFF7A1E3A), Color(0xFF4A1024), Color(0xFFFFC22E)],
    ),
  ];

  static Cosmetic? byId(String? id) {
    if (id == null) return null;
    for (final c in all) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// 처음부터 가진 것(종류마다 기본 하나. 무기 외형·벽 장식은 기본이 "없음").
  static Iterable<Cosmetic> get starters =>
      all.where((c) => c.source == CosmeticSource.starter);

  /// 상점에서 파는 것.
  static Iterable<Cosmetic> get forSale => all.where((c) => c.forSale);

  static Iterable<Cosmetic> ofKind(CosmeticKind kind) =>
      all.where((c) => c.kind == kind);
}
