// 망치질 타이밍 미니게임의 규칙(판정, 게이지 속도, 퍼펙트 연속 보너스).
//
// 순수 Dart 코드라 Flutter 없이 돌아간다. 화면은 "지금 표시가 어디 있나"를
// 이 파일에 물어서 그리고, 버튼을 누른 순간의 시간을 넘겨 판정을 받는다.
//
// 기획안 '망치질 타이밍 미니게임':
// - 게이지 가운데부터 바깥으로 퍼펙트 6% → 좋음 양옆 각 15% → 보통 양옆 각 12%
//   → 빗나감 양 끝 각 20% (합 100%).
// - 보정: 퍼펙트 +8%p, 좋음 +4%p, 보통 0, 빗나감 -3%p.
// - 퍼펙트가 이어질 때마다 +1%p씩 더해 최대 +4%p. 그래서 최대 보정이 12%p.
// - 표시가 한 번 왕복하는 데 기본 1.2초, 목표 단계가 높을수록 빨라져 +8 이상은 0.8초.
// - 설정에서 탭 타이밍을 ±80ms로 맞출 수 있고, "자동 망치"는 언제나 보통 판정.

/// 타이밍 판정 네 가지.
enum TimingGrade {
  perfect('퍼펙트', 8),
  good('좋음', 4),
  normal('보통', 0),
  miss('빗나감', -3);

  const TimingGrade(this.label, this.bonus);

  /// 화면에 보여 줄 한국어 이름.
  final String label;

  /// 이 판정이 성공 확률에 더하는 값(%p). 연속 보너스는 따로 더한다.
  final int bonus;
}

/// 게이지 위 판정 구역의 폭. 모두 게이지 전체 폭(1.0)에 대한 비율이다.
///
/// 퍼펙트는 가운데 한 칸, 좋음과 보통은 양옆에 같은 폭으로 한 칸씩 있고,
/// 나머지 양 끝이 빗나감이다. 부적(9단계)이나 왕실 주문(12단계)이
/// 판정 폭을 바꿀 수 있도록 값으로 들고 다닌다.
class TimingZones {
  const TimingZones({this.perfect = 0.06, this.good = 0.15, this.normal = 0.12})
    : assert(perfect + 2 * (good + normal) <= 1.0);

  /// 기획안 기본 폭.
  static const TimingZones standard = TimingZones();

  /// 가운데 퍼펙트 구역 전체 폭.
  final double perfect;

  /// 좋음 구역 한쪽 폭(양옆에 하나씩).
  final double good;

  /// 보통 구역 한쪽 폭(양옆에 하나씩).
  final double normal;

  /// 빗나감 구역 한쪽 폭. 남는 만큼이 양 끝으로 간다.
  double get miss => (1.0 - perfect - 2 * (good + normal)) / 2;

  /// 판정 창 전체를 [factor]배로 바꾼 새 구역. 남는 폭은 빗나감이 된다.
  /// 예) 왕실 주문 "판정 창 절반"은 scaled(0.5).
  TimingZones scaled(double factor) => TimingZones(
    perfect: perfect * factor,
    good: good * factor,
    normal: normal * factor,
  );

  /// 퍼펙트 구역만 [factor]배로 넓힌 새 구역(예: 퍼펙트 판정 폭 50% 넓어지는 부적).
  /// 퍼펙트가 넓어진 만큼 바로 바깥 좋음 구역이 줄어든다.
  TimingZones withPerfectScaled(double factor) {
    final newPerfect = perfect * factor;
    final grow = (newPerfect - perfect) / 2;
    return TimingZones(
      perfect: newPerfect,
      good: (good - grow).clamp(0.0, 1.0),
      normal: normal,
    );
  }

  /// 좋음 구역만 [factor]배로 넓힌 새 구역(부적 '수습생의 메모', 10-1단계).
  /// 넓어진 만큼은 양 끝 빗나감에서 가져온다. 빗나감이 모자라면 남은 만큼만 넓힌다.
  TimingZones withGoodScaled(double factor) {
    final room = (1.0 - perfect - 2 * normal) / 2; // 좋음이 쓸 수 있는 한쪽 최대 폭
    final newGood = (good * factor).clamp(0.0, room);
    return TimingZones(perfect: perfect, good: newGood, normal: normal);
  }

  /// 양 끝 빗나감 구역을 [factor]배로 넓힌 새 구역(하드 모드 제약 '미끄러운 손잡이', 17단계).
  /// 넓어진 만큼 안쪽(퍼펙트·좋음·보통)이 같은 비율로 좁아진다.
  TimingZones withMissScaled(double factor) {
    final inner = 1.0 - 2 * miss; // 지금 안쪽 전체 폭
    if (inner <= 0) return this;
    final newMiss = (miss * factor).clamp(0.0, 0.49);
    return scaled((1.0 - 2 * newMiss) / inner);
  }

  /// 게이지 위치 [position](0=왼쪽 끝, 1=오른쪽 끝)의 판정.
  ///
  /// 가운데(0.5)에서 얼마나 떨어졌는지만 본다. 경계에 딱 걸리면 더 좋은 판정을 준다
  /// (플레이어에게 너그럽게).
  TimingGrade gradeAt(double position) {
    // 소수 계산의 아주 작은 오차(0.030000000000000027 같은)로 경계에서
    // 판정이 뒤집히지 않도록 아주 조금 빼 준다.
    final distance = (position - 0.5).abs() - 1e-9;
    final perfectEdge = perfect / 2;
    final goodEdge = perfectEdge + good;
    final normalEdge = goodEdge + normal;
    if (distance <= perfectEdge) return TimingGrade.perfect;
    if (distance <= goodEdge) return TimingGrade.good;
    if (distance <= normalEdge) return TimingGrade.normal;
    return TimingGrade.miss;
  }
}

/// 망치 한 번의 타이밍 판정 결과.
class TimingResult {
  const TimingResult({
    required this.grade,
    required this.comboBonus,
    required this.position,
    this.auto = false,
  });

  final TimingGrade grade;

  /// 퍼펙트 연속 보너스(%p). 퍼펙트일 때만 0보다 크다.
  final int comboBonus;

  /// 누른 순간 표시가 있던 자리(0~1). 자동 망치면 가운데로 둔다.
  final double position;

  /// 자동 망치로 처리됐는지(점수 기록에 표시를 붙일 때 쓴다).
  final bool auto;

  /// 성공 확률에 더할 전체 보정(%p) = 판정 보정 + 연속 보너스.
  int get bonus => grade.bonus + comboBonus;

  /// "퍼펙트 +9%p"처럼 화면에 보여 줄 한 줄.
  String get label {
    final sign = bonus > 0 ? '+' : '';
    return '${grade.label} $sign$bonus%p';
  }
}

/// 게이지 표시의 움직임과 판정, 퍼펙트 연속 보너스를 다룬다.
///
/// 시간은 바깥에서 넘겨받는다(경과 시간 Duration). 그래서 테스트에서는
/// "0.3초에 눌렀다"를 그대로 넣어 볼 수 있다.
class HammerTiming {
  HammerTiming({
    this.zones = TimingZones.standard,
    this.comboStep = 1,
    this.comboCap = 4,
    int inputOffsetMs = 0,
    this.autoHammer = false,
  }) : _inputOffsetMs = inputOffsetMs.clamp(
         -maxInputOffsetMs,
         maxInputOffsetMs,
       );

  /// 입력 지연 보정의 한계(기획안: ±80ms).
  static const int maxInputOffsetMs = 80;

  /// 판정 구역 폭.
  TimingZones zones;

  /// 퍼펙트가 이어질 때 한 번에 더하는 값(%p).
  final int comboStep;

  /// 퍼펙트 연속 보너스 상한(%p). 전설 부적 '대장장이의 혼'이 없애는 값.
  int comboCap;

  /// 자동 망치(편하게 모드). 켜면 언제나 보통 판정.
  bool autoHammer;

  /// 표시가 퍼펙트 구역을 지날 때 절반 속도로 느려지는지(부적 '모래시계', 10-1단계).
  /// 한 번 왕복하는 전체 시간은 그대로라, 퍼펙트 밖에서는 조금 빨라진다.
  bool perfectSlowdown = false;

  int _inputOffsetMs;

  /// 지금까지 이어진 퍼펙트 횟수.
  int _perfectStreak = 0;

  /// 저장해 둔 퍼펙트 연속 횟수로 되돌린다(자동 저장, 14단계).
  void restoreStreak(int streak) => _perfectStreak = streak < 0 ? 0 : streak;

  /// 탭 타이밍 보정(ms). 양수면 "내 폰은 늦게 반응하니 그만큼 앞당겨 판정"한다.
  int get inputOffsetMs => _inputOffsetMs;
  set inputOffsetMs(int value) =>
      _inputOffsetMs = value.clamp(-maxInputOffsetMs, maxInputOffsetMs);

  /// 지금까지 이어진 퍼펙트 횟수.
  int get perfectStreak => _perfectStreak;

  /// 다음에 퍼펙트를 내면 붙을 연속 보너스(%p). 화면 안내에 쓴다.
  int get nextComboBonus => _comboFor(_perfectStreak);

  int _comboFor(int streak) {
    final bonus = streak * comboStep;
    return bonus > comboCap ? comboCap : bonus;
  }

  /// 표시가 한 번 왕복하는 시간.
  ///
  /// [targetLevel]은 이번 시도로 닿으려는 단계(지금 단계 + 1)다.
  /// 기획안은 "기본 1.2초, +8 이상은 0.8초"만 정해 두어서, 그 사이(+5~+7)는
  /// 한 단계마다 0.1초씩 빨라지도록 정했다.
  ///   +1~+4: 1.2초, +5: 1.1초, +6: 1.0초, +7: 0.9초, +8~+10: 0.8초
  static Duration periodFor(int targetLevel) {
    const slowMs = 1200;
    const fastMs = 800;
    if (targetLevel <= 4) return const Duration(milliseconds: slowMs);
    if (targetLevel >= 8) return const Duration(milliseconds: fastMs);
    return Duration(milliseconds: slowMs - (targetLevel - 4) * 100);
  }

  /// 게이지가 움직이기 시작한 뒤 [elapsed]가 지났을 때 표시의 자리(0~1).
  ///
  /// 왼쪽 끝(0)에서 출발해 오른쪽 끝(1)까지 갔다가 돌아오는 것을 반복한다.
  /// 그래서 한 번 왕복의 4분의 1 시점에 가운데(퍼펙트)를 지난다.
  static double positionAt(Duration elapsed, Duration period) {
    final periodUs = period.inMicroseconds;
    if (periodUs <= 0) return 0.5;
    // 음수 시간(입력 보정으로 출발 전이 된 경우)도 왕복이 이어지도록 나머지를 양수로 만든다.
    final t = ((elapsed.inMicroseconds % periodUs) + periodUs) % periodUs;
    final phase = t / periodUs; // 0~1: 왕복 중 어디쯤인지
    return phase < 0.5 ? phase * 2 : 2 - phase * 2;
  }

  /// 이 규칙(모래시계 포함)에서 [elapsed]가 지났을 때 표시의 자리(0~1).
  /// 화면은 이 값을 그리고, 판정도 같은 값을 써서 "보이는 자리 = 판정 자리"가 된다.
  double markerAt(Duration elapsed, Duration period) {
    final linear = positionAt(elapsed, period);
    if (!perfectSlowdown) return linear;
    return slowedPosition(linear, zones.perfect);
  }

  /// 일정한 속도의 자리 [linear]를, 가운데 폭 [perfect] 구간에서만 절반 속도로 움직이는
  /// 자리로 바꾼다. 한쪽 끝에서 반대쪽 끝까지 가는 시간은 같다.
  ///
  /// 원리: 퍼펙트 구간을 절반 속도로 지나면 그 구간에 시간이 2배 든다.
  /// 그래서 편도 시간을 (1 - p) + 2p = 1 + p 칸으로 나눠 다시 자리를 계산한다.
  /// 왼쪽→오른쪽이든 오른쪽→왼쪽이든 가운데를 기준으로 대칭이라 같은 식을 쓴다.
  static double slowedPosition(double linear, double perfect) {
    final p = perfect.clamp(0.0, 1.0);
    final t = linear * (1 + p); // 편도 안에서 흐른 '시간 칸'
    final a = 0.5 - p / 2; // 퍼펙트 구간이 시작되는 자리
    if (t < a) return t;
    if (t < a + 2 * p) return a + (t - a) / 2;
    return t - p;
  }

  /// 버튼을 누른 순간을 판정한다.
  ///
  /// [elapsed]: 게이지가 움직이기 시작한 뒤 버튼을 누를 때까지의 시간.
  /// [period]: 이번 시도의 왕복 시간([periodFor]).
  /// 판정과 동시에 퍼펙트 연속 횟수도 바뀐다(퍼펙트면 +1, 아니면 0으로).
  TimingResult judge(Duration elapsed, Duration period) {
    if (autoHammer) {
      _perfectStreak = 0;
      return const TimingResult(
        grade: TimingGrade.normal,
        comboBonus: 0,
        position: 0.5,
        auto: true,
      );
    }

    // 입력 지연 보정: 화면 반응이 늦은 폰이라면 실제로 손이 닿은 건
    // 더 이른 시점이므로, 보정값만큼 시간을 앞당겨 판정한다.
    final adjusted = elapsed - Duration(milliseconds: _inputOffsetMs);
    final position = markerAt(adjusted, period);
    final grade = zones.gradeAt(position);

    // 퍼펙트 연속 보너스: 이미 이어진 퍼펙트 수만큼 더한다.
    // 첫 퍼펙트 +0, 두 번째 연속 +1, … 다섯 번째부터 +4(상한).
    var combo = 0;
    if (grade == TimingGrade.perfect) {
      combo = _comboFor(_perfectStreak);
      _perfectStreak++;
    } else {
      _perfectStreak = 0;
    }

    return TimingResult(grade: grade, comboBonus: combo, position: position);
  }

  /// 처음부터 다시 시작할 때 연속 퍼펙트 기록을 지운다.
  void reset() => _perfectStreak = 0;
}
