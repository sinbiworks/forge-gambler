import 'package:material_ui/material_ui.dart';

import '../../data/table_loader.dart';
import '../../logic/charm.dart';
import '../../logic/customer.dart';
import '../../logic/day_event.dart';
import '../../logic/weapon.dart';
import '../../meta/codex.dart';
import '../../save/auto_save.dart';
import '../charm_badge.dart';
import '../customer_portrait.dart';
import '../event_card.dart';
import '../palette.dart';
import '../weapon_sprites.dart';
import 'game_page.dart';

/// 도감 화면의 탭.
enum CodexTab {
  weapons('무기'),
  customers('손님'),
  charms('부적'),
  events('사건');

  const CodexTab(this.label);
  final String label;
}

/// 8. 도감 화면(21단계).
///
/// 판이 끝날 때마다 모인 기록을 네 칸으로 보여 준다.
/// - 무기: 무기 5종마다 가장 높게 납품한 단계. +10을 처음 납품하면 '전설'로 등록되고
///   명성 보너스를 받는다(기획안 무기 도감).
/// - 손님: 만난 손님 종류와 횟수.
/// - 부적: 한 판에서 한 번이라도 가져 본 부적(40종).
/// - 사건: 겪어 본 아침 사건 카드.
/// 아직 못 채운 칸은 어두운 그림자와 '?'로 보여 줘서 무엇이 남았는지 알게 한다.
class CodexScreen extends StatefulWidget {
  const CodexScreen({super.key, this.initialTab = CodexTab.weapons});

  final CodexTab initialTab;

  @override
  State<CodexScreen> createState() => _CodexScreenState();
}

class _CodexScreenState extends State<CodexScreen> {
  Codex get _codex => AutoSave.instance.profile.codex;
  late CodexTab _tab = widget.initialTab;

  /// 부적·사건 목록. 화면이 열릴 때 파일에서 읽는다.
  CharmCatalog? _catalog;

  /// 길게 누르거나 눌러서 고른 칸의 설명.
  String? _detail;

  @override
  void initState() {
    super.initState();
    loadCharmCatalog().then((c) {
      if (mounted) setState(() => _catalog = c);
    });
  }

  @override
  Widget build(BuildContext context) {
    return GamePage(
      title: '도감',
      children: [
        Text(
          _progressLine(),
          key: const ValueKey('codex-progress'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, color: Palette.textDim),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            for (final t in CodexTab.values)
              Expanded(
                child: _Tab(
                  key: ValueKey('codex-tab-${t.name}'),
                  label: t.label,
                  selected: t == _tab,
                  onTap: () => setState(() {
                    _tab = t;
                    _detail = null;
                  }),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        // 고른 칸 설명(부적·사건은 눌러야 보인다).
        if (_detail != null)
          Container(
            key: const ValueKey('codex-detail'),
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Palette.night,
              border: Border.all(color: Palette.stoneLight),
            ),
            child: Text(
              _detail!,
              style: const TextStyle(
                fontSize: 13,
                height: 1.5,
                color: Palette.text,
              ),
            ),
          ),
        ...switch (_tab) {
          CodexTab.weapons => _weaponRows(),
          CodexTab.customers => _customerRows(),
          CodexTab.charms => _charmGrid(),
          CodexTab.events => _eventGrid(),
        },
      ],
    );
  }

  /// 맨 위 한 줄: 전체 모은 수.
  String _progressLine() {
    final c = _catalog;
    final weapons = WeaponKind.values
        .where((k) => _codex.bestDelivered(k) != null)
        .length;
    final customers = CustomerKind.values.where(_codex.hasMet).length;
    final parts = [
      '전설 ${_codex.legendCount}/${WeaponKind.values.length}',
      '무기 $weapons/${WeaponKind.values.length}',
      '손님 $customers/${CustomerKind.values.length}',
      if (c != null) ...[
        '부적 ${_known(c.charms.map((e) => e.id), _codex.hasCharm)}/${c.charms.length}',
        '사건 ${_known(c.events.events.map((e) => e.id), _codex.hasEvent)}/${c.events.events.length}',
      ],
    ];
    return parts.join(' · ');
  }

  static int _known(Iterable<String> ids, bool Function(String) has) =>
      ids.where(has).length;

  // ───────────────────── 무기 ─────────────────────

  List<Widget> _weaponRows() => [
    const Text(
      '무기마다 +10을 처음 납품하면 전설로 등록되고 명성 '
      '+${CodexRules.legendBonus}을 받아요. 다섯 가지를 다 모으면 '
      '+${CodexRules.allLegendsBonus}을 더 받아요',
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 12, height: 1.5, color: Palette.textDim),
    ),
    const SizedBox(height: 10),
    for (final k in WeaponKind.values) _weaponRow(k),
  ];

  Widget _weaponRow(WeaponKind kind) {
    final best = _codex.bestDelivered(kind);
    final legend = _codex.isLegend(kind);
    final name = best == null ? '???' : weaponDisplayName(kind, best);
    return _Row(
      key: ValueKey('codex-weapon-${kind.name}'),
      highlight: legend ? Palette.glowGold : null,
      icon: SizedBox.square(
        dimension: 56,
        child: CustomPaint(
          painter: WeaponIconPainter(kind: kind, level: best),
        ),
      ),
      title: legend ? '★ $name' : name,
      body: best == null
          ? '${kind.label} · 아직 납품한 적이 없어요'
          : '${kind.label} · 최고 납품 +$best'
                '${legend ? ' · 전설 등록' : ' · 전설까지 +${CodexRules.legendLevel - best}'}',
    );
  }

  // ───────────────────── 손님 ─────────────────────

  List<Widget> _customerRows() => [
    for (final k in CustomerKind.values)
      _Row(
        key: ValueKey('codex-customer-${k.name}'),
        icon: _codex.hasMet(k)
            ? CustomerPortrait(kind: k, size: 56)
            : const CustomerPortrait(kind: null, size: 56),
        title: _codex.hasMet(k) ? k.label : '???',
        body: _codex.hasMet(k)
            ? '만난 횟수 ${_codex.customerCount(k)} · 목표 '
                  '${k.minTarget == k.maxTarget ? '+${k.minTarget}' : '+${k.minTarget}~+${k.maxTarget}'}'
                  ' · 보수 ${k.pay}골드\n"${k.line}"'
            : '${k.fromDay}일째부터 찾아와요',
      ),
  ];

  // ───────────────────── 부적 ─────────────────────

  List<Widget> _charmGrid() {
    final c = _catalog;
    if (c == null) return const [_Loading()];
    return [
      const Text(
        '한 판에서 한 번이라도 가져 본 부적이 채워져요. 눌러서 설명 보기',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12, color: Palette.textDim),
      ),
      const SizedBox(height: 10),
      for (final rarity in CharmRarity.values) ...[
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            rarity.label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: colorForRarity(rarity),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final charm in c.charms.where((e) => e.rarity == rarity))
              _charmCell(charm),
          ],
        ),
        const SizedBox(height: 12),
      ],
    ];
  }

  Widget _charmCell(Charm charm) {
    final known = _codex.hasCharm(charm.id);
    return GestureDetector(
      key: ValueKey('codex-charm-${charm.id}'),
      onTap: () => setState(
        () => _detail = known
            ? '${charm.name} (${charm.rarity.label})\n${charm.text}'
            : '아직 가져 본 적 없는 ${charm.rarity.label} 부적이에요',
      ),
      child: known ? CharmBadge(charm: charm, size: 52) : const _Unknown(),
    );
  }

  // ───────────────────── 사건 ─────────────────────

  List<Widget> _eventGrid() {
    final c = _catalog;
    if (c == null) return const [_Loading()];
    return [
      const Text(
        '아침에 나온 사건 카드가 채워져요. 눌러서 설명 보기',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12, color: Palette.textDim),
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [for (final e in c.events.events) _eventCell(e)],
      ),
    ];
  }

  Widget _eventCell(DayEvent event) {
    final known = _codex.hasEvent(event.id);
    return GestureDetector(
      key: ValueKey('codex-event-${event.id}'),
      onTap: () => setState(
        () => _detail = known
            ? '${event.name}\n${event.text}'
            : '아직 겪어 본 적 없는 사건이에요'
                  '${event.minDay > 1 ? ' (${event.minDay}일째부터 나와요)' : ''}',
      ),
      child: known
          ? Container(
              width: 52,
              height: 52,
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Palette.night,
                border: Border.all(color: toneColor(event.tone), width: 2),
              ),
              child: CustomPaint(painter: EventIconPainter(event.icon)),
            )
          : const _Unknown(),
    );
  }
}

/// 무기 5종 그림 하나를 칸에 맞춰 그린다. [level]이 null이면(아직 못 모음) 그림자만.
class WeaponIconPainter extends CustomPainter {
  const WeaponIconPainter({required this.kind, required this.level});

  final WeaponKind kind;
  final int? level;

  @override
  void paint(Canvas canvas, Size size) {
    final lv = level;
    final tier = WeaponTier.forLevel(lv ?? 0);
    final map = WeaponSprites.mapFor(kind, tier);
    final colors = WeaponSprites.colorsFor(kind, tier);
    final rows = map.length;
    final cols = map.first.length;
    final cell = size.shortestSide / (rows > cols ? rows : cols);
    final left = (size.width - cols * cell) / 2;
    final top = (size.height - rows * cell) / 2;
    final paint = Paint()..isAntiAlias = false;
    for (var y = 0; y < rows; y++) {
      final row = map[y];
      for (var x = 0; x < row.length; x++) {
        final ch = row[x];
        if (ch == '.') continue;
        // 못 모은 칸은 모양만 보이는 어두운 그림자로.
        final color = lv == null ? Palette.stone : colors[ch];
        if (color == null) continue;
        paint.color = color;
        canvas.drawRect(
          Rect.fromLTWH(
            left + x * cell,
            top + y * cell,
            cell + 0.5,
            cell + 0.5,
          ),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(WeaponIconPainter old) =>
      old.kind != kind || old.level != level;
}

/// 그림 하나와 제목·설명이 있는 한 줄.
class _Row extends StatelessWidget {
  const _Row({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.highlight,
  });

  final Widget icon;
  final String title;
  final String body;
  final Color? highlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Palette.night,
        border: Border.all(
          color: highlight ?? Palette.stone,
          width: highlight == null ? 1 : 2,
        ),
      ),
      child: Row(
        children: [
          icon,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: highlight ?? Palette.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: Palette.textDim,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 아직 못 채운 칸.
class _Unknown extends StatelessWidget {
  const _Unknown();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: Palette.stoneDark,
        border: Border.all(color: Palette.stone, width: 2),
      ),
      alignment: Alignment.center,
      child: const Text(
        '?',
        style: TextStyle(fontSize: 20, color: Palette.stoneLight),
      ),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(24),
    child: Text('불러오는 중…', style: TextStyle(color: Palette.textDim)),
  );
}

class _Tab extends StatelessWidget {
  const _Tab({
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
