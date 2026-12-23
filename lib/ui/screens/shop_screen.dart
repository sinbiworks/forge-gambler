import 'package:material_ui/material_ui.dart';

import '../../audio/sound_board.dart';
import '../../logic/charm.dart';
import '../../logic/charm_shop.dart';
import '../../logic/run_state.dart';
import '../../nav/routes.dart';
import '../../save/auto_save.dart';
import '../charm_badge.dart';
import '../curse_badge.dart';
import '../palette.dart';
import 'game_page.dart';

/// 6. 부적 상점. 하루 정산 뒤에 들러 골드로 부적을 사고판다(10단계).
///
/// 일반 모드 규칙(docs/CHARMS.md 1절):
/// - 해금한 부적 전부를 등급별 탭(일반 · 희귀 · 에픽 · 전설)에 고정 목록으로 진열한다.
/// - 값은 일반 30 · 희귀 60 · 에픽 100 · 전설 150골드. 같은 부적은 두 장 가질 수 없다.
/// - 하드 모드(17단계): 카드마다 살 때 붙는 제약(대가)이 보이고, 사면 판 끝까지 남는다.
/// - 무한 모드(18단계): 탭 없이 무작위 4장, [새로고침](10골드, 누를 때마다 +10),
///   칸이 꽉 차면 사는 순간 버릴 부적을 고른다(돌려받는 골드 없음).
/// - 칸(5칸)이 꽉 차면 살 수 없다. 위쪽 '내 부적' 칸을 눌러 산 값의 절반에 팔아 비운다.
/// - 사고 나서도 가장 싼 망치질 한 번 값은 남아야 한다(다음 날 영업을 못 하면 판이 끝나서).
/// 실제 규칙 계산은 logic/charm_shop.dart가 하고, 이 화면은 보여 주고 누른 것을 전한다.
class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key, required this.run});

  final RunState run;

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  RunState get run => widget.run;

  /// 부적을 사고팔 때마다 판을 저장한다(자동 저장, 14단계).
  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    AutoSave.instance.save(run);
  }

  /// 지금 보고 있는 등급 탭.
  CharmRarity _tab = CharmRarity.common;

  /// 바로 전에 사거나 판 결과 한 줄. null이면 기본 안내를 보인다.
  String? _notice;
  bool _noticeIsError = false;

  Future<void> _buy(Charm charm) async {
    final shop = run.shop;
    final session = run.session;
    if (shop == null) return;
    final price = run.priceOf(charm);
    final curse = run.curseFor(charm); // 하드 모드: 사면 붙는 제약
    int? discard;
    // 무한 모드: 칸이 꽉 찼으면 버릴 부적을 먼저 고른다(살 수 있을 때만 묻는다).
    if (session != null &&
        session.charms.isFull &&
        shop.rules.fullSlotPolicy == FullSlotPolicy.discardOnBuy &&
        run.canBuy(charm) == BuyResult.bought) {
      discard = await _pickDiscard(charm, session.charms.charms);
      if (discard == null || !mounted) return;
    }
    final dropped = discard == null ? null : session!.charms.charms[discard];
    final result = run.buyCharm(charm, discardIndex: discard);
    setState(() {
      if (result == BuyResult.bought) {
        SoundBoard.instance.play(Sfx.coin); // 22단계: 사는 소리
        _notice = curse == null
            ? '${withObject(charm.name)} 샀어요 (-$price골드)'
            : '${withObject(charm.name)} 샀어요 (-$price골드) · 대가: ${curse.name}';
        if (dropped != null) {
          _notice = '$_notice · ${withObject(dropped.name)} 버렸어요';
        }
        _noticeIsError = false;
      } else {
        _notice = result.message;
        _noticeIsError = true;
      }
    });
  }

  /// 무한 모드: 칸이 꽉 찼을 때 버릴 부적을 고르는 창. 고른 칸 번호, 그만두면 null.
  Future<int?> _pickDiscard(Charm incoming, List<Charm> owned) {
    return showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const ValueKey('discard-pick'),
        backgroundColor: Palette.night,
        shape: const RoundedRectangleBorder(),
        title: Text(
          '${withObject(incoming.name)} 넣으려면 하나를 버려요',
          style: const TextStyle(color: Palette.text, fontSize: 17),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '버린 부적은 골드를 돌려받지 못해요. 나중에 진열에 다시 나올 수 있어요.',
              style: TextStyle(color: Palette.textDim, fontSize: 13),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < owned.length; i++)
                  GestureDetector(
                    key: ValueKey('discard-$i'),
                    onTap: () => Navigator.pop(dialogContext, i),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CharmBadge(charm: owned[i], size: 46),
                        const SizedBox(height: 2),
                        SizedBox(
                          width: 56,
                          child: Text(
                            owned[i].name,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            style: const TextStyle(
                              fontSize: 10,
                              color: Palette.text,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('그만두기', style: TextStyle(color: Palette.textDim)),
          ),
        ],
      ),
    );
  }

  /// 무한 모드: 진열을 새로 굴린다.
  void _refresh() {
    final cost = run.refreshCost;
    final result = run.refreshShop();
    setState(() {
      if (result == BuyResult.bought) {
        _notice = '진열을 새로 바꿨어요 (-$cost골드)';
        _noticeIsError = false;
      } else {
        _notice = result.message;
        _noticeIsError = true;
      }
    });
  }

  Future<void> _sell(int index) async {
    final shop = run.shop;
    final session = run.session;
    if (shop == null || session == null) return;
    final charm = session.charms.charms[index];
    final gold = shop.sellPriceOf(charm);

    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Palette.night,
        title: Text(
          '${withObject(charm.name)} 팔까요?',
          style: const TextStyle(color: Palette.text, fontSize: 17),
        ),
        content: Text(
          '$gold골드를 받아요(산 값의 절반). 다시 사려면 제값을 내야 해요.',
          style: const TextStyle(color: Palette.textDim, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('그만두기', style: TextStyle(color: Palette.textDim)),
          ),
          TextButton(
            key: const ValueKey('confirm-sell'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              '팔기',
              style: TextStyle(color: Palette.forgeLight),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final got = run.sellCharm(index);
    if (got == null) return;
    setState(() {
      _notice = '${withObject(charm.name)} 팔았어요 (+$got골드)';
      _noticeIsError = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = run.session;
    final shop = run.shop;
    final stock = run.shopStock();
    final owned = session?.charms.charms ?? const <Charm>[];
    final slots = session?.charms.slots ?? 5;
    final openSlots = session?.charms.openSlots ?? slots; // 깨진 슬롯이면 줄어든다
    final curses = session?.charms.curses ?? const <Curse>[];
    final hard = shop?.rules.cursesOnBuy ?? false;
    final random = shop?.rules.randomStock ?? false; // 무한 모드
    final refreshCost = run.refreshCost;
    final inTab = stock.where((c) => c.rarity == _tab).toList();

    final defaultNotice = random
        ? (owned.length >= openSlots
              ? '칸이 꽉 찼어요. 사면 가진 부적 하나를 골라 버려요'
              : '오늘의 진열 ${stock.length}장 · 새로고침으로 바꿀 수 있어요')
        : owned.length >= openSlots
        ? '칸이 꽉 찼어요. 내 부적을 눌러 팔면 칸이 비어요'
        : hard
        ? '하드 모드: 부적을 사면 카드에 적힌 대가가 붙어요'
        : '해금한 부적 ${stock.length}종 · 일반 30 · 희귀 60 · 에픽 100 · 전설 150골드';

    return GamePage(
      title: '부적 상점',
      onHome: () => confirmLeaveRun(context),
      children: [
        Text(
          '가진 골드 ${run.gold}',
          key: const ValueKey('shop-gold'),
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: Palette.glowGold,
          ),
        ),
        const SizedBox(height: 10),

        // ── 내 부적: 칸을 누르면 판다 ──
        const Text('내 부적', style: TextStyle(fontSize: 14, color: Palette.text)),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var i = 0; i < slots; i++)
              GestureDetector(
                key: ValueKey('owned-$i'),
                onTap: i < owned.length ? () => _sell(i) : null,
                child: i >= openSlots
                    // 깨진 슬롯(제약)으로 잠긴 칸.
                    ? Container(
                        key: ValueKey('locked-slot-$i'),
                        width: 50,
                        height: 50,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Palette.stoneDark,
                          border: Border.all(color: Palette.destroy, width: 2),
                        ),
                        child: const Text(
                          '✕',
                          style: TextStyle(
                            fontSize: 22,
                            color: Palette.destroy,
                          ),
                        ),
                      )
                    : CharmBadge(
                        charm: i < owned.length ? owned[i] : null,
                        size: 50,
                      ),
              ),
          ],
        ),
        if (curses.isNotEmpty) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              const Text(
                '받은 제약',
                style: TextStyle(fontSize: 13, color: Palette.textDim),
              ),
              const SizedBox(width: 8),
              Expanded(child: CurseStrip(curses: curses, size: 20)),
            ],
          ),
        ],
        const SizedBox(height: 4),
        const Text(
          '가진 부적을 누르면 산 값의 절반에 팔 수 있어요',
          style: TextStyle(fontSize: 12, color: Palette.textDim),
        ),
        const SizedBox(height: 10),
        Text(
          _notice ?? defaultNotice,
          key: const ValueKey('shop-status'),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            color: _noticeIsError && _notice != null
                ? Palette.down
                : Palette.text,
          ),
        ),
        const SizedBox(height: 12),

        // ── 등급 탭(무한 모드는 탭 없이 4장을 한꺼번에) ──
        if (random)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              key: const ValueKey('shop-refresh'),
              onPressed: refreshCost == null ? null : _refresh,
              child: Text(
                '새로고침 (${refreshCost ?? 0}골드)',
                style: TextStyle(
                  fontSize: 14,
                  color: run.gold >= (refreshCost ?? 0)
                      ? Palette.forgeLight
                      : Palette.destroy,
                ),
              ),
            ),
          )
        else
          Row(
            children: [
              for (final r in CharmRarity.values)
                Expanded(
                  child: _RarityTab(
                    rarity: r,
                    count: stock.where((c) => c.rarity == r).length,
                    selected: r == _tab,
                    onTap: () => setState(() => _tab = r),
                  ),
                ),
            ],
          ),
        const SizedBox(height: 10),

        if (shop == null || stock.isEmpty)
          const ComingSoonBox(note: '부적 목록을 읽지 못했어요')
        else if (!random && inTab.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text(
              '아직 해금한 부적이 없어요',
              style: TextStyle(color: Palette.textDim),
            ),
          )
        else
          for (final charm in random ? stock : inTab)
            _OfferCard(
              charm: charm,
              price: run.priceOf(charm),
              owned: session?.charms.has(charm.id) ?? false,
              affordable: run.gold >= run.priceOf(charm),
              curse: hard ? run.curseFor(charm) : null,
              onBuy: () => _buy(charm),
            ),
        const SizedBox(height: 16),
        MenuButton(
          label: '다음 날 영업',
          primary: true,
          onPressed: () {
            run.nextDay();
            AutoSave.instance.save(run); // 다시 켜면 다음 날 영업부터.
            Navigator.pushReplacementNamed(
              context,
              Routes.forge,
              arguments: run,
            );
          },
        ),
      ],
    );
  }
}

/// 이름 뒤에 알맞은 목적격 조사(을/를)를 붙인다. 받침이 있으면 '을', 없으면 '를'.
/// 한글이 아닌 글자로 끝나면 '을(를)'.
String withObject(String name) {
  if (name.isEmpty) return name;
  final code = name.codeUnitAt(name.length - 1);
  if (code < 0xAC00 || code > 0xD7A3) return '$name을(를)';
  return (code - 0xAC00) % 28 == 0 ? '$name를' : '$name을';
}

/// 등급 탭 하나: '일반 5' 처럼 등급 이름과 진열된 수.
class _RarityTab extends StatelessWidget {
  const _RarityTab({
    required this.rarity,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final CharmRarity rarity;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final rim = colorForRarity(rarity);
    return GestureDetector(
      key: ValueKey('tab-${rarity.name}'),
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: selected ? Palette.nightMid : Palette.night,
          border: Border.all(
            color: selected ? rim : Palette.stone,
            width: selected ? 2 : 1,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          '${rarity.label} $count',
          style: TextStyle(
            fontSize: 14,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
            color: selected ? rim : Palette.textDim,
          ),
        ),
      ),
    );
  }
}

/// 상점에 놓인 부적 한 장: 그림, 이름·등급, 효과, 값과 [사기] 버튼.
class _OfferCard extends StatelessWidget {
  const _OfferCard({
    required this.charm,
    required this.price,
    required this.owned,
    required this.affordable,
    required this.onBuy,
    this.curse,
  });

  final Charm charm;
  final int price;
  final bool owned;
  final bool affordable;
  final VoidCallback onBuy;

  /// 하드 모드에서 이 부적을 사면 붙는 제약. 일반 모드는 null.
  final Curse? curse;

  @override
  Widget build(BuildContext context) {
    final rim = colorForRarity(charm.rarity);
    return Opacity(
      opacity: owned ? 0.55 : 1,
      child: Container(
        key: ValueKey('offer-${charm.id}'),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Palette.night,
          border: Border.all(color: rim, width: 2),
        ),
        child: Row(
          children: [
            CharmBadge(charm: charm, size: 48),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${charm.name} · ${charm.rarity.label}',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: rim,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    charm.text,
                    style: const TextStyle(fontSize: 12, color: Palette.text),
                  ),
                  // 하드 모드: 사면 붙는 대가(제약)를 미리 보여 준다.
                  if (curse != null && !owned) ...[
                    const SizedBox(height: 4),
                    Row(
                      key: ValueKey('curse-${charm.id}'),
                      children: [
                        CurseMark(curse: curse!, size: 16),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '대가: ${curse!.name} (${curse!.text})',
                            style: TextStyle(
                              fontSize: 11,
                              color: colorForCurseWeight(curse!.weight),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              children: [
                Text(
                  '$price골드',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    // 골드가 모자라면 값을 붉게.
                    color: affordable ? Palette.glowGold : Palette.destroy,
                  ),
                ),
                TextButton(
                  key: ValueKey('buy-${charm.id}'),
                  onPressed: owned ? null : onBuy,
                  child: Text(
                    owned ? '보유' : '사기',
                    style: TextStyle(
                      color: owned ? Palette.stoneLight : Palette.forgeLight,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
