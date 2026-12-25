import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/hammer_timing.dart';
import 'palette.dart';

/// 판정마다 쓰는 색. 게이지 구역과 판정 문구가 같은 색을 쓴다.
Color colorForGrade(TimingGrade grade) => switch (grade) {
  TimingGrade.perfect => Palette.spark,
  TimingGrade.good => Palette.forge,
  TimingGrade.normal => Palette.stoneLight,
  TimingGrade.miss => Palette.stoneDark,
};

/// 망치 버튼 위의 타이밍 게이지.
///
/// 가운데로 갈수록 좋은 판정 구역(퍼펙트는 밝은 노랑)이고, 그 위를 흰 표시가
/// 좌우로 왕복한다. 표시 자리는 [marker]가 들고 있고, 값이 바뀔 때마다
/// 게이지만 다시 그린다(화면 전체를 매 프레임 다시 만들지 않기 위해서).
class TimingGauge extends StatelessWidget {
  const TimingGauge({
    super.key,
    required this.zones,
    required this.marker,
    required this.caption,
    required this.captionColor,
    this.active = true,
    this.highlight,
  });

  final TimingZones zones;

  /// 표시 자리(0=왼쪽 끝, 1=오른쪽 끝).
  final ValueListenable<double> marker;

  /// 게이지 아래 한 줄 안내(판정 결과나 사용법).
  final String caption;
  final Color captionColor;

  /// false면 두드릴 수 없는 상태라 게이지를 흐리게 그린다.
  final bool active;

  /// 방금 판정된 구역. 있으면 그 구역 테두리를 밝게 칠해 "여기 맞았다"를 보여 준다.
  final TimingGrade? highlight;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Opacity(
          opacity: active ? 1 : 0.35,
          child: SizedBox(
            height: 26,
            width: double.infinity,
            // 표시가 매 프레임 움직이므로, 다시 그리기를 이 칸 안에만 가둔다(25단계).
            // 이게 없으면 바늘이 움직일 때마다 영업 화면 전체(모루·부적 그림)를
            // 함께 다시 그려서 저사양 폰에서 끊김이 생긴다.
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _GaugePainter(
                  zones: zones,
                  marker: marker,
                  highlight: highlight,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: 18,
          child: Text(
            caption,
            key: const ValueKey('timing'),
            style: TextStyle(fontSize: 13, color: captionColor),
          ),
        ),
      ],
    );
  }
}

class _GaugePainter extends CustomPainter {
  _GaugePainter({required this.zones, required this.marker, this.highlight})
    : super(repaint: marker);

  final TimingZones zones;
  final ValueListenable<double> marker;
  final TimingGrade? highlight;

  @override
  void paint(Canvas canvas, Size size) {
    // 게이지 몸통은 위아래 3px씩 띄워, 표시가 몸통보다 조금 길게 보이게 한다.
    final body = Rect.fromLTWH(0, 3, size.width, size.height - 6);

    // 왼쪽 끝부터 오른쪽 끝까지 구역을 차례로 칠한다:
    // 빗나감 · 보통 · 좋음 · 퍼펙트 · 좋음 · 보통 · 빗나감
    final bands = <(TimingGrade, double)>[
      (TimingGrade.miss, zones.miss),
      (TimingGrade.normal, zones.normal),
      (TimingGrade.good, zones.good),
      (TimingGrade.perfect, zones.perfect),
      (TimingGrade.good, zones.good),
      (TimingGrade.normal, zones.normal),
      (TimingGrade.miss, zones.miss),
    ];

    var x = body.left;
    for (final (grade, width) in bands) {
      final w = width * body.width;
      final rect = Rect.fromLTWH(x, body.top, w, body.height);
      canvas.drawRect(rect, Paint()..color = colorForGrade(grade));
      if (grade == highlight) {
        canvas.drawRect(
          rect.deflate(1),
          Paint()
            ..color = Palette.text
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
      x += w;
    }

    // 픽셀아트처럼 두꺼운 테두리
    canvas.drawRect(
      body,
      Paint()
        ..color = Palette.nightDeep
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );

    // 움직이는 표시: 흰 막대 + 어두운 테두리. 화면 픽셀에 딱 맞도록 정수 위치로 반올림.
    const markerWidth = 6.0;
    final cx = (body.left + marker.value * body.width).roundToDouble();
    final markerRect = Rect.fromLTWH(
      cx - markerWidth / 2,
      0,
      markerWidth,
      size.height,
    );
    canvas.drawRect(markerRect.inflate(2), Paint()..color = Palette.nightDeep);
    canvas.drawRect(markerRect, Paint()..color = Palette.text);
  }

  @override
  bool shouldRepaint(_GaugePainter old) =>
      old.zones != zones || old.highlight != highlight;
}
