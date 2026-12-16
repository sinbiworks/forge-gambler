import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/table_loader.dart';
import '../logic/enhance_engine.dart';
import '../logic/enhance_table.dart';
import '../logic/forge_session.dart';
import 'anvil_painter.dart';
import 'palette.dart';
import 'pixel_button.dart';

/// 영업 화면(핵심 화면). 기획안 '화면 구성' 배치를 위에서 아래로 따른다.
///
/// 1. 맨 위 줄: 일차, 골드, 평판 하트
/// 2. 손님 카드 (손님은 4단계에서. 지금은 연습 영업 안내)
/// 3. 가운데: 모루 위 무기, 큰 단계 숫자, 결과 문구, 확률 막대, 열기 게이지
/// 4. 아래쪽: 화면 폭 절반 크기의 망치 버튼 (타이밍 게이지는 3단계에서)
/// 5. 맨 아래 줄: 부적 슬롯 5칸 (부적은 8단계에서)
///
/// 화면은 그리기만 하고, 규칙은 모두 [ForgeSession]이 처리한다.
class ForgeScreen extends StatefulWidget {
  /// [session]을 넣으면 그걸 쓴다(테스트에서 시드를 고정할 때).
  /// 없으면 앱에 들어 있는 확률표를 읽어 새 영업을 시작한다.
  const ForgeScreen({super.key, this.session});

  final ForgeSession? session;

  @override
  State<ForgeScreen> createState() => _ForgeScreenState();
}

class _ForgeScreenState extends State<ForgeScreen> {
  ForgeSession? _session;
  Object? _loadError;

  @override
  void initState() {
    super.initState();
    if (widget.session != null) {
      _session = widget.session;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    try {
      final table = await loadEnhanceTable();
      if (!mounted) return;
      setState(() => _session = ForgeSession(EnhanceEngine(table)));
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadError = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    return Scaffold(
      backgroundColor: Palette.nightDeep,
      body: SafeArea(
        child: session != null
            ? _ForgeBody(session: session)
            : Center(
                child: Text(
                  _loadError == null ? '대장간 불을 지피는 중…' : '확률표를 읽지 못했어요',
                  style: const TextStyle(color: Palette.textDim, fontSize: 16),
                ),
              ),
      ),
    );
  }
}

class _ForgeBody extends StatefulWidget {
  const _ForgeBody({required this.session});

  final ForgeSession session;

  @override
  State<_ForgeBody> createState() => _ForgeBodyState();
}

class _ForgeBodyState extends State<_ForgeBody>
    with SingleTickerProviderStateMixin {
  // 망치질 순간의 흔들림과 번쩍임을 0.25초 동안 그리는 타이머.
  // 기획안: 탭부터 결과까지 0.6초 안에 끝낸다.
  late final AnimationController _hit = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 250),
  );

  // 파괴 직후에는 1.2초 동안 버튼을 잠가서, 연타하다가 부서진 걸
  // 못 보고 바로 다음 무기로 넘어가는 일을 막는다(기획안: 파괴는 1.2초 연출).
  bool _locked = false;
  Timer? _unlockTimer;

  ForgeSession get _s => widget.session;

  @override
  void dispose() {
    _hit.dispose();
    _unlockTimer?.cancel();
    super.dispose();
  }

  void _onHammer() {
    final result = _s.hammer();
    if (result == null) return;

    // 결과마다 손에 오는 진동을 다르게 준다.
    switch (result.outcome) {
      case EnhanceOutcome.success:
        HapticFeedback.mediumImpact();
      case EnhanceOutcome.keep:
        HapticFeedback.lightImpact();
      case EnhanceOutcome.down:
        HapticFeedback.lightImpact();
      case EnhanceOutcome.destroy:
        HapticFeedback.heavyImpact();
        _lockFor(const Duration(milliseconds: 1200));
    }

    _hit.forward(from: 0);
    setState(() {});
  }

  void _lockFor(Duration d) {
    _locked = true;
    _unlockTimer?.cancel();
    _unlockTimer = Timer(d, () {
      if (mounted) setState(() => _locked = false);
    });
  }

  void _onNewWeapon() => setState(_s.newWeapon);

  void _onRestart() => setState(_s.restart);

  void _onCharmSlotLongPress() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          backgroundColor: Palette.night,
          content: Text(
            '빈 부적 칸이에요. 부적은 하루 영업이 끝나면 상점에서 살 수 있어요(준비 중).',
            style: TextStyle(fontFamily: 'Galmuri11', color: Palette.text),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Column(
            children: [
              _TopBar(gold: _s.gold),
              const SizedBox(height: 10),
              _PracticeCard(weaponName: _s.weaponName),
              const SizedBox(height: 8),
              // 가운데 영역은 남는 높이를 모두 쓴다. 기기마다 화면 높이가 달라도
              // 모루 그림이 그만큼 커지거나 작아진다.
              Expanded(child: _buildAnvilArea()),
              const SizedBox(height: 8),
              _OddsBar(odds: _s.nextOdds),
              const SizedBox(height: 10),
              _HeatGauge(
                heat: _s.heat,
                max: _s.table.heatFailStreak,
                bonus: _s.table.heatBonus,
              ),
              const SizedBox(height: 14),
              _buildActionButton(constraints.maxWidth),
              const SizedBox(height: 14),
              _CharmSlots(onLongPress: _onCharmSlotLongPress),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAnvilArea() {
    return AnimatedBuilder(
      animation: _hit,
      builder: (context, _) {
        // t: 0 → 1로 흐르는 시간. 흔들림은 처음에 크고 점점 잦아든다.
        final t = _hit.value;
        final active = _hit.isAnimating;
        final shake = active ? sin(t * pi * 6) * 6 * (1 - t) : 0.0;
        final success = _s.lastResult?.outcome == EnhanceOutcome.success;
        final flash = active && success ? (1 - t) * 0.7 : 0.0;

        return Column(
          children: [
            Expanded(
              child: Transform.translate(
                offset: Offset(shake, 0),
                child: CustomPaint(
                  painter: AnvilPainter(
                    level: _s.level,
                    hasWeapon: _s.hasWeapon,
                    flash: flash,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
            const SizedBox(height: 6),
            _LevelLabel(level: _s.level, hasWeapon: _s.hasWeapon),
            const SizedBox(height: 4),
            _ResultLine(session: _s),
          ],
        );
      },
    );
  }

  /// 망치 버튼 자리. 상황에 따라 한 개의 버튼만 보여 준다.
  /// - 두드릴 수 있음: 망치 (시도 비용 표시)
  /// - 무기가 부서졌거나 +10: 새 무기 받기
  /// - 골드가 모자람: 처음부터
  Widget _buildActionButton(double screenWidth) {
    // 기획안: 망치 버튼은 화면 폭의 절반, 엄지가 닿는 아래쪽.
    final width = max(160.0, screenWidth / 2);
    final block = _s.hammerBlock;

    if (block == HammerBlock.noWeapon || block == HammerBlock.maxLevel) {
      return PixelButton(
        label: '새 무기 받기',
        subLabel: block == HammerBlock.maxLevel ? '+10 달성!' : '연습용이라 공짜예요',
        width: width,
        height: 72,
        fontSize: 22,
        enabled: !_locked,
        color: Palette.nightLight,
        pressedColor: Palette.nightMid,
        shadowColor: Palette.night,
        onPressed: _onNewWeapon,
      );
    }

    if (block == HammerBlock.notEnoughGold) {
      return PixelButton(
        label: '처음부터',
        subLabel: '골드가 모자라요 · ${_s.startGold}골드로 다시',
        width: width,
        height: 72,
        fontSize: 22,
        color: Palette.nightLight,
        pressedColor: Palette.nightMid,
        shadowColor: Palette.night,
        onPressed: _onRestart,
      );
    }

    return PixelButton(
      label: '망치',
      subLabel: '${_s.nextCost}골드',
      width: width,
      height: 72,
      fontSize: 26,
      enabled: !_locked,
      onPressed: _onHammer,
    );
  }
}

/// 맨 위 줄: 일차, 골드, 평판 하트.
/// 일차와 평판은 5단계(한 판 흐름)에서 실제로 움직인다. 지금은 첫날, 하트 3개로 고정.
class _TopBar extends StatelessWidget {
  const _TopBar({required this.gold});

  final int gold;

  @override
  Widget build(BuildContext context) {
    const label = TextStyle(fontSize: 16, color: Palette.text);
    return Row(
      children: [
        const Text('1/5일', style: label),
        const Spacer(),
        // 골드: 코드로 그린 네모난 금화 + 숫자
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: Palette.glowGold,
            border: Border.all(color: Palette.emberDark, width: 2),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          '$gold',
          key: const ValueKey('gold'),
          style: label.copyWith(
            fontWeight: FontWeight.w700,
            color: Palette.glowGold,
          ),
        ),
        const Spacer(),
        // 평판 하트 3개 (♥ 글자는 갈무리 폰트에 들어 있는 기호)
        const Text('♥♥♥', style: TextStyle(fontSize: 18, color: Palette.heart)),
      ],
    );
  }
}

/// 손님 카드 자리. 4단계에서 손님 얼굴, 목표 단계, 보수, 위약금, 팁 비율로 바뀐다.
class _PracticeCard extends StatelessWidget {
  const _PracticeCard({required this.weaponName});

  final String weaponName;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Palette.night,
        border: Border.all(color: Palette.stoneLight, width: 2),
      ),
      child: Row(
        children: [
          // 얼굴 자리 (손님 초상화는 4단계)
          Container(
            width: 44,
            height: 44,
            color: Palette.stone,
            alignment: Alignment.center,
            child: const Text(
              '?',
              style: TextStyle(fontSize: 22, color: Palette.textDim),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '연습 영업',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Palette.forgeLight,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '손님은 곧 찾아와요. 지금은 $weaponName으로 손을 풀어요.',
                  style: const TextStyle(fontSize: 12, color: Palette.textDim),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 모루 아래 큰 단계 숫자.
class _LevelLabel extends StatelessWidget {
  const _LevelLabel({required this.level, required this.hasWeapon});

  final int level;
  final bool hasWeapon;

  @override
  Widget build(BuildContext context) {
    final glow = glowColorForLevel(level) ?? Palette.text;
    return Text(
      hasWeapon ? '+$level' : '파괴',
      key: const ValueKey('level'),
      style: TextStyle(
        fontSize: 40,
        fontWeight: FontWeight.w700,
        height: 1,
        color: hasWeapon ? glow : Palette.destroy,
        shadows: const [Shadow(color: Palette.emberDark, offset: Offset(3, 3))],
      ),
    );
  }
}

/// 바로 전 망치질의 결과를 한 줄로 알려 준다.
class _ResultLine extends StatelessWidget {
  const _ResultLine({required this.session});

  final ForgeSession session;

  @override
  Widget build(BuildContext context) {
    final r = session.lastResult;
    String text;
    Color color;

    if (r == null) {
      text = session.hasWeapon ? '망치를 눌러 강화해 보세요' : '';
      color = Palette.textDim;
    } else {
      switch (r.outcome) {
        case EnhanceOutcome.success:
          text = '성공! +${r.fromLevel} → +${r.toLevel}';
          color = Palette.success;
        case EnhanceOutcome.keep:
          text = '유지. +${r.toLevel} 그대로';
          color = Palette.keep;
        case EnhanceOutcome.down:
          text = '하락! +${r.fromLevel} → +${r.toLevel}';
          color = Palette.down;
        case EnhanceOutcome.destroy:
          text = '파괴! +${r.fromLevel} 무기가 부서졌어요';
          color = Palette.destroy;
      }
      // 열기 게이지 보너스가 이번 시도에 들어갔으면 알려 준다.
      if (r.heatBonusUsed) {
        text += ' (열기 +${session.table.heatBonus}%p)';
      }
    }

    return SizedBox(
      height: 20,
      child: Text(
        text,
        key: const ValueKey('result'),
        style: TextStyle(fontSize: 15, color: color),
      ),
    );
  }
}

/// 성공·유지·하락·파괴 확률 막대. 기획안: 숨기지 않고 항상 보여 준다.
class _OddsBar extends StatelessWidget {
  const _OddsBar({required this.odds});

  /// null이면(무기가 없거나 +10) 회색 빈 막대.
  final EnhanceOdds? odds;

  @override
  Widget build(BuildContext context) {
    final o = odds;
    // (이름, 확률%, 색). 확률표가 없으면(무기 없음, +10) 모두 0으로 두고 '-'로 보여 준다.
    final parts = [
      ('성공', o?.success ?? 0, Palette.success),
      ('유지', o?.keep ?? 0, Palette.keep),
      ('하락', o?.down ?? 0, Palette.down),
      ('파괴', o?.destroy ?? 0, Palette.destroy),
    ];

    return Column(
      children: [
        Container(
          height: 18,
          decoration: BoxDecoration(
            color: Palette.stoneDark,
            border: Border.all(color: Palette.nightDeep, width: 2),
          ),
          child: Row(
            children: [
              // 확률(%)만큼의 비율로 칸을 나눈다. 0%인 칸은 그리지 않는다.
              for (final (_, percent, color) in parts)
                if (percent > 0)
                  Expanded(
                    flex: percent,
                    child: Container(color: color),
                  ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final (name, percent, color) in parts)
              Text(
                o == null ? '$name -' : '$name $percent%',
                style: TextStyle(fontSize: 12, color: color),
              ),
          ],
        ),
      ],
    );
  }
}

/// 열기 게이지: 성공 못 한 시도가 이어질 때마다 한 칸씩 찬다.
class _HeatGauge extends StatelessWidget {
  const _HeatGauge({
    required this.heat,
    required this.max,
    required this.bonus,
  });

  final int heat;
  final int max;
  final int bonus;

  @override
  Widget build(BuildContext context) {
    final full = heat >= max;
    return Row(
      children: [
        const Text('열기', style: TextStyle(fontSize: 13, color: Palette.text)),
        const SizedBox(width: 8),
        for (var i = 0; i < max; i++) ...[
          Container(
            width: 22,
            height: 12,
            decoration: BoxDecoration(
              color: i < heat ? Palette.forge : Palette.stoneDark,
              border: Border.all(color: Palette.nightDeep, width: 2),
            ),
          ),
          const SizedBox(width: 4),
        ],
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            full ? '가득! 다음 성공 +$bonus%p' : '실패가 쌓이면 다음 성공 +$bonus%p',
            key: const ValueKey('heat'),
            style: TextStyle(
              fontSize: 12,
              color: full ? Palette.forgeLight : Palette.textDim,
            ),
          ),
        ),
      ],
    );
  }
}

/// 맨 아래 부적 슬롯 5칸. 지금은 모두 비어 있다. 길게 누르면 설명.
class _CharmSlots extends StatelessWidget {
  const _CharmSlots({required this.onLongPress});

  final VoidCallback onLongPress;

  static const int slotCount = 5; // 기획안: 부적 슬롯 5칸으로 시작

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var i = 0; i < slotCount; i++)
          GestureDetector(
            onLongPress: onLongPress,
            child: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: Palette.night,
                border: Border.all(color: Palette.stone, width: 2),
              ),
              alignment: Alignment.center,
              child: const Text(
                '+',
                style: TextStyle(fontSize: 18, color: Palette.stoneLight),
              ),
            ),
          ),
      ],
    );
  }
}
