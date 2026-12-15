import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../game/title_backdrop_game.dart';
import 'palette.dart';

/// 앱을 켜면 처음 보이는 타이틀 화면.
///
/// 구조는 기획안의 기술 스택을 따른다.
/// - 뒤쪽: Flame으로 그리는 움직이는 배경(밤하늘과 타오르는 용광로)
/// - 앞쪽: Flutter 위젯으로 만든 제목과 시작 버튼
class TitleScreen extends StatefulWidget {
  const TitleScreen({super.key});

  @override
  State<TitleScreen> createState() => _TitleScreenState();
}

class _TitleScreenState extends State<TitleScreen> {
  // 게임 객체는 한 번만 만들어 둔다. build 안에서 만들면
  // 화면이 다시 그려질 때마다 배경이 처음부터 다시 시작된다.
  final TitleBackdropGame _backdrop = TitleBackdropGame();

  void _onStartPressed() {
    // 짧은 진동으로 눌렀다는 손맛을 준다(진동을 지원하지 않는 기기는 무시됨).
    HapticFeedback.lightImpact();

    // 영업 화면은 아직 없으므로 안내만 띄운다.
    // 영업 화면을 만들면 여기서 Navigator.push로 넘어가게 바꾸면 된다.
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          backgroundColor: Palette.night,
          content: Text(
            '영업 화면은 준비 중이에요!',
            style: TextStyle(fontFamily: 'Galmuri11', color: Palette.text),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // 1) 움직이는 배경
          Positioned.fill(child: GameWidget(game: _backdrop)),

          // 2) 제목과 버튼. 상태 표시줄과 내비게이션 바를 피해서 배치한다.
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final h = constraints.maxHeight;
                return Stack(
                  children: [
                    Positioned(
                      left: 24,
                      right: 24,
                      top: h * 0.10,
                      child: const _GameTitle(),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      // 화면 아래 땅 부분, 엄지가 닿기 쉬운 자리에 둔다.
                      bottom: h * 0.05,
                      child: Center(
                        child: PixelButton(
                          label: '영업 시작',
                          onPressed: _onStartPressed,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// 게임 이름과 한 줄 소개.
class _GameTitle extends StatelessWidget {
  const _GameTitle();

  /// 픽셀 폰트에 어울리는 각진 외곽선.
  /// 흐림 없는 그림자를 상하좌우 대각선으로 겹쳐서 테두리처럼 보이게 한다.
  static List<Shadow> _pixelOutline(Color color, double w) => [
    for (final dx in [-w, 0.0, w])
      for (final dy in [-w, 0.0, w])
        if (dx != 0 || dy != 0) Shadow(color: color, offset: Offset(dx, dy)),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 화면 폭에 맞춰 글자 크기를 자동으로 줄이거나 키운다.
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            kGameTitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Galmuri11',
              fontWeight: FontWeight.w700,
              fontSize: 52,
              height: 1.1,
              color: Palette.forgeLight,
              shadows: [
                ..._pixelOutline(Palette.emberDark, 3),
                // 아래로 떨어지는 진한 그림자로 입체감을 준다.
                const Shadow(color: Palette.nightDeep, offset: Offset(0, 7)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          '여기서 멈출까, 한 번 더 갈까?',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Galmuri11',
            fontSize: 16,
            color: Palette.text,
            shadows: _pixelOutline(Palette.nightDeep, 2),
          ),
        ),
      ],
    );
  }
}

/// 둥근 모서리 없이 각진 픽셀아트 스타일 버튼.
///
/// 누르고 있는 동안 아래로 살짝 눌려 들어가 보이도록 그림자를 줄인다.
class PixelButton extends StatefulWidget {
  const PixelButton({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  State<PixelButton> createState() => _PixelButtonState();
}

class _PixelButtonState extends State<PixelButton> {
  bool _pressed = false;

  static const double _depth = 6;

  @override
  Widget build(BuildContext context) {
    final offset = _pressed ? _depth - 2 : 0.0;
    return Semantics(
      button: true,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapCancel: () => setState(() => _pressed = false),
        onTapUp: (_) {
          setState(() => _pressed = false);
          widget.onPressed();
        },
        child: SizedBox(
          width: 220,
          height: 64 + _depth,
          child: Stack(
            children: [
              // 버튼 아래 그림자(두께)
              Positioned(
                left: 0,
                right: 0,
                top: _depth,
                height: 64,
                child: Container(color: Palette.emberDark),
              ),
              // 버튼 윗면
              Positioned(
                left: 0,
                right: 0,
                top: offset,
                height: 64,
                child: Container(
                  decoration: BoxDecoration(
                    color: _pressed ? Palette.ember : Palette.forge,
                    border: Border.all(color: Palette.nightDeep, width: 3),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    widget.label,
                    style: const TextStyle(
                      fontFamily: 'Galmuri11',
                      fontWeight: FontWeight.w700,
                      fontSize: 24,
                      color: Palette.text,
                      shadows: [
                        Shadow(color: Palette.emberDark, offset: Offset(2, 2)),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
