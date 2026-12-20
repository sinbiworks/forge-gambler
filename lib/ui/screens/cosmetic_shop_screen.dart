import 'package:material_ui/material_ui.dart';

import '../../data/table_loader.dart';
import '../../logic/charm.dart';
import '../../logic/weapon.dart';
import '../../meta/cosmetics.dart';
import '../../meta/profile.dart';
import '../../meta/upgrades.dart';
import '../../save/auto_save.dart';
import '../anvil_painter.dart';
import '../charm_badge.dart';
import '../forge_look.dart';
import '../palette.dart';
import '../pixel_button.dart';
import 'game_page.dart';

/// 명성 상점의 탭 세 개(기획안: 영구 강화, 해금, 치장).
enum FameTab {
  upgrades('영구 강화'),
  unlocks('해금'),
  cosmetics('치장');

  const FameTab(this.label);
  final String label;
}

/// 7. 명성·치장 상점 화면(16단계). 판이 끝나면 쌓이는 명성으로 세 가지를 산다.
///
/// - 영구 강화: 시작 골드, 부적 칸, 하트, 성공 보정 등(다음 판부터 적용).
/// - 해금: 새 부적 25종을 명성으로 연다(일반 20 · 희귀 40 · 에픽 60 · 전설 90).
/// - 치장: 겉모습만 바꾼다. 사기 전에 위의 미리보기에 입혀 볼 수 있다.
///
/// 산 것은 [Profile]에 들어가고 바로 저장된다(AutoSave가 듣고 있다).
class CosmeticShopScreen extends StatefulWidget {
  const CosmeticShopScreen({super.key, this.initialTab = FameTab.upgrades});

  final FameTab initialTab;

  @override
  State<CosmeticShopScreen> createState() => _CosmeticShopScreenState();
}

class _CosmeticShopScreenState extends State<CosmeticShopScreen> {
  Profile get _profile => AutoSave.instance.profile;
  late FameTab _tab = widget.initialTab;

  /// 해금 탭에서 쓰는 부적 목록. 화면이 열릴 때 읽는다.
  CharmCatalog? _catalog;

  /// 치장 탭 미리보기에 입혀 보는 치장(사기 전에 입혀 보기).
  Cosmetic? _preview;

  /// 미리보기에 놓을 무기 종류와 단계.
  WeaponKind _previewWeapon = WeaponKind.sword;

  @override
  void initState() {
    super.initState();
    _profile.addListener(_changed);
    loadCharmCatalog().then((c) {
      if (mounted) setState(() => _catalog = c);
    });
  }

  @override
  void dispose() {
    _profile.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _say(String text) {
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(text), duration: const Duration(seconds: 2)),
      );
  }

  @override
  Widget build(BuildContext context) {
    return GamePage(
      title: '명성 상점',
      children: [
        Text(
          '명성 ${_profile.fame}',
          key: const ValueKey('fame'),
          style: const TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w700,
            color: Palette.glowGold,
          ),
        ),
        const Text(
          '판이 끝나면 명성이 쌓여요. 산 것은 다음 판부터 적용돼요',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: Palette.textDim),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            for (final t in FameTab.values)
              Expanded(
                child: _TabButton(
                  key: ValueKey('fame-tab-${t.name}'),
                  label: t.label,
                  selected: t == _tab,
                  onTap: () => setState(() => _tab = t),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        ...switch (_tab) {
          FameTab.upgrades => _upgradeRows(),
          FameTab.unlocks => _unlockRows(),
          FameTab.cosmetics => _cosmeticRows(),
        },
      ],
    );
  }

  // ───────────────────── 영구 강화 ─────────────────────

  List<Widget> _upgradeRows() => [
    for (final u in Upgrade.values)
      _ShopRow(
        key: ValueKey('upgrade-${u.name}'),
        title: '${u.label}  ${_levelDots(u)}',
        body: u == Upgrade.merchantFriend
            ? '${u.effect}\n(무한 모드 새로고침은 18단계에서 생겨요)'
            : u.effect,
        price: u.nextCost(_profile.upgradeLevel(u)),
        doneLabel: '최고 단계',
        affordable:
            (u.nextCost(_profile.upgradeLevel(u)) ?? 1 << 30) <= _profile.fame,
        actionLabel: '올리기',
        onAction: () {
          final r = _profile.buyUpgrade(u);
          _say(r == BuyResult.ok ? '${u.label}을(를) 올렸어요' : r.message);
        },
      ),
  ];

  String _levelDots(Upgrade u) {
    final lv = _profile.upgradeLevel(u);
    return '●' * lv + '○' * (u.maxLevel - lv);
  }

  // ───────────────────── 해금 ─────────────────────

  List<Widget> _unlockRows() {
    final catalog = _catalog;
    if (catalog == null) {
      return const [
        Padding(
          padding: EdgeInsets.all(24),
          child: Text('부적 목록을 읽는 중…', style: TextStyle(color: Palette.textDim)),
        ),
      ];
    }
    final locked = [
      for (final c in catalog.charms)
        if (!c.startsUnlocked) c,
    ];
    final opened = locked.where(_profile.isCharmUnlocked).length;
    return [
      Text(
        '새 부적 $opened/${locked.length}종 해금 · 처음 15종은 열려 있어요',
        key: const ValueKey('unlock-count'),
        style: const TextStyle(fontSize: 13, color: Palette.textDim),
      ),
      const SizedBox(height: 8),
      for (final c in locked)
        _ShopRow(
          key: ValueKey('unlock-${c.id}'),
          leading: CharmBadge(charm: c, size: 44),
          title: '${c.name} · ${c.rarity.label}',
          titleColor: colorForRarity(c.rarity),
          body: c.text,
          price: _profile.isCharmUnlocked(c)
              ? null
              : Profile.unlockCost(c.rarity),
          doneLabel: '해금함',
          affordable: Profile.unlockCost(c.rarity) <= _profile.fame,
          actionLabel: '해금',
          onAction: () {
            final r = _profile.unlockCharm(c);
            _say(r == BuyResult.ok ? '${c.name}이(가) 다음 판 상점에 나와요' : r.message);
          },
        ),
    ];
  }

  // ───────────────────── 치장 ─────────────────────

  List<Widget> _cosmeticRows() {
    final base = ForgeLook.of(_profile);
    final preview = _preview;
    final look = preview == null ? base : base.withPreview(preview);
    final weapon = preview?.weapon ?? _previewWeapon;
    return [
      // 미리보기: 간판, 벽 장식, 모루와 무기(+7 보석 장식 단계), 망치 버튼.
      SignBanner(look: look, height: 24),
      const SizedBox(height: 6),
      Container(
        key: const ValueKey('cosmetic-preview'),
        height: 170,
        decoration: BoxDecoration(
          color: Palette.nightDeep,
          border: Border.all(color: Palette.stone),
        ),
        child: CustomPaint(
          painter: WallDecorPainter(look.wall),
          child: CustomPaint(
            painter: AnvilPainter(
              level: 7,
              hasWeapon: true,
              weapon: weapon,
              look: look,
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
      const SizedBox(height: 6),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final k in WeaponKind.values)
            TextButton(
              key: ValueKey('preview-weapon-${k.name}'),
              onPressed: () => setState(() {
                _previewWeapon = k;
                if (_preview?.weapon != null) _preview = null;
              }),
              child: Text(
                k.label,
                style: TextStyle(
                  color: k == weapon ? Palette.forgeLight : Palette.textDim,
                ),
              ),
            ),
        ],
      ),
      PixelButton(
        label: '망치',
        width: 160,
        height: 48,
        fontSize: 20,
        color: look.hammerColors[0],
        pressedColor: look.hammerColors[1],
        shadowColor: look.hammerColors[2],
        clickSound: false,
        onPressed: () {},
      ),
      const SizedBox(height: 4),
      Text(
        preview == null ? '치장을 누르면 위에 입혀 볼 수 있어요' : '입혀 보는 중: ${preview.name}',
        key: const ValueKey('preview-label'),
        style: const TextStyle(fontSize: 12, color: Palette.textDim),
      ),
      const SizedBox(height: 10),
      for (final kind in CosmeticKind.values) ...[
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            '${kind.label} · ${kind.where}',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Palette.text,
            ),
          ),
        ),
        const SizedBox(height: 4),
        for (final c in Cosmetics.ofKind(kind)) _cosmeticRow(c),
        const SizedBox(height: 8),
      ],
    ];
  }

  Widget _cosmeticRow(Cosmetic c) {
    final owned = _profile.owns(c);
    final equipped = _profile.isEquipped(c);
    final canTakeOff =
        c.kind == CosmeticKind.weaponSkin || c.kind == CosmeticKind.wall;
    final String body;
    if (c.source == CosmeticSource.starter) {
      body = '처음부터 가진 기본';
    } else if (!c.forSale && !owned) {
      body = '상점에서 팔지 않아요. ${c.note ?? ''}';
    } else {
      body = c.weapon != null ? '${c.weapon!.label} 전용' : c.kind.where;
    }
    return _ShopRow(
      key: ValueKey('cosmetic-${c.id}'),
      leading: _Swatch(colors: c.colors, selected: _preview == c),
      title: c.name,
      titleColor: equipped ? Palette.glowGold : Palette.text,
      body: body,
      onTapRow: () => setState(() => _preview = _preview == c ? null : c),
      price: owned || !c.forSale ? null : c.price,
      doneLabel: owned
          ? (equipped ? (canTakeOff ? '벗기' : '입는 중') : '입히기')
          : '못 사요',
      doneEnabled: owned && (!equipped || canTakeOff),
      onDone: () {
        _profile.toggleEquip(c);
        setState(() => _preview = null);
      },
      affordable: c.price <= _profile.fame,
      actionLabel: '사기',
      onAction: () {
        final r = _profile.buyCosmetic(c);
        if (r == BuyResult.ok) {
          _profile.toggleEquip(c); // 사면 바로 입힌다.
          setState(() => _preview = null);
          _say('${c.name}을(를) 샀어요');
        } else {
          _say(r.message);
        }
      },
    );
  }
}

/// 탭 버튼 하나.
class _TabButton extends StatelessWidget {
  const _TabButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: selected ? Palette.nightMid : Palette.night,
          border: Border.all(
            color: selected ? Palette.glowGold : Palette.stone,
            width: selected ? 2 : 1,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 15,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
            color: selected ? Palette.glowGold : Palette.textDim,
          ),
        ),
      ),
    );
  }
}

/// 치장 색 견본(코드로 그린 작은 칸).
class _Swatch extends StatelessWidget {
  const _Swatch({required this.colors, required this.selected});

  final List<Color> colors;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        border: Border.all(
          color: selected ? Palette.forgeLight : Palette.stone,
          width: 2,
        ),
      ),
      child: Column(
        children: [
          for (final c in colors.take(3)) Expanded(child: Container(color: c)),
        ],
      ),
    );
  }
}

/// 상점 한 줄: (그림) 이름, 설명, 오른쪽에 값과 버튼.
/// [price]가 null이면 살 것이 없고 [doneLabel](예: 최고 단계, 해금함, 입히기)을 보여 준다.
class _ShopRow extends StatelessWidget {
  const _ShopRow({
    super.key,
    required this.title,
    required this.body,
    required this.price,
    required this.doneLabel,
    required this.affordable,
    required this.actionLabel,
    required this.onAction,
    this.leading,
    this.titleColor = Palette.text,
    this.onTapRow,
    this.onDone,
    this.doneEnabled = false,
  });

  final Widget? leading;
  final String title;
  final Color titleColor;
  final String body;
  final int? price;
  final String doneLabel;
  final bool affordable;
  final String actionLabel;
  final VoidCallback onAction;
  final VoidCallback? onTapRow;
  final VoidCallback? onDone;
  final bool doneEnabled;

  @override
  Widget build(BuildContext context) {
    final p = price;
    return GestureDetector(
      onTap: onTapRow,
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Palette.night,
          border: Border.all(color: Palette.stone),
        ),
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 8)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: titleColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    body,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Palette.textDim,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (p != null)
              PixelButton(
                key: const ValueKey('buy'),
                label: actionLabel,
                subLabel: '명성 $p',
                width: 84,
                height: 52,
                fontSize: 16,
                enabled: affordable,
                onPressed: onAction,
              )
            else
              PixelButton(
                key: const ValueKey('done'),
                label: doneLabel,
                width: 84,
                height: 52,
                fontSize: 14,
                enabled: doneEnabled && onDone != null,
                color: Palette.nightLight,
                pressedColor: Palette.nightMid,
                shadowColor: Palette.night,
                onPressed: onDone ?? () {},
              ),
          ],
        ),
      ),
    );
  }
}
