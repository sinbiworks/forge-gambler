import 'package:material_ui/material_ui.dart';

import '../../logic/charm.dart';
import '../../logic/run_state.dart';
import '../../nav/routes.dart';
import '../charm_badge.dart';
import '../palette.dart';
import 'game_page.dart';

/// 6. 부적 상점. 하루 정산 뒤에 들러 부적을 고르는 곳이다.
///
/// 9단계(부적 카드): 오늘의 부적 3장 중 1장을 무료로 받는다. 칸이 다 찼으면
/// 뺄 부적을 하나 골라 바꾼다. 10단계(상점)에서 가격(일반 30·희귀 60·전설 120골드),
/// 새로고침, 팔기가 들어오면서 '무료 1장'은 '골드로 사기'로 바뀐다.
class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key, required this.run});

  final RunState run;

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  RunState get run => widget.run;

  Future<void> _pick(Charm charm) async {
    final session = run.session;
    if (session == null || !run.canPickCharm) return;

    int? replace;
    if (session.charms.isFull) {
      // 칸이 다 찼으면 뺄 부적을 고른다(기획안: 칸이 차면 하나를 팔아야 새로 넣을 수 있다).
      replace = await showDialog<int>(
        context: context,
        builder: (context) => SimpleDialog(
          backgroundColor: Palette.night,
          title: Text(
            '${charm.name} 대신 뺄 부적',
            style: const TextStyle(color: Palette.text, fontSize: 17),
          ),
          children: [
            for (final (i, c) in session.charms.charms.indexed)
              SimpleDialogOption(
                key: ValueKey('replace-$i'),
                onPressed: () => Navigator.pop(context, i),
                child: Row(
                  children: [
                    CharmBadge(charm: c, size: 36),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        c.name,
                        style: const TextStyle(color: Palette.text),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      );
      if (replace == null) return;
    }
    setState(() => run.pickCharm(charm, replaceIndex: replace));
  }

  @override
  Widget build(BuildContext context) {
    final session = run.session;
    final offers = run.shopOffers();
    final owned = session?.charms.charms ?? const <Charm>[];
    final slots = session?.charms.slots ?? 5;
    final canPick = run.canPickCharm && session != null;

    return GamePage(
      title: '부적 상점',
      onHome: () => confirmLeaveRun(context),
      children: [
        Text(
          '가진 골드 ${run.gold}',
          style: const TextStyle(fontSize: 18, color: Palette.glowGold),
        ),
        const SizedBox(height: 6),
        Text(
          canPick ? '오늘의 부적 3장 중 1장을 무료로 받을 수 있어요' : '오늘 부적을 받았어요. 내일 또 와요!',
          key: const ValueKey('shop-status'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, color: Palette.textDim),
        ),
        const SizedBox(height: 12),
        if (offers.isEmpty)
          const ComingSoonBox(note: '부적 목록을 읽지 못했어요')
        else
          for (final charm in offers)
            _OfferCard(
              charm: charm,
              enabled: canPick,
              onPick: () => _pick(charm),
            ),
        const SizedBox(height: 8),
        const Text('내 부적', style: TextStyle(fontSize: 14, color: Palette.text)),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var i = 0; i < slots; i++)
              CharmBadge(charm: i < owned.length ? owned[i] : null, size: 46),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          '골드로 사기·새로고침·팔기는 10단계에서 열려요',
          style: TextStyle(fontSize: 12, color: Palette.textDim),
        ),
        const SizedBox(height: 16),
        MenuButton(
          label: '다음 날 영업',
          primary: true,
          onPressed: () {
            run.nextDay();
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

/// 상점에 놓인 부적 한 장: 그림, 이름·등급, 효과, [받기] 버튼.
class _OfferCard extends StatelessWidget {
  const _OfferCard({
    required this.charm,
    required this.enabled,
    required this.onPick,
  });

  final Charm charm;
  final bool enabled;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final rim = colorForRarity(charm.rarity);
    return Container(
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
              ],
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            key: ValueKey('pick-${charm.id}'),
            onPressed: enabled ? onPick : null,
            child: Text(
              '받기',
              style: TextStyle(
                color: enabled ? Palette.forgeLight : Palette.stoneLight,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
