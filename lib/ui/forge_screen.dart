import 'dart:async';
import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../ads/ad_service.dart';
import '../audio/sound_board.dart';
import '../data/table_loader.dart';
import '../logic/charm.dart';
import '../logic/day_event.dart';
import '../logic/enhance_engine.dart';
import '../logic/enhance_table.dart';
import '../logic/forge_session.dart';
import '../logic/hammer_timing.dart';
import '../logic/run_state.dart';
import '../logic/weapon.dart';
import '../nav/routes.dart';
import '../save/auto_save.dart';
import '../settings/app_settings.dart';
import 'anvil_painter.dart';
import 'charm_badge.dart';
import 'curse_badge.dart';
import 'customer_portrait.dart';
import 'event_card.dart';
import 'forge_fx.dart';
import 'forge_look.dart';
import 'palette.dart';
import 'pixel_button.dart';
import 'screens/game_page.dart';
import 'screens/result_screen.dart';
import 'timing_gauge.dart';

/// 지금 시각을 돌려주는 함수. 타이밍 판정에 쓴다.
/// 앱에서는 스톱워치를 쓰고, 테스트에서는 원하는 시각을 직접 넣는다.
typedef GaugeClock = Duration Function();

/// 앱이 쓰는 기본 시계: 화면이 처음 열린 뒤 흐른 실제 시간.
GaugeClock _stopwatchClock() {
  final watch = Stopwatch()..start();
  return () => watch.elapsed;
}

/// 영업 화면(핵심 화면). 기획안 '화면 구성' 배치를 위에서 아래로 따른다.
///
/// 0. 이동 줄: [홈] 버튼, [마감] 버튼(오늘 영업을 끝내고 하루 정산으로)
/// 1. 맨 위 줄: 일차, 골드, 평판 하트
/// 2. 손님 카드: 얼굴, 이름, 무기와 목표 단계, 보수·위약금·팁
/// 3. 가운데: 모루 위 무기, 큰 단계 숫자, 결과 문구, 확률 막대, 열기 게이지
/// 4. 아래쪽: 타이밍 게이지와 화면 폭 절반 크기의 망치 버튼
/// 5. 맨 아래 줄: 부적 슬롯 5칸(끼운 부적, 길게 누르면 설명)과 그 위 부적 보정 한 줄
///
/// 화면은 그리기만 하고, 규칙은 모두 [ForgeSession]이 처리한다.
class ForgeScreen extends StatefulWidget {
  /// [session]을 넣으면 그걸 쓴다(테스트에서 시드를 고정할 때).
  /// 없으면 앱에 들어 있는 확률표를 읽어 새 영업을 시작한다.
  /// [clock]을 넣으면 타이밍 판정에 그 시계를 쓴다(테스트용).
  /// [run]은 진행 중인 한 판(모드, 며칠째, 골드가 든 영업 상태). 다음 날 영업으로
  /// 다시 들어올 때 같은 [run]을 넘겨서 골드와 무기가 이어지게 한다.
  /// 없으면 일반 모드 1일째로 새 판을 연다.
  const ForgeScreen({super.key, this.session, this.clock, this.run});

  final ForgeSession? session;
  final GaugeClock? clock;
  final RunState? run;

  @override
  State<ForgeScreen> createState() => _ForgeScreenState();
}

class _ForgeScreenState extends State<ForgeScreen> {
  late final RunState _run = widget.run ?? RunState();
  ForgeSession? _session;
  Object? _loadError;

  @override
  void initState() {
    super.initState();
    // 이미 이 판에서 영업한 적이 있으면(다음 날) 그 영업 상태를 이어서 쓴다.
    final existing = widget.session ?? _run.session;
    if (existing != null) {
      // 오늘 영업을 연다(같은 날이면 아무것도 바뀌지 않는다). 첫 손님이 들어온다.
      _run.session = existing;
      // 아침 사건 카드(20단계)를 손님보다 먼저 뽑는다(장터 날의 손님 +1 때문에).
      _run.prepareDay();
      existing.startDay(_run.day);
      _session = existing;
      AutoSave.instance.save(_run); // 새 날의 첫 손님이 온 자리부터 저장한다.
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    try {
      final table = await loadEnhanceTable();
      final catalog = await loadCharmCatalog();
      if (!mounted) return;
      _run.charmCatalog = catalog;
      // 명성 상점 영구 강화(16단계): 시작 골드, 부적 칸, 하트, 성공 보정, 해금한 부적.
      final profile = AutoSave.instance.profile;
      _run.applyPerks(profile.perksFor(catalog));
      // 튜토리얼(23단계): 아직 안 본 사람의 새 판이면 첫날 손님 셋이 가르친다.
      _run.tutorial = profile.wantsTutorial;
      final perks = _run.perks;
      final session = ForgeSession(
        EnhanceEngine(table),
        startGold: ForgeSession.defaultStartGold + perks.startGoldBonus,
        charms: CharmLoadout(slots: catalog.slots + perks.extraSlots),
        plan: _run.plan,
      );
      _run.session = session;
      // 아침 사건 카드(20단계)를 손님보다 먼저 뽑는다.
      _run.prepareDay();
      session.startDay(_run.day);
      setState(() => _session = session);
      AutoSave.instance.save(_run); // 새 판: 첫 손님이 온 자리부터 저장한다.
      // 시작 부적 고르기(명성 상점 영구 강화): 일반 부적 3장 중 1장을 끼우고 시작한다.
      if (profile.canPickStarter) {
        await _pickStarter(profile.starterChoices(catalog, Random()));
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadError = e);
    }
  }

  /// 시작 부적 3장 중 1장을 고르는 창. 고르지 않고 닫아도 된다.
  Future<void> _pickStarter(List<Charm> choices) async {
    if (choices.isEmpty || !mounted) return;
    final picked = await showDialog<Charm>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const ValueKey('starter-pick'),
        backgroundColor: Palette.night,
        shape: const RoundedRectangleBorder(),
        title: const Text(
          '시작 부적을 하나 골라요',
          style: TextStyle(color: Palette.text, fontSize: 18),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final c in choices)
              ListTile(
                key: ValueKey('starter-${c.id}'),
                leading: CharmBadge(charm: c, size: 40),
                title: Text(
                  c.name,
                  style: const TextStyle(color: Palette.text),
                ),
                subtitle: Text(
                  c.text,
                  style: const TextStyle(color: Palette.textDim, fontSize: 12),
                ),
                onTap: () => Navigator.of(dialogContext).pop(c),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text(
              '고르지 않기',
              style: TextStyle(color: Palette.textDim),
            ),
          ),
        ],
      ),
    );
    final session = _session;
    if (picked == null || session == null || !mounted) return;
    setState(() => session.addCharm(picked));
    AutoSave.instance.save(_run);
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    // 영업 중에 안드로이드 '뒤로'를 누르면 바로 나가지 않고 한 번 묻는다.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) confirmLeaveRun(context);
      },
      child: Scaffold(
        backgroundColor: Palette.nightDeep,
        body: SafeArea(
          child: session != null
              ? _ForgeBody(
                  session: session,
                  run: _run,
                  clock: widget.clock,
                  onHome: () => confirmLeaveRun(context),
                  onCloseDay: _closeDay,
                  onBroke: _endBroke,
                  onClosed: _endClosed,
                )
              : Center(
                  child: Text(
                    _loadError == null ? '대장간 불을 지피는 중…' : '확률표를 읽지 못했어요',
                    style: const TextStyle(
                      color: Palette.textDim,
                      fontSize: 16,
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  /// '마감': 오늘 영업을 끝내고 하루 정산 화면으로 바꿔 끼운다.
  void _closeDay() {
    // 비밀 금고 이자 같은 하루 정산을 한 번 한다(같은 날 두 번 불러도 한 번만).
    // 임대료(19단계)도 여기서 낸다.
    _run.closeDay();
    _finishTutorial();
    AutoSave.instance.save(_run); // 다시 켜면 하루 정산 화면으로 온다.
    Navigator.pushReplacementNamed(context, Routes.daySummary, arguments: _run);
  }

  /// 튜토리얼 판의 첫날이 끝나면(마감이든 판이 끝나든) 봤다고 적는다.
  /// 다음 판부터는 손님이 가르치지 않는다.
  void _finishTutorial() {
    if (_run.tutorial) AutoSave.instance.profile.markTutorialDone();
  }

  /// 평판 하트를 다 잃어 폐업했을 때: 판을 실패로 끝내고 결과 화면으로.
  void _endClosed() {
    _finishTutorial();
    final outcome = _run.finishRun();
    Navigator.pushReplacementNamed(
      context,
      Routes.result,
      arguments: ResultArgs(
        success: outcome.success,
        run: _run,
        reason: outcome.reason,
      ),
    );
  }

  /// 골드가 바닥나 더 영업할 수 없을 때: 판을 실패로 끝내고 결과 화면으로.
  void _endBroke() {
    _finishTutorial();
    Navigator.pushReplacementNamed(
      context,
      Routes.result,
      arguments: ResultArgs(
        success: false,
        run: _run,
        reason: '골드가 바닥나 대장간 문을 닫았어요',
      ),
    );
  }
}

class _ForgeBody extends StatefulWidget {
  const _ForgeBody({
    required this.session,
    required this.run,
    required this.onHome,
    required this.onCloseDay,
    required this.onBroke,
    required this.onClosed,
    this.clock,
  });

  final ForgeSession session;
  final RunState run;
  final VoidCallback onHome;
  final VoidCallback onCloseDay;
  final VoidCallback onBroke;

  /// 평판 0으로 폐업했을 때 [결과 보기].
  final VoidCallback onClosed;
  final GaugeClock? clock;

  @override
  State<_ForgeBody> createState() => _ForgeBodyState();
}

class _ForgeBodyState extends State<_ForgeBody> with TickerProviderStateMixin {
  /// 화면이 바뀔 때마다(망치질 결과, 주문 받기·거절·납품·포기, 다음 손님…) 판을 저장한다.
  /// 망치질은 결과가 정해진 뒤에 다시 그리므로, 저장에는 늘 결과가 들어 있다.
  /// (같은 프레임에 여러 번 불러도 파일 쓰기는 마지막 하나로 모인다.)
  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    AutoSave.instance.save(widget.run);
  }

  // 망치질 순간의 흔들림과 번쩍임을 0.25초 동안 그리는 타이머.
  // 기획안: 탭부터 결과까지 0.6초 안에 끝낸다.
  late final AnimationController _hit = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 250),
  );

  // 파괴 직후에는 1.2초 동안 버튼을 잠가서, 연타하다가 부서진 걸
  // 못 보고 바로 다음 무기로 넘어가는 일을 막는다(기획안: 파괴는 1.2초 연출).
  bool _locked = false;

  /// 입힌 치장(16단계). 영업 중에는 명성 상점에 갈 수 없어 화면이 열릴 때 한 번 읽는다.
  final ForgeLook _look = ForgeLook.of(AutoSave.instance.profile);

  /// 광고를 보여 주는 중(버튼을 두 번 누르지 못하게).
  bool _adBusy = false;
  String? _adMessage;
  Timer? _unlockTimer;

  // 망치를 누른 순간의 화면 흔들림(위아래). 판정이 좋을수록 세게 흔든다.
  late final AnimationController _tap = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 160),
  );

  // ── 타이밍 게이지 ──
  // 게이지 표시는 매 프레임 움직여야 해서, 화면 전체가 아니라 이 값만 바꾼다.
  final ValueNotifier<double> _marker = ValueNotifier(0);
  late final Ticker _gaugeTicker = createTicker((_) => _updateMarker());
  late final GaugeClock _clock = widget.clock ?? _stopwatchClock();

  /// 게이지 표시가 왼쪽 끝에서 출발한 시각.
  Duration _gaugeStart = Duration.zero;

  /// 망치를 눌러 판정은 났지만 아직 결과를 공개하지 않은 0.3초 동안의 판정.
  TimingResult? _pending;
  Timer? _revealTimer;

  /// 퍼펙트 '히트스톱'(0.06초 멈춤) 중인지. 멈춘 동안 모루가 번쩍인다.
  bool _hitStop = false;
  Timer? _hitStopTimer;

  // ── 22단계 연출: 파티클, +7 이상 긴장(붉은 가장자리·심장 박동), 배경음악 ──

  /// 떠 있는 불꽃·빛가루·조각·금화.
  final ForgeFx _fx = ForgeFx();

  /// 연출 시계(초). 바뀔 때마다 파티클만 다시 그린다(화면 전체를 다시 그리지 않는다).
  final ValueNotifier<double> _fxTime = ValueNotifier(0);
  final Stopwatch _fxWatch = Stopwatch()..start();
  late final Ticker _fxTicker = createTicker((_) => _onFxTick());

  /// 심장 박동 한 번마다 가장자리가 잠깐 진해지는 움직임(0.5초).
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
  );
  Timer? _heartTimer;

  /// 왕실 주문 손님이 지금 와 있는지(나팔을 한 번만 불게).
  bool _royalHere = false;

  /// 사건 카드 소리를 낸 날.
  int? _cardSoundDay;

  /// 긴장 연출이 시작되는 다음 시도 단계. 기획안: +7 이상 긴장 연출.
  static const int tensionFrom = 7;

  /// 심장 박동 간격.
  static const Duration heartbeatEvery = Duration(milliseconds: 1100);

  /// 기획안: 누른 뒤 보정이 반영된 확률 막대를 0.3초 보여 주고 결과를 공개한다.
  static const Duration revealDelay = Duration(milliseconds: 300);

  /// 기획안: 퍼펙트는 히트스톱 0.06초.
  static const Duration hitStopTime = Duration(milliseconds: 60);

  ForgeSession get _s => widget.session;

  @override
  void initState() {
    super.initState();
    _syncGauge();
  }

  @override
  void dispose() {
    _hit.dispose();
    _tap.dispose();
    _gaugeTicker.dispose();
    _marker.dispose();
    _unlockTimer?.cancel();
    _revealTimer?.cancel();
    _hitStopTimer?.cancel();
    _heartTimer?.cancel();
    _fxTicker.dispose();
    _fxTime.dispose();
    _pulse.dispose();
    super.dispose();
  }

  // ───────────────────── 22단계 연출 ─────────────────────

  /// 기기 설정의 '애니메이션 줄이기'가 켜져 있으면 파티클과 깜빡임을 쓰지 않는다
  /// (저사양 기기와 멀미가 있는 사람을 위해).
  bool get _reduceMotion =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// 연출 하나를 터뜨리고, 파티클 시계를 돌린다.
  void _spawnFx(
    FxKind kind, {
    Offset origin = ForgeFx.anvilTop,
    int? count,
    List<Color>? colors,
  }) {
    if (_reduceMotion) return;
    _fx.spawn(kind, now: _fxNow, origin: origin, count: count, colors: colors);
    if (!_fx.isEmpty && !_fxTicker.isActive) _fxTicker.start();
  }

  double get _fxNow => _fxWatch.elapsedMicroseconds / 1e6;

  void _onFxTick() {
    final now = _fxNow;
    _fx.prune(now);
    _fxTime.value = now;
    if (_fx.isEmpty) _fxTicker.stop(); // 다 사라지면 멈춘다(배터리 아끼기)
  }

  /// 다음 시도가 +7 이상인 주문을 두드리는 중인지.
  bool get _tense =>
      _s.order != null && _s.hasWeapon && _s.level + 1 >= tensionFrom;

  /// 긴장 연출(심장 박동)과 배경음악을 지금 상태에 맞춘다.
  void _syncMood() {
    // 왕실 주문 손님이 오면 나팔을 한 번 불고 긴장감 있는 곡, 그 밖에는 잔잔한 대장간 곡.
    final royal = _s.currentOrder?.isRoyal == true;
    if (royal && !_royalHere) SoundBoard.instance.play(Sfx.fanfare);
    _royalHere = royal;
    SoundBoard.instance.music(royal ? Bgm.royal : Bgm.forge);
    // 아침 사건 카드가 펼쳐질 때 '샥' 한 번(그날 한 번).
    if (widget.run.eventCardPending && _cardSoundDay != widget.run.day) {
      _cardSoundDay = widget.run.day;
      SoundBoard.instance.play(Sfx.card);
    }
    if (_tense) {
      _heartTimer ??= Timer.periodic(heartbeatEvery, (_) => _beat());
    } else {
      _heartTimer?.cancel();
      _heartTimer = null;
    }
  }

  /// 심장 박동 한 번: 낮은 쿵-쿵과 가장자리가 잠깐 진해진다.
  void _beat() {
    if (!mounted || !_tense) return;
    SoundBoard.instance.play(Sfx.heartbeat);
    if (!_reduceMotion) _pulse.forward(from: 0);
  }

  /// 두드릴 수 있을 때만 게이지를 움직이고, 아니면 멈춘다(배터리 아끼기).
  void _syncGauge() {
    _syncMood();
    final shouldRun = _s.canHammer && !_locked;
    if (shouldRun && !_gaugeTicker.isActive) {
      _restartGauge();
      _gaugeTicker.start();
    } else if (!shouldRun && _gaugeTicker.isActive) {
      _gaugeTicker.stop();
      _marker.value = 0;
    }
  }

  /// 표시를 왼쪽 끝으로 돌려 새로 출발시킨다. 매 망치질 뒤 같은 리듬으로 시작하게 한다.
  void _restartGauge() {
    _gaugeStart = _clock();
    _marker.value = 0;
  }

  void _updateMarker() {
    // 판정이 난 0.3초 동안은 표시가 맞은 자리에 멈춰 있다.
    if (_pending != null) return;
    // 모래시계 부적이 있으면 퍼펙트 구간에서 느려진다(판정도 같은 자리를 쓴다).
    _marker.value = _s.markerAt(_clock() - _gaugeStart);
  }

  /// 망치 버튼에 손가락이 닿은 순간. 타이밍을 판정하고 0.3초 뒤 결과를 공개한다.
  void _onHammer() {
    if (_pending != null || _locked) return;
    final timing = _s.judgeTiming(_clock() - _gaugeStart);
    if (timing == null) return;

    _pending = timing;
    _marker.value = timing.position;

    // 판정마다 손맛을 다르게: 퍼펙트는 강한 진동과 히트스톱, 좋음은 약한 진동.
    // 소리도 판정마다 다르다: 퍼펙트는 맑은 쨍 + 반짝, 빗나감은 둔탁한 퍽.
    SoundBoard.instance.play(switch (timing.grade) {
      TimingGrade.perfect => Sfx.hammerPerfect,
      TimingGrade.miss => Sfx.hammerMiss,
      _ => Sfx.hammer,
    });
    // 불꽃(22단계): 판정이 좋을수록 많이 튄다. 빗나감은 불꽃이 없다.
    _spawnFx(FxKind.sparks, count: ForgeFx.sparkCount(timing.grade));
    switch (timing.grade) {
      case TimingGrade.perfect:
        Buzz.heavy.play();
        _hitStop = true;
        _hitStopTimer?.cancel();
        _hitStopTimer = Timer(hitStopTime, () {
          if (!mounted) return;
          setState(() => _hitStop = false);
          _tap.forward(from: 0);
        });
      case TimingGrade.good:
        Buzz.light.play();
        _tap.forward(from: 0);
      case TimingGrade.normal:
      case TimingGrade.miss:
        _tap.forward(from: 0);
    }

    _revealTimer?.cancel();
    _revealTimer = Timer(revealDelay, _reveal);
    setState(() {});
  }

  /// 0.3초가 지나면 타이밍 보정을 넣어 실제로 강화한다.
  void _reveal() {
    final timing = _pending;
    if (!mounted || timing == null) return;
    _pending = null;

    final result = _s.strike(timing);
    if (result == null) {
      setState(() {});
      _syncGauge();
      return;
    }

    // 결과마다 손에 오는 진동과 소리를 다르게 준다(유지는 망치 소리만).
    switch (result.outcome) {
      case EnhanceOutcome.success:
        Buzz.medium.play();
        // 기획안: 단계가 오를수록 성공음이 한 칸씩 높아진다.
        SoundBoard.instance.play(Sfx.successFor(_s.level));
        _spawnFx(
          FxKind.success,
          origin: ForgeFx.weaponCenter,
          count: 10 + _s.level.clamp(0, 10) * 2,
          colors: [glowColorForLevel(_s.level) ?? Palette.spark, Palette.spark],
        );
      case EnhanceOutcome.keep:
        Buzz.light.play();
      case EnhanceOutcome.down:
        Buzz.light.play();
        SoundBoard.instance.play(Sfx.down);
      case EnhanceOutcome.destroy:
        Buzz.heavy.play();
        SoundBoard.instance.play(Sfx.destroy);
        // 무기가 조각나 흩어진다(무기 등급 색 조각).
        _spawnFx(
          FxKind.destroy,
          origin: ForgeFx.weaponCenter,
          colors: [
            glowColorForLevel(result.fromLevel) ?? Palette.ironLight,
            Palette.ironLight,
            Palette.keep,
          ],
        );
        _lockFor(const Duration(milliseconds: 1200));
    }

    _hit.forward(from: 0);
    _restartGauge();
    setState(() {});
    _syncGauge();
  }

  void _lockFor(Duration d) {
    _locked = true;
    _unlockTimer?.cancel();
    _unlockTimer = Timer(d, () {
      if (!mounted) return;
      setState(() => _locked = false);
      _syncGauge();
    });
  }

  /// 손님 주문 받기: 이제 망치를 두드릴 수 있다.
  void _onAccept() {
    setState(_s.acceptOffer);
    _syncGauge();
  }

  /// 손님 돌려보내기: 바로 다음 손님이 들어온다.
  void _onReject() {
    setState(_s.rejectOffer);
    _syncGauge();
  }

  /// 주문이 끝난 뒤(납품 또는 파괴) 다음 손님을 부른다.
  void _onNextCustomer() {
    setState(_s.callNextCustomer);
    _syncGauge();
  }

  /// 목표에 닿은 무기를 손님에게 건넨다(보수 + 팁).
  void _onDeliver() {
    if (_pending != null || _locked) return;
    Buzz.medium.play();
    SoundBoard.instance.play(Sfx.coin);
    _spawnFx(FxKind.coins, origin: ForgeFx.weaponCenter);
    setState(_s.deliver);
    _syncGauge();
  }

  /// 강화 도중 무기를 돌려준다. 실수로 누르는 일을 막으려고 한 번 묻는다.
  Future<void> _onGiveUp() async {
    if (_pending != null || _locked) return;
    final penalty = _s.giveUpPenalty;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Palette.night,
        title: const Text('포기할까요?', style: TextStyle(color: Palette.text)),
        content: Text(
          // 왕실 주문 포기는 판 끝에서 평판 -1을 한 번만 반영한다(같은 문장으로 알린다).
          '무기를 손님에게 돌려주고 위약금 $penalty골드를 내요.\n평판 하트도 1개 잃어요.',
          style: const TextStyle(color: Palette.textDim),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('계속 두드리기'),
          ),
          TextButton(
            key: const ValueKey('give-up-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('포기', style: TextStyle(color: Palette.destroy)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(_s.giveUp);
    _syncGauge();
  }

  /// 부적 칸을 길게 누르면 설명을 띄운다(기획안: 길게 누르면 설명).
  void _onCharmSlotLongPress(Charm? charm) {
    final text = charm == null
        ? '빈 부적 칸이에요. 하루 영업이 끝나면 부적 상점에서 부적을 받을 수 있어요.'
        : '${charm.name} (${charm.rarity.label}): ${charm.text}';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: Palette.night,
          content: Text(text, style: const TextStyle(color: Palette.text)),
        ),
      );
  }

  /// 이미 닫은 오늘 사건 카드를 [오늘의 사건] 줄로 다시 펼쳤는지.
  bool _eventReopened = false;

  /// 아침 사건 카드(20단계)를 띄워야 하는지.
  bool get _showEvent =>
      widget.run.eventToday != null &&
      (widget.run.eventCardPending || _eventReopened);

  /// 아침 사건 카드를 영업 화면 위에 띄운다. 카드 밖은 어둡게 덮어 누를 수 없게 한다.
  Widget _buildEventOverlay() {
    final run = widget.run;
    return Positioned.fill(
      child: ColoredBox(
        color: Palette.nightDeep.withValues(alpha: 0.85),
        child: Center(
          child: SingleChildScrollView(
            child: EventCard(
              event: run.eventToday!,
              dayLabel: run.dayLabel,
              chosen: run.eventChoiceToday,
              optionBlock: run.eventOptionBlock,
              onChoose: (i) {
                if (!run.chooseEvent(i)) return;
                AutoSave.instance.save(run); // 다시 켜도 고른 것이 남는다.
                setState(() {});
              },
              onClose: () {
                run.dismissEventCard();
                AutoSave.instance.save(run);
                setState(() => _eventReopened = false);
              },
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        _buildForge(context),
        // +7 이상 긴장 연출(22단계): 화면 가장자리가 붉게, 심장 박동마다 잠깐 진하게.
        if (_tense)
          Positioned.fill(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _pulse,
                builder: (context, _) => TensionVignette(
                  pulse: _pulse.isAnimating ? 1 - _pulse.value : 0,
                ),
              ),
            ),
          ),
        if (_showEvent) _buildEventOverlay(),
      ],
    );
  }

  /// 화면 높이가 이보다 낮으면(논리 픽셀) 촘촘한 배치를 쓴다(25단계 저사양 점검).
  /// 360×640 같은 작은 폰에서 모루 그림 자리가 0이 되어 아래가 넘치던 문제를 막는다.
  static const double compactHeight = 760;

  /// 모루 그림 자리에 꼭 남겨 둘 최소 높이. 이보다 좁아지면 화면 전체를 스크롤로 바꾼다.
  static const double minAnvilHeight = 120;

  Widget _buildForge(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // 글자를 크게 키운 기기(접근성 설정)는 같은 높이라도 글줄이 더 높다.
        final textScale = MediaQuery.textScalerOf(context).scale(10) / 10;
        // 화면 높이를 글자 배율로 나눈 "실제로 쓸 수 있는 높이"로 배치를 고른다.
        final usable = constraints.maxHeight / max(1.0, textScale);
        final compact = usable < compactHeight;
        // 아주 작은 화면(320×568 등)이나 글자를 크게 키운 작은 화면은 모두 담을 수 없어,
        // 모루 자리를 고정 높이로 두고 화면 전체를 위아래로 밀 수 있게 한다.
        final tiny = usable < 600;
        return AnimatedBuilder(
          animation: _tap,
          builder: (context, child) {
            // 망치가 닿는 순간 화면 전체가 아래로 툭 내려앉았다가 돌아온다.
            final t = _tap.value;
            final strength = _tapStrength();
            final dy = _tap.isAnimating ? sin(t * pi) * strength : 0.0;
            return Transform.translate(offset: Offset(0, dy), child: child);
          },
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 16,
              vertical: compact ? 4 : 8,
            ),
            child: tiny
                ? SingleChildScrollView(
                    key: const ValueKey('forge-scroll'),
                    child: _forgeColumn(constraints.maxWidth, compact, tiny),
                  )
                : _forgeColumn(constraints.maxWidth, compact, tiny),
          ),
        );
      },
    );
  }

  /// 영업 화면의 세로 줄. [compact]면 사이 간격을 줄이고, 간판과 그날 소개를 빼고,
  /// 튜토리얼 말풍선을 모루 그림 위에 겹쳐 띄운다. [tiny]면 모루 자리를 고정 높이로 둔다.
  Widget _forgeColumn(double width, bool compact, bool tiny) {
    // 간격 크기: 넉넉한 화면은 기존 값, 촘촘한 화면은 줄인 값.
    final gapL = compact ? 4.0 : 10.0;
    final gapM = compact ? 4.0 : 8.0;
    final gapS = compact ? 3.0 : 6.0;
    final tutorial = widget.run.tutorialLine;

    // 모루 그림 영역. 촘촘한 화면이면 튜토리얼 말풍선을 그 위쪽에 겹친다.
    Widget anvil = _buildAnvilArea();
    if (compact && tutorial != null) {
      anvil = Stack(
        children: [
          Positioned.fill(child: anvil),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: _TutorialBubble(text: tutorial),
          ),
        ],
      );
    }

    return Column(
      children: [
        _buildNavRow(),
        // 가게 간판은 장식이라 작은 화면에서는 뺀다(치장 상점의 간판은 홈에서도 보인다).
        if (!compact) ...[
          SizedBox(height: gapS),
          SignBanner(look: _look, height: 22),
        ],
        SizedBox(height: gapS),
        _TopBar(
          dayLabel: widget.run.dayLabel,
          gold: _s.gold,
          customers: '손님 ${_s.customersSeenToday}/${_s.totalCustomersToday}',
          hearts: widget.run.reputation,
          maxHearts: widget.run.maxReputation,
          curses: _s.charms.curses,
        ),
        // 오늘 밤 임대료(19단계). 영업 내내 보이게 둔다(골드 계획을 세우라고).
        if (widget.run.rentToday > 0)
          _RentLine(
            rent: widget.run.rentToday,
            short: _s.gold < widget.run.rentToday,
          ),
        // 오늘 아침 사건(20단계). 누르면 카드를 다시 펼친다.
        if (widget.run.eventToday case final event?)
          _EventLine(
            event: event,
            onTap: () => setState(() => _eventReopened = true),
          ),
        // 그날 첫 손님에게 대답하기 전까지 그날 구성을 한 줄 보여 준다.
        // 작은 화면에서는 뺀다(손님 수는 위 줄에 이미 있다).
        if (!compact && _s.recordsOfDay(_s.day).isEmpty && _s.order == null)
          _DayIntro(text: _dayIntroText()),
        SizedBox(height: gapL),
        _CustomerCard(session: _s),
        // 튜토리얼(23단계): 첫 판 첫날 손님 셋이 한 줄씩 가르친다.
        if (!compact && tutorial != null) _TutorialBubble(text: tutorial),
        SizedBox(height: gapM),
        // 가운데 영역은 남는 높이를 모두 쓴다. 기기마다 화면 높이가 달라도
        // 모루 그림이 그만큼 커지거나 작아진다. 스크롤 화면에서는 고정 높이.
        if (tiny)
          SizedBox(
            key: const ValueKey('anvil-area'),
            height: minAnvilHeight,
            child: anvil,
          )
        else
          Expanded(key: const ValueKey('anvil-area'), child: anvil),
        SizedBox(height: gapM),
        // 누르기 전에는 기본 확률, 누른 뒤 0.3초는 타이밍이 반영된 확률.
        _OddsBar(
          odds: _pending == null
              ? _s.nextOdds
              : _s.oddsWithBonus(_s.bonusFor(_pending!)),
          // 왕실 주문 "퍼펙트가 아니면 -10%p"까지 넣은 실제 보정.
          timingBonus: _pending == null ? null : _s.bonusFor(_pending!),
        ),
        SizedBox(height: gapL),
        _HeatGauge(heat: _s.heat, max: _s.heatMax, bonus: _s.table.heatBonus),
        SizedBox(height: gapL),
        _buildTimingGauge(),
        SizedBox(height: gapM),
        _buildActionButton(width),
        SizedBox(height: gapS),
        _CharmHint(session: _s, collapseWhenEmpty: compact),
        SizedBox(height: compact ? 2 : 4),
        _CharmSlots(
          charms: _s.charms.charms,
          slots: _s.charms.openSlots,
          onLongPress: _onCharmSlotLongPress,
        ),
      ],
    );
  }

  /// 그날 소개 한 줄. 예) "손님 3명 · 기사가 찾아오기 시작했어요".
  /// 왕실 주문이 오는 날은 왕실 주문까지 센다.
  String _dayIntroText() {
    final plan = _s.todayPlan;
    final count = _s.totalCustomersToday;
    return '손님 $count명 · ${plan.intro}';
  }

  /// 맨 위 이동 줄: 왼쪽 [홈], 가운데 모드 이름, 오른쪽 [마감].
  /// 망치 결과를 기다리는 0.3초와 파괴 연출 중에는 눌러도 반응하지 않는다.
  Widget _buildNavRow() {
    final busy = _pending != null || _locked;
    return Row(
      children: [
        SmallNavButton(label: '홈', enabled: !busy, onPressed: widget.onHome),
        Expanded(
          child: Text(
            widget.run.mode.label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, color: Palette.textDim),
          ),
        ),
        SmallNavButton(
          key: const ValueKey('close-day'),
          label: '마감',
          // 오늘 손님을 다 받아야 마감할 수 있다(기획안: 손님 3명이 끝나면 다음 날로).
          enabled: !busy && _s.isDayDone,
          onPressed: widget.onCloseDay,
        ),
      ],
    );
  }

  /// 판정에 따른 화면 흔들림 세기(픽셀). 빗나감은 헛손질이라 거의 안 흔들린다.
  double _tapStrength() {
    final grade = (_pending ?? _s.lastTiming)?.grade;
    return switch (grade) {
      TimingGrade.perfect => 7,
      TimingGrade.good => 4,
      TimingGrade.normal => 2,
      TimingGrade.miss || null => 1,
    };
  }

  /// 타이밍 게이지와 그 아래 안내 한 줄.
  Widget _buildTimingGauge() {
    final shown = _pending ?? _s.lastTiming;
    final active = _s.canHammer && !_locked;

    String caption;
    Color color;
    if (shown != null) {
      caption = shown.label;
      if (shown.comboBonus > 0) caption += ' (연속 +${shown.comboBonus})';
      color = shown.grade == TimingGrade.miss
          ? Palette.textDim
          : colorForGrade(shown.grade);
    } else {
      caption = '가운데에서 누르면 퍼펙트 +${TimingGrade.perfect.bonus}%p';
      color = Palette.textDim;
    }
    // 퍼펙트가 이어지는 중이면 다음 퍼펙트에 붙을 보너스를 알려 준다.
    final next = _s.timing.nextComboBonus;
    if (_pending == null && next > 0) {
      caption += ' · 다음 퍼펙트 +${TimingGrade.perfect.bonus + next}%p';
    }

    return TimingGauge(
      zones: _s.timing.zones,
      marker: _marker,
      caption: caption,
      captionColor: color,
      active: active,
      highlight: _pending?.grade,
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
        final flash = _hitStop
            ? 0.9 // 퍼펙트 히트스톱: 0.06초 동안 모루가 하얗게 번쩍이며 멈춘다
            : (active && success ? (1 - t) * 0.7 : 0.0);

        return Column(
          children: [
            Expanded(
              // 벽 장식(치장)은 흔들리지 않는 배경, 모루와 무기만 흔들린다.
              // 파티클이 날리는 동안 매 프레임 이 칸만 다시 그리도록 경계를 둔다(25단계).
              child: RepaintBoundary(
                key: const ValueKey('anvil-repaint'),
                child: CustomPaint(
                  painter: WallDecorPainter(_look.wall),
                  // 파티클(22단계)은 모루 위에 겹쳐 그리고, 누르기를 가로채지 않는다.
                  foregroundPainter: ForgeFxPainter(_fx, _fxTime),
                  child: Transform.translate(
                    offset: Offset(shake, 0),
                    child: CustomPaint(
                      painter: AnvilPainter(
                        level: _s.level,
                        hasWeapon: _s.hasWeapon,
                        weapon: _s.weapon,
                        flash: flash,
                        look: _look,
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            _LevelLabel(level: _s.level, hasWeapon: _s.hasWeapon),
            // 무기 이름과 모습 등급(예: 녹슨 검 → 문양 강철 검). 단계가 오르면 이름도 바뀐다.
            if (_s.hasWeapon && _s.currentOrder != null)
              Text(
                _s.weaponName,
                key: const ValueKey('weapon-name'),
                style: TextStyle(
                  fontSize: 13,
                  color: glowColorForLevel(_s.level) ?? Palette.textDim,
                ),
              ),
            const SizedBox(height: 4),
            _ResultLine(session: _s),
          ],
        );
      },
    );
  }

  /// 망치 버튼 자리. 상황에 따라 알맞은 버튼만 보여 준다.
  /// - 손님이 기다림: [거절] [받기]
  /// - 주문 진행 중, 목표 아래: [포기] [망치]
  /// - 목표에 닿음: [납품] [한 번 더] (한 번 더는 망치와 같이 타이밍으로 판정)
  /// - 주문 중 골드가 모자람: [포기]
  /// - 주문이 끝남: [다음 손님], 오늘 손님을 다 받았으면 [마감하기]
  /// - 골드가 바닥남: [결과 보기]
  Widget _buildActionButton(double screenWidth) {
    // 기획안: 망치 버튼은 화면 폭의 절반, 엄지가 닿는 아래쪽.
    final width = max(160.0, screenWidth / 2);
    // 두 버튼을 나란히 둘 때: 화면 가장자리 여백(16+16)과 버튼 사이(12)를 빼고 반씩.
    final half = (screenWidth - 32 - 12) / 2;
    final block = _s.hammerBlock;
    final offer = _s.offer;
    final order = _s.order;

    if (offer != null) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // 왕실 주문은 거절할 수 없다. 거절 자리에 안내만 둔다.
          if (_s.canReject)
            _dimButton(
              key: const ValueKey('reject'),
              label: '거절',
              // 하루 공짜 거절이 남았으면 그 횟수, 다 썼으면 평판 -1을 미리 알린다.
              subLabel: _s.freeRejectsLeft > 0
                  ? '공짜 ${_s.freeRejectsLeft}번 남음'
                  : '평판 ♥ -1',
              width: half,
              onPressed: _onReject,
            )
          else
            SizedBox(
              key: const ValueKey('royal-no-reject'),
              width: half,
              child: const Text(
                '왕실 주문은\n거절할 수 없어요',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Palette.glowGold),
              ),
            ),
          const SizedBox(width: 12),
          PixelButton(
            key: const ValueKey('accept'),
            label: '받기',
            subLabel: '목표 +${offer.target}',
            width: half,
            height: 72,
            fontSize: 22,
            onPressed: _onAccept,
          ),
        ],
      );
    }

    if (order != null && _s.isAtDecision) {
      // 기획안의 납품 결정: "납품(보수 X)"과 "한 번 더(팁 +Y, 깨지면 위약금 Z)".
      final canMore = block == null;
      final tip = _s.payoutIfOneMore - _s.payoutNow;
      final String moreSub;
      if (block == HammerBlock.maxLevel) {
        moreSub = '최고 단계예요';
      } else if (block == HammerBlock.notEnoughGold) {
        moreSub = '골드가 모자라요';
      } else {
        final loss = _s.charms.insuranceLeft > 0
            ? '깨지면 보험'
            : '깨지면 -${_s.penaltyOf(order)}';
        moreSub = '팁 +$tip · $loss';
      }
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _dimButton(
            key: const ValueKey('deliver'),
            label: '납품',
            subLabel: '보수 ${_s.payoutNow}',
            width: half,
            enabled: !_locked && _pending == null,
            color: Palette.success,
            onPressed: _onDeliver,
          ),
          const SizedBox(width: 12),
          PixelButton(
            key: const ValueKey('one-more'),
            label: '한 번 더',
            subLabel: moreSub,
            width: half,
            height: 72,
            fontSize: 22,
            color: _look.hammerColors[0],
            pressedColor: _look.hammerColors[1],
            shadowColor: _look.hammerColors[2],
            enabled: canMore && !_locked,
            fireOnDown: true, // 망치와 똑같이 손가락이 닿는 순간으로 판정한다
            onPressed: _onHammer,
          ),
        ],
      );
    }

    if (order != null && block == HammerBlock.notEnoughGold) {
      return _dimButton(
        key: const ValueKey('give-up'),
        label: '포기',
        subLabel: '골드가 모자라요 · 위약금 ${_s.giveUpPenalty}',
        width: width,
        onPressed: _onGiveUp,
      );
    }

    if (order != null) {
      // 망치는 가운데 그대로 두고, 왼쪽에 작은 [포기]를 붙인다.
      // 좁은 폰에서도 넘치지 않게, 양옆 [포기] 자리를 빼고 남는 폭까지만 망치를 키운다.
      const small = 64.0;
      final hammerWidth = min(width, screenWidth - 32 - 2 * (small + 12));
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _dimButton(
            key: const ValueKey('give-up'),
            label: '포기',
            width: small,
            fontSize: 16,
            enabled: !_locked && _pending == null,
            onPressed: _onGiveUp,
          ),
          const SizedBox(width: 12),
          PixelButton(
            label: '망치',
            subLabel: '${_s.nextCost}골드',
            width: hammerWidth,
            height: 72,
            fontSize: 26,
            // 망치 치장: 버튼 색만 바뀐다.
            color: _look.hammerColors[0],
            pressedColor: _look.hammerColors[1],
            shadowColor: _look.hammerColors[2],
            enabled: !_locked,
            fireOnDown: true, // 손가락이 닿는 순간으로 판정한다
            onPressed: _onHammer,
          ),
          // 오른쪽에도 같은 폭을 비워 망치가 화면 가운데에 오게 한다.
          // 시간의 모래가 있으면 그 자리에 [되돌리기]를 둔다.
          const SizedBox(width: 12),
          if (_s.canUndo) _undoButton(small) else const SizedBox(width: small),
        ],
      );
    }

    final record = _s.lastRecord;
    final summary = record == null ? null : _recordSummary(record);

    // 광고 되돌리기(15단계): 방금 파괴됐고 이번 판에 아직 안 썼으면, 아래 버튼 옆에
    // [광고 보고 되돌리기]를 붙인다. 시간의 모래가 있으면 그쪽(공짜)을 먼저 쓰게 둔다.
    final showRevive = _s.canAdRevive && !_s.canUndo;
    Widget withRevive(Widget main) => showRevive
        ? Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [main, const SizedBox(width: 12), _adReviveButton(half)],
          )
        : main;
    final mainWidth = showRevive ? half : width;

    // 평판 하트를 다 잃었으면 폐업: 결과 화면으로 간다(골드 바닥보다 먼저 본다).
    if (_s.isClosed) {
      return withRevive(
        PixelButton(
          key: const ValueKey('closed-result'),
          label: '결과 보기',
          subLabel: '평판을 모두 잃었어요',
          width: mainWidth,
          height: 72,
          fontSize: 22,
          enabled: !_locked,
          onPressed: widget.onClosed,
        ),
      );
    }

    if (_s.isBroke) {
      return withRevive(
        PixelButton(
          key: const ValueKey('broke-result'),
          label: '결과 보기',
          subLabel: '골드가 바닥났어요',
          width: mainWidth,
          height: 72,
          fontSize: 22,
          enabled: !_locked,
          onPressed: widget.onBroke,
        ),
      );
    }

    if (_s.isDayDone) {
      return withRevive(
        PixelButton(
          key: const ValueKey('close-day-main'),
          label: '마감하기',
          subLabel: '오늘 손님을 다 받았어요',
          width: mainWidth,
          height: 72,
          fontSize: 22,
          enabled: !_locked,
          onPressed: widget.onCloseDay,
        ),
      );
    }

    final next = _dimButton(
      key: const ValueKey('next-customer'),
      label: '다음 손님',
      subLabel: summary,
      width: mainWidth,
      enabled: !_locked,
      onPressed: _onNextCustomer,
    );
    // 파괴로 주문이 끝난 직후에도 시간의 모래로 되돌릴 수 있다.
    if (!_s.canUndo) return withRevive(next);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [next, const SizedBox(width: 12), _undoButton(64)],
    );
  }

  /// 광고 되돌리기 버튼(판당 1번). 광고를 끝까지 보면 파괴 전 단계로 돌아간다.
  Widget _adReviveButton(double width) => PixelButton(
    key: const ValueKey('ad-revive'),
    label: '되돌리기',
    subLabel: AdService.instance.showsRealAds ? '광고 보기 · 판당 1번' : '판당 1번',
    width: width,
    height: 72,
    fontSize: 20,
    enabled: !_locked && !_adBusy,
    color: Palette.glowBlue,
    pressedColor: const Color(0xFF3A86CC),
    shadowColor: const Color(0xFF1E4A78),
    onPressed: _onAdRevive,
  );

  Future<void> _onAdRevive() async {
    setState(() => _adBusy = true);
    final earned = await AdService.instance.showRewarded(AdPlacement.revive);
    if (!mounted) return;
    setState(() {
      _adBusy = false;
      if (earned && _s.reviveFromAd()) {
        _syncGauge();
      } else if (!earned) {
        _adMessage = '광고를 끝까지 보지 않았거나 불러오지 못했어요';
      }
    });
    final msg = _adMessage;
    if (msg != null) {
      _adMessage = null;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(msg), duration: const Duration(seconds: 2)),
      );
    }
  }

  /// 시간의 모래: 방금 망치질을 되돌리는 작은 버튼(판당 1번).
  Widget _undoButton(double width) => _dimButton(
    key: const ValueKey('undo'),
    label: '되돌리기',
    width: width,
    fontSize: 13,
    enabled: !_locked && _pending == null,
    color: Palette.stoneLight,
    onPressed: () => setState(() {
      _s.undoLast();
      _syncGauge();
    }),
  );

  /// 덜 눈에 띄는 어두운 버튼(거절, 포기, 다음 손님 등).
  Widget _dimButton({
    required Key key,
    required String label,
    required double width,
    required VoidCallback onPressed,
    String? subLabel,
    bool enabled = true,
    double fontSize = 22,
    Color color = Palette.nightLight,
  }) {
    return PixelButton(
      key: key,
      label: label,
      subLabel: subLabel,
      width: width,
      height: 72,
      fontSize: fontSize,
      enabled: enabled,
      color: color,
      pressedColor: Palette.nightMid,
      shadowColor: Palette.night,
      onPressed: onPressed,
    );
  }
}

/// 그날 소개 한 줄(11단계 판 구성). 첫 손님에게 대답하면 사라진다.
/// 오늘 아침 사건 한 줄(20단계). 누르면 카드를 다시 본다.
class _EventLine extends StatelessWidget {
  const _EventLine({required this.event, required this.onTap});

  final DayEvent event;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: GestureDetector(
        key: const ValueKey('event-today'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 14,
                height: 14,
                child: CustomPaint(painter: EventIconPainter(event.icon)),
              ),
              const SizedBox(width: 4),
              Text(
                '오늘의 사건: ${event.name}',
                style: TextStyle(fontSize: 12, color: toneColor(event.tone)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 오늘 밤 낼 임대료 한 줄(19단계). 가진 골드가 모자라면 붉게 그린다.
class _RentLine extends StatelessWidget {
  const _RentLine({required this.rent, required this.short});

  final int rent;

  /// 지금 골드로는 임대료를 못 내는지.
  final bool short;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: Text(
        short ? '오늘 밤 임대료 $rent골드 · 골드가 모자라요' : '오늘 밤 임대료 $rent골드',
        key: const ValueKey('rent-today'),
        style: TextStyle(
          fontSize: 12,
          color: short ? Palette.destroy : Palette.textDim,
        ),
      ),
    );
  }
}

class _DayIntro extends StatelessWidget {
  const _DayIntro({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        text,
        key: const ValueKey('day-intro'),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 13, color: Palette.glowGold),
      ),
    );
  }
}

/// 맨 위 줄: 일차, 골드, 평판 하트.
/// 일차는 판 정보([RunState.dayLabel])에서 온다. 그 옆에 오늘 몇 번째 손님인지.
/// 평판 하트는 판 정보([RunState.reputation])를 그린다. 잃은 하트는 빈 하트(♡)로.
class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.dayLabel,
    required this.gold,
    required this.customers,
    required this.hearts,
    this.maxHearts = RunState.startReputation,
    this.curses = const [],
  });

  final String dayLabel;

  /// 하드 모드에서 받은 제약(17단계). 하트 옆에 작은 표시로 그린다.
  final List<Curse> curses;

  /// 하트 최대치(기본 3, 믿음직한 간판이면 4).
  final int maxHearts;
  final int gold;
  final String customers;

  /// 남은 평판 하트 수(0~3).
  final int hearts;

  @override
  Widget build(BuildContext context) {
    const label = TextStyle(fontSize: 16, color: Palette.text);
    return Row(
      children: [
        Text(dayLabel, key: const ValueKey('day'), style: label),
        const SizedBox(width: 8),
        // 글자를 크게 키운 기기에서 줄이 넘치지 않게, 손님 수 글자는 자리가 모자라면 줄인다.
        Flexible(
          child: Text(
            customers,
            key: const ValueKey('customer-count'),
            style: const TextStyle(fontSize: 13, color: Palette.textDim),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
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
        // 평판 하트 (♥ 글자는 기기 기본 글꼴로 그림). 잃은 하트는 빈 하트로 남긴다.
        Text(
          '♥' * hearts.clamp(0, maxHearts) +
              '♡' * (maxHearts - hearts).clamp(0, maxHearts),
          key: const ValueKey('hearts'),
          style: const TextStyle(fontSize: 18, color: Palette.heart),
        ),
        // 하드 모드 제약: 하트 옆에 작은 표시. 누르면 내용이 뜬다.
        if (curses.isNotEmpty) ...[
          const SizedBox(width: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 74),
            child: CurseStrip(curses: curses, size: 14),
          ),
        ],
      ],
    );
  }
}

/// 끝난 손님 기록을 짧은 한 줄로. 예) "납품 +30골드", "파괴 · 위약금 -10골드".
/// 평판이 줄었으면 끝에 " · 평판 -1"을 붙인다.
String _recordSummary(OrderRecord r) {
  final text = switch (r.outcome) {
    OrderOutcome.delivered => '납품 +${r.goldChange}골드',
    OrderOutcome.destroyed => '위약금 ${r.goldChange}골드',
    OrderOutcome.gaveUp => '포기 · 위약금 ${r.goldChange}골드',
    OrderOutcome.rejected => '거절',
  };
  return r.reputationChange < 0 ? '$text · 평판 ${r.reputationChange}' : text;
}

/// 손님 카드: 얼굴, 이름, 한마디, 그리고 주문 카드의 다섯 가지 정보
/// (무기와 지금 단계, 목표 단계, 보수, 위약금, 초과 단계당 팁).
///
/// 손님이 기다리는 중이면 "새 손님", 주문을 받았으면 "주문 진행 중",
/// 주문이 끝났으면 어떻게 끝났는지를 위에 붙인다.
class _CustomerCard extends StatelessWidget {
  const _CustomerCard({required this.session});

  final ForgeSession session;

  @override
  Widget build(BuildContext context) {
    final order = session.currentOrder;
    final record = session.lastRecord;
    // 주문이 막 끝났으면 끝난 주문을 그대로 보여 준다(다음 손님을 부르기 전까지).
    final shown =
        order ??
        (record != null && record.outcome != OrderOutcome.rejected
            ? record.order
            : null);

    final String status;
    final Color statusColor;
    if (session.offer != null) {
      status = '새 손님';
      statusColor = Palette.forgeLight;
    } else if (session.isAtDecision) {
      status = '목표 달성!';
      statusColor = Palette.success;
    } else if (session.order != null) {
      status = '주문 진행 중';
      statusColor = Palette.glowBlue;
    } else if (record != null && record.outcome == OrderOutcome.delivered) {
      status = '납품 완료';
      statusColor = Palette.success;
    } else if (record != null && record.outcome == OrderOutcome.destroyed) {
      status = '주문 실패';
      statusColor = Palette.destroy;
    } else if (record != null && record.outcome == OrderOutcome.gaveUp) {
      status = '포기함';
      statusColor = Palette.down;
    } else {
      status = '';
      statusColor = Palette.textDim;
    }

    const dim = TextStyle(fontSize: 12, color: Palette.textDim);
    return Container(
      key: const ValueKey('customer-card'),
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Palette.night,
        // 왕실 주문은 금빛 테두리로 눈에 띄게.
        border: Border.all(
          color: shown?.isRoyal == true ? Palette.glowGold : Palette.stoneLight,
          width: 2,
        ),
      ),
      child: Row(
        children: [
          CustomerPortrait(kind: shown?.kind, size: 52),
          const SizedBox(width: 10),
          Expanded(
            child: shown == null
                ? const Text('손님을 기다리는 중…', style: dim)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            shown.kind.label,
                            key: const ValueKey('customer-name'),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: Palette.text,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            status,
                            style: TextStyle(fontSize: 12, color: statusColor),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${weaponDisplayName(shown.weapon, shown.startLevel)} +${shown.startLevel} → 목표 +${shown.target}',
                        key: const ValueKey('order-target'),
                        style: const TextStyle(
                          fontSize: 14,
                          color: Palette.forgeLight,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        // 부적(단골 장부, 사채업자의 도장, 황금 집게)이 바꾼 값을 보여 준다.
                        '보수 ${session.payOf(shown)} · 위약금 ${session.penaltyOf(shown)} · 팁 ${session.tipPerLevelOf(shown)}/단계',
                        key: const ValueKey('order-terms'),
                        style: dim,
                      ),
                      // 왕실 주문의 특수 규칙은 주문 내내 보인다.
                      if (shown.royalRule != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          '왕실 규칙: ${shown.royalRule!.label} · ${shown.royalRule!.description}',
                          key: const ValueKey('royal-rule'),
                          style: const TextStyle(
                            fontSize: 11,
                            color: Palette.glowGold,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ] else if (session.offer != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          '"${shown.kind.line}"',
                          style: dim.copyWith(fontSize: 11),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// 튜토리얼 말풍선(23단계). 손님 카드 바로 아래에 꼬리를 달고 한 줄로 뜬다.
/// 손님이 하는 말처럼 보이게, 위쪽에 작은 삼각형(말풍선 꼬리)을 그린다.
class _TutorialBubble extends StatelessWidget {
  const _TutorialBubble({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey('tutorial-bubble'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 말풍선 꼬리: 손님 얼굴 쪽(왼쪽)을 가리킨다.
        const Padding(
          padding: EdgeInsets.only(left: 22),
          child: CustomPaint(size: Size(12, 6), painter: _BubbleTail()),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          color: Palette.spark,
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 12,
              height: 1.3,
              fontWeight: FontWeight.w700,
              color: Palette.nightDeep,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

/// 말풍선 꼬리(위를 향한 작은 삼각형).
class _BubbleTail extends CustomPainter {
  const _BubbleTail();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, size.height)
      ..lineTo(size.width / 2, 0)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = Palette.spark);
  }

  @override
  bool shouldRepaint(_BubbleTail oldDelegate) => false;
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

    final record = session.lastRecord;
    final justFinished =
        session.order == null && session.offer == null && record != null;
    if (session.offer != null) {
      text = '주문을 받을까요?';
      color = Palette.textDim;
    } else if (justFinished && record.outcome == OrderOutcome.delivered) {
      final tip = record.level > record.order.target ? ' (팁 포함)' : '';
      text =
          '납품! +${record.level} ${weaponDisplayName(record.order.weapon, record.level)}, 보수 +${record.goldChange}골드$tip';
      color = Palette.success;
    } else if (justFinished && record.outcome == OrderOutcome.destroyed) {
      text = record.goldChange > 0
          ? '파괴! 녹슨 보험증서로 ${record.goldChange}골드를 받았어요'
          : '파괴! 위약금 ${-record.goldChange}골드를 물었어요';
      color = Palette.destroy;
    } else if (justFinished && record.outcome == OrderOutcome.gaveUp) {
      text = '무기를 돌려줬어요. 위약금 ${-record.goldChange}골드';
      color = Palette.down;
    } else if (session.isAtDecision) {
      // 기획안: 목표에 닿은 순간이 게임에서 가장 많이 반복되는 결정.
      final head = switch (r?.outcome) {
        EnhanceOutcome.keep => '유지.',
        EnhanceOutcome.down => '하락!',
        _ => '목표 달성!',
      };
      text = '$head 납품할까요, 한 번 더 갈까요?';
      color = Palette.glowGold;
    } else if (r == null) {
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
      // 부적이 결과를 바꿨으면(쌍둥이 불꽃, 고양이 발바닥, 불사조의 재) 그 말을 보여 준다.
      final note = session.lastCharmNote;
      if (note != null) {
        text = note;
        color = Palette.glowGold;
      }
    }

    return SizedBox(
      height: 20,
      child: Text(
        text,
        key: const ValueKey('result'),
        style: TextStyle(fontSize: 15, color: color),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

/// 성공·유지·하락·파괴 확률 막대. 기획안: 숨기지 않고 항상 보여 준다.
class _OddsBar extends StatelessWidget {
  const _OddsBar({required this.odds, this.timingBonus});

  /// null이면(무기가 없거나 +10) 회색 빈 막대.
  final EnhanceOdds? odds;

  /// 망치를 누른 직후 0.3초 동안만 들어오는 타이밍 보정(%p).
  /// 있으면 막대 테두리를 판정 색으로 바꿔 "내 손이 바꾼 확률"임을 보여 준다.
  final int? timingBonus;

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
            border: Border.all(
              color: switch (timingBonus) {
                null => Palette.nightDeep,
                > 0 => Palette.spark,
                < 0 => Palette.destroy,
                _ => Palette.textDim,
              },
              width: 2,
            ),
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
            // 글자가 커도 네 칸이 한 줄에 들어가게, 칸마다 자리가 모자라면 글씨를 줄인다.
            for (final (name, percent, color) in parts)
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    o == null ? '$name -' : '$name $percent%',
                    style: TextStyle(fontSize: 12, color: color),
                  ),
                ),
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

/// 다음 시도에 부적이 더하는 보정 한 줄(주사위 눈, 식은 물통, 붉은 달).
/// 보정이 없어도 같은 높이를 차지해서, 글이 생겼다 사라질 때 화면이 들썩이지 않는다.
class _CharmHint extends StatelessWidget {
  const _CharmHint({required this.session, this.collapseWhenEmpty = false});

  final ForgeSession session;

  /// 보여 줄 말이 없을 때 자리를 비우지 않고 아예 접는다(작은 화면, 25단계).
  final bool collapseWhenEmpty;

  @override
  Widget build(BuildContext context) {
    final parts = <String>[];
    final level = session.level;
    final active = session.order != null && session.hasWeapon;
    if (active && level < session.table.maxLevel) {
      final charms = session.charms;
      final dice = charms.dice;
      if (dice != null) parts.add('주사위 ${dice >= 0 ? '+' : ''}$dice%p');
      if (charms.coolBonus > 0) parts.add('식은 물통 +${charms.coolBonus}%p');
      final (moonSuccess, moonDestroy) = charms.highTargetBonus(level + 1);
      if (moonSuccess > 0 || moonDestroy > 0) {
        parts.add('붉은 달 성공 +$moonSuccess%p · 파괴 +$moonDestroy%p');
      }
    }
    if (collapseWhenEmpty && parts.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 16,
      child: Text(
        parts.join('  ·  '),
        key: const ValueKey('charm-hint'),
        style: const TextStyle(fontSize: 12, color: Palette.glowPurple),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

/// 맨 아래 부적 슬롯 5칸. 끼운 부적은 왼쪽부터 채워진다. 길게 누르면 설명.
class _CharmSlots extends StatelessWidget {
  const _CharmSlots({
    required this.charms,
    required this.slots,
    required this.onLongPress,
  });

  final List<Charm> charms;
  final int slots;
  final void Function(Charm? charm) onLongPress;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var i = 0; i < slots; i++)
          GestureDetector(
            key: ValueKey('charm-slot-$i'),
            onLongPress: () =>
                onLongPress(i < charms.length ? charms[i] : null),
            child: CharmBadge(
              charm: i < charms.length ? charms[i] : null,
              size: 52,
            ),
          ),
      ],
    );
  }
}
