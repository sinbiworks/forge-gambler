import 'package:material_ui/material_ui.dart';

import '../../ads/ad_service.dart';
import '../../audio/sound_board.dart';
import '../../logic/run_state.dart';
import '../../meta/profile.dart';
import '../../nav/routes.dart';
import '../../save/auto_save.dart';
import '../palette.dart';
import 'game_page.dart';

/// 결과 화면에 넘겨줄 값: 성공했는지, 끝난 판, 왜 끝났는지.
class ResultArgs {
  const ResultArgs({required this.success, this.run, this.reason});

  /// 판 정보 없이 결과 화면이 열렸을 때 쓰는 빈 값.
  const ResultArgs.empty() : success = true, run = null, reason = null;

  final bool success;
  final RunState? run;

  /// 판이 끝난 까닭 한 줄. 예) "5일 영업을 모두 마쳤어요", "골드가 바닥나…".
  final String? reason;
}

/// 11. 결과 화면. 한 판이 끝나면 성공·실패를 보여 주고, '홈으로'를 누르면 홈으로 간다.
///
/// 5일째 왕실 주문을 납품하면 성공, 왕실 주문에 실패하거나 골드가 바닥나면 실패다.
/// 평판 하트를 모두 잃어 폐업해도 실패다.
///
/// 판이 끝났으니 화면이 열릴 때 자동 저장한 판을 지운다(홈의 [이어하기]가 사라진다).
class ResultScreen extends StatefulWidget {
  const ResultScreen({super.key, required this.args});

  final ResultArgs args;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  ResultArgs get args => widget.args;

  /// 이 판에서 얻은 명성(16단계). 판 정보 없이 열린 결과 화면이면 null.
  FameAward? _award;

  /// 명성 2배 광고를 이미 봤는지(결과 화면에서 1번).
  bool _doubled = false;
  bool _adBusy = false;

  @override
  void initState() {
    super.initState();
    // 판 정보 없이 열린 결과 화면(테스트 등)은 진행 중인 판과 상관이 없다.
    final run = args.run;
    if (run != null) {
      // 소리(22단계): 음악을 멈추고 깼으면 나팔, 실패면 내려가는 세 음.
      SoundBoard.instance.music(null);
      SoundBoard.instance.play(args.success ? Sfx.fanfare : Sfx.fail);
      AutoSave.instance.clear();
      // 명성(16단계): 판이 끝나면 점수와 번 골드의 10%가 명성으로 바뀐다.
      // 결과 화면이 열릴 때 한 번만 센다(판 저장을 지웠으니 다시 열 수 없다).
      _award = AutoSave.instance.profile.finishRun(run, success: args.success);
      // 전면 광고(15단계): 판 결과 화면에서 3판마다 1번, 설치 후 24시간은 띄우지 않는다.
      // 결과 화면이 먼저 그려진 뒤에 띄운다(판 중간에는 절대 띄우지 않는다).
      if (AutoSave.instance.countFinishedRun()) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => AdService.instance.showInterstitial(),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final run = args.run;
    final success = args.success;
    return GamePage(
      title: '결과',
      showHome: false, // 아래 큰 '홈으로' 버튼 하나로 충분하다.
      children: [
        const SizedBox(height: 24),
        Text(
          success ? '성공!' : '실패…',
          key: const ValueKey('result-title'),
          style: TextStyle(
            fontSize: 48,
            fontWeight: FontWeight.w700,
            color: success ? Palette.success : Palette.destroy,
          ),
        ),
        const SizedBox(height: 16),
        if (args.reason != null)
          Text(
            args.reason!,
            key: const ValueKey('result-reason'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, color: Palette.textDim),
          ),
        const SizedBox(height: 12),
        if (run != null)
          Text(
            _stats(run),
            key: const ValueKey('result-stats'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 18,
              height: 1.6,
              color: Palette.text,
            ),
          ),
        if (_award case final award?) ...[
          const SizedBox(height: 16),
          _fameBox(award),
        ],
        const SizedBox(height: 32),
        MenuButton(
          label: '홈으로',
          primary: true,
          onPressed: () => goHome(context),
        ),
      ],
    );
  }

  /// 얻은 명성과 내역, 명성 2배 광고 버튼.
  Widget _fameBox(FameAward award) {
    final codex = award.codex;
    final total = award.total * (_doubled ? 2 : 1) + codex.fameBonus;
    final parts = [
      '번 골드 10% +${award.fromGold}',
      if (award.fromLevel > 0) '최고 납품 +${award.fromLevel}',
      if (award.fromHearts > 0) '남은 하트 +${award.fromHearts}',
      if (award.clearBonus > 0) '클리어 +${award.clearBonus}',
      if (codex.fameBonus > 0) '도감 +${codex.fameBonus}',
      if (_doubled) '광고 2배 +${award.total}',
    ];
    return Column(
      children: [
        Text(
          '명성 +$total',
          key: const ValueKey('result-fame'),
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: Palette.glowGold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          parts.join(' · '),
          key: const ValueKey('result-fame-parts'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, color: Palette.textDim),
        ),
        // 도감(21단계): 이 판으로 새로 채운 칸.
        if (!codex.isEmpty) ...[
          const SizedBox(height: 6),
          Text(
            codex.summary(),
            key: const ValueKey('result-codex'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: Palette.forgeLight),
          ),
        ],
        Text(
          '가진 명성 ${AutoSave.instance.profile.fame}',
          key: const ValueKey('result-fame-total'),
          style: const TextStyle(fontSize: 13, color: Palette.textDim),
        ),
        if (!_doubled && award.total > 0) ...[
          const SizedBox(height: 12),
          MenuButton(
            key: const ValueKey('double-fame'),
            label: '명성 2배',
            subLabel: AdService.instance.showsRealAds ? '광고 보기 · 1번' : '1번',
            enabled: !_adBusy,
            onPressed: () => _onDoubleFame(award),
          ),
        ],
      ],
    );
  }

  /// 보상형 · 명성 2배(기획안: 판 결과 화면에서 1번).
  Future<void> _onDoubleFame(FameAward award) async {
    setState(() => _adBusy = true);
    final earned = await AdService.instance.showRewarded(
      AdPlacement.doubleFame,
    );
    if (!mounted) return;
    setState(() {
      _adBusy = false;
      if (earned && !_doubled) {
        _doubled = true;
        AutoSave.instance.profile.addFame(award.total);
      }
    });
    if (!earned) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          content: Text('광고를 끝까지 보지 않았거나 불러오지 못했어요'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  /// 판 기록 몇 줄: 모드와 일수, 납품 수, 가장 높게 납품한 단계, 남은 골드.
  static String _stats(RunState run) {
    final session = run.session;
    final lines = ['${run.mode.label} · ${run.day}일 영업'];
    if (session != null) {
      lines.add('납품 ${session.deliveredCount}건');
      final best = session.bestDeliveredLevel;
      if (best != null) lines.add('최고 납품 +$best');
    }
    lines.add('남은 골드 ${run.gold}');
    lines.add(
      '남은 평판 ${'♥' * run.reputation.clamp(0, run.maxReputation)}'
      '${'♡' * (run.maxReputation - run.reputation).clamp(0, run.maxReputation)}',
    );
    return lines.join('\n');
  }
}
