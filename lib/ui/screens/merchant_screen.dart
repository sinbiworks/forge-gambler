import 'package:material_ui/material_ui.dart';

import '../../logic/charm.dart';
import '../../logic/run_state.dart';
import '../../nav/routes.dart';
import '../../save/auto_save.dart';
import '../charm_badge.dart';
import '../palette.dart';
import 'game_page.dart';
import 'shop_screen.dart' show withObject;

/// 떠돌이 상인(11단계). 3일째 하루 정산 뒤에 한 번 찾아온다.
///
/// 기획안: "부적 하나를 강화하거나, 평판 1을 내고 전설 부적 1장을 고른다". 둘 중 하나만 고른다.
///   - 전설 부적: 해금한 전설 부적 중 가진 것을 뺀 최대 3장을 늘어놓고, 하나를 고르면
///     평판 하트 1개를 내고 그 부적을 받는다. 칸이 꽉 찼으면 버릴 부적을 하나 고른다
///     (버린 부적은 골드를 돌려받지 않는다).
///   - 부적 강화: 가진 부적 하나를 골라 이로운 수치를 1.5배로 키운다(공짜).
///     고르기 전에 확인 창을 띄운다(강화하면 전설 부적은 못 받으니까).
/// 그냥 지나가도 된다: [부적 상점]이나 [다음 날 영업]을 누르면 상인은 떠난다.
/// 규칙 계산은 [RunState]가 하고, 이 화면은 보여 주고 누른 것을 전한다.
class MerchantScreen extends StatefulWidget {
  const MerchantScreen({super.key, required this.run});

  final RunState run;

  @override
  State<MerchantScreen> createState() => _MerchantScreenState();
}

class _MerchantScreenState extends State<MerchantScreen> {
  RunState get run => widget.run;

  /// 상인에게 부적을 받거나 강화할 때마다 판을 저장한다(자동 저장, 14단계).
  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    AutoSave.instance.save(run);
  }

  /// 바로 전 결과 한 줄. null이면 기본 안내.
  String? _notice;
  bool _noticeIsError = false;

  Future<void> _take(Charm charm) async {
    final session = run.session;
    if (session == null) return;
    int? replace;
    // 칸이 꽉 찼으면 버릴 부적부터 고른다.
    if (session.charms.isFull) {
      replace = await _pickReplace(charm);
      if (replace == null || !mounted) return;
    }
    final result = run.takeFromMerchant(charm, replaceIndex: replace);
    setState(() {
      if (result == MerchantResult.ok) {
        _notice = '${withObject(charm.name)} 받았어요 (평판 -1)';
        _noticeIsError = false;
      } else {
        _notice = result.message;
        _noticeIsError = true;
      }
    });
  }

  /// [index]번 칸의 부적을 강화한다. 확인 창에서 '강화하기'를 눌러야 한다.
  Future<void> _empower(int index) async {
    final charm = run.session?.charms.charms[index];
    if (charm == null) return;
    final yes = await _confirmEmpower(charm);
    if (yes != true || !mounted) return;
    final result = run.empowerAtMerchant(index);
    setState(() {
      if (result == MerchantResult.ok) {
        _notice = '${withObject(charm.name)} 강화했어요 (효과 1.5배)';
        _noticeIsError = false;
      } else {
        _notice = result.message;
        _noticeIsError = true;
      }
    });
  }

  /// 강화 확인 창. 지금 효과와 강화 뒤 효과를 나란히 보여 준다.
  Future<bool?> _confirmEmpower(Charm charm) {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Palette.night,
        shape: const RoundedRectangleBorder(),
        title: Text(
          '${withObject(charm.name)} 강화할까요?',
          style: const TextStyle(color: Palette.text, fontSize: 16),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '지금: ${charm.text}',
              style: const TextStyle(color: Palette.textDim, fontSize: 13),
            ),
            const SizedBox(height: 4),
            Text(
              '강화 뒤: ${charm.empoweredText ?? charm.text}',
              style: const TextStyle(color: Palette.glowGold, fontSize: 13),
            ),
            const SizedBox(height: 8),
            const Text(
              '강화하면 상인은 떠나요. 전설 부적은 받을 수 없어요',
              style: TextStyle(color: Palette.textDim, fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('그만두기', style: TextStyle(color: Palette.textDim)),
          ),
          TextButton(
            key: const ValueKey('empower-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              '강화하기',
              style: TextStyle(color: Palette.glowGold),
            ),
          ),
        ],
      ),
    );
  }

  /// 칸이 꽉 찼을 때 버릴 부적을 고르는 창. 고른 칸 번호, 그만두면 null.
  Future<int?> _pickReplace(Charm incoming) {
    final owned = run.session!.charms.charms;
    return showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Palette.night,
        shape: const RoundedRectangleBorder(),
        title: Text(
          '어떤 부적을 버리고 ${withObject(incoming.name)} 받을까요?',
          style: const TextStyle(color: Palette.text, fontSize: 16),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '버린 부적은 골드를 돌려받지 않아요',
              style: TextStyle(color: Palette.textDim, fontSize: 13),
            ),
            const SizedBox(height: 8),
            for (final (i, c) in owned.indexed)
              TextButton(
                key: ValueKey('replace-$i'),
                onPressed: () => Navigator.pop(context, i),
                child: Text(
                  '${c.name} (${c.rarity.label})',
                  style: TextStyle(color: colorForRarity(c.rarity)),
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('그만두기', style: TextStyle(color: Palette.textDim)),
          ),
        ],
      ),
    );
  }

  void _go(String route) {
    // 상인을 만나고 나가면 상인은 떠난다(다음에 다시 오지 않는다).
    if (run.merchantHere) run.leaveMerchant();
    if (route == Routes.forge) {
      run.nextDay();
      AutoSave.instance.save(run);
    }
    Navigator.pushReplacementNamed(context, route, arguments: run);
  }

  @override
  Widget build(BuildContext context) {
    final here = run.merchantHere;
    final offers = here ? run.merchantOffers() : const <Charm>[];
    final hearts = run.reputation;
    final owned = here
        ? (run.session?.charms.charms ?? const <Charm>[])
        : const <Charm>[];
    final defaultNotice = !here ? '상인이 짐을 싸서 떠났어요' : '둘 중 하나만 고를 수 있어요';
    // 전설 부적 쪽 안내 한 줄.
    final legendNote = offers.isEmpty
        ? '상인이 내놓을 전설 부적이 없대요(해금한 전설 부적을 다 가졌어요)'
        : hearts <= 1
        ? '평판이 하트 1개라 전설 부적은 받을 수 없어요'
        : '평판 하트 1개를 내면 전설 부적 1장을 받아요';
    // 부적 강화 쪽 안내 한 줄.
    final empowerNote = owned.isEmpty
        ? '가진 부적이 없어 강화할 수 없어요'
        : '가진 부적 하나의 효과를 1.5배로 키워요 (공짜)';

    return GamePage(
      title: '떠돌이 상인',
      onHome: () => confirmLeaveRun(context),
      children: [
        const Text(
          '"먼 나라에서 온 물건이오. 값은 골드가 아니라 당신의 이름값이오."',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14, color: Palette.textDim, height: 1.4),
        ),
        const SizedBox(height: 10),
        Text(
          '평판 ${'♥' * hearts}${'♡' * (widget.run.maxReputation - hearts).clamp(0, widget.run.maxReputation)}',
          key: const ValueKey('merchant-hearts'),
          style: const TextStyle(fontSize: 18, color: Palette.heart),
        ),
        const SizedBox(height: 8),
        Text(
          _notice ?? defaultNotice,
          key: const ValueKey('merchant-notice'),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            color: _noticeIsError ? Palette.destroy : Palette.text,
          ),
        ),
        if (here) ...[
          const SizedBox(height: 12),
          const _SectionTitle('1. 전설 부적 받기'),
          _SectionNote(legendNote, key: const ValueKey('merchant-legend-note')),
          for (final charm in offers)
            _MerchantCard(
              charm: charm,
              enabled: run.canTakeFromMerchant(charm) == MerchantResult.ok,
              onTake: () => _take(charm),
            ),
          const SizedBox(height: 8),
          const _SectionTitle('2. 부적 강화'),
          _SectionNote(
            empowerNote,
            key: const ValueKey('merchant-empower-note'),
          ),
          for (final (i, charm) in owned.indexed)
            _EmpowerCard(
              index: i,
              charm: charm,
              result: run.canEmpowerAtMerchant(i),
              onEmpower: () => _empower(i),
            ),
        ],
        const SizedBox(height: 12),
        MenuButton(label: '부적 상점', onPressed: () => _go(Routes.shop)),
        MenuButton(
          label: '다음 날 영업',
          primary: true,
          onPressed: () => _go(Routes.forge),
        ),
      ],
    );
  }
}

/// 상인이 늘어놓은 전설 부적 한 장.
class _MerchantCard extends StatelessWidget {
  const _MerchantCard({
    required this.charm,
    required this.enabled,
    required this.onTake,
  });

  final Charm charm;
  final bool enabled;
  final VoidCallback onTake;

  @override
  Widget build(BuildContext context) {
    final rim = colorForRarity(charm.rarity);
    return Container(
      key: ValueKey('merchant-${charm.id}'),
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
          TextButton(
            key: ValueKey('take-${charm.id}'),
            onPressed: enabled ? onTake : null,
            child: Text(
              '♥1 받기',
              style: TextStyle(
                color: enabled ? Palette.heart : Palette.stoneLight,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 상인 화면의 선택지 제목 한 줄.
class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Text(
      label,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: Palette.text,
      ),
    ),
  );
}

/// 선택지 아래 안내 한 줄.
class _SectionNote extends StatelessWidget {
  const _SectionNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 12, color: Palette.textDim),
    ),
  );
}

/// 강화할 수 있는 내 부적 한 장. 지금 효과와 강화 뒤 효과를 함께 보여 준다.
class _EmpowerCard extends StatelessWidget {
  const _EmpowerCard({
    required this.index,
    required this.charm,
    required this.result,
    required this.onEmpower,
  });

  final int index;
  final Charm charm;

  /// 이 부적을 강화할 수 있는지(ok가 아니면 그 까닭을 작게 보여 준다).
  final MerchantResult result;
  final VoidCallback onEmpower;

  @override
  Widget build(BuildContext context) {
    final rim = colorForRarity(charm.rarity);
    final enabled = result == MerchantResult.ok;
    return Container(
      key: ValueKey('empower-card-$index'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Palette.night,
        border: Border.all(color: rim, width: 1),
      ),
      child: Row(
        children: [
          CharmBadge(charm: charm, size: 40),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${charm.name} · ${charm.rarity.label}',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: rim,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  enabled
                      ? '→ ${charm.empoweredText ?? charm.text}'
                      : result.message,
                  style: TextStyle(
                    fontSize: 12,
                    color: enabled ? Palette.glowGold : Palette.textDim,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            key: ValueKey('empower-$index'),
            onPressed: enabled ? onEmpower : null,
            child: Text(
              '강화',
              style: TextStyle(
                color: enabled ? Palette.glowGold : Palette.stoneLight,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
