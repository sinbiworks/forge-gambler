import 'package:flame/game.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../audio/sound_board.dart';
import '../game/title_backdrop_game.dart';
import '../nav/routes.dart';
import '../settings/app_settings.dart';
import 'palette.dart';
import 'pixel_button.dart';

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

  /// 테스트에서 배경이 멈췄는지 볼 수 있게 열어 둔다.
  @visibleForTesting
  TitleBackdropGame get backdrop => _backdrop;

  /// 다른 화면(홈 등)이 타이틀 위를 덮으면 배경 그리기를 멈춘다(25단계 저사양 점검).
  ///
  /// Flame의 게임 시계는 Flutter의 화면 가림(TickerMode)과 상관없이 돌아서,
  /// 가만두면 홈·영업 화면에 있는 동안에도 1초에 60번씩 화면을 새로 그리자고
  /// 요청한다. 저사양 폰에서는 배터리와 끊김의 원인이 되어, 가려지면 멈추고
  /// 다시 보이면 이어서 움직이게 한다.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = TickerMode.valuesOf(context).enabled;
    if (visible && _backdrop.paused) {
      _backdrop.resumeEngine();
    } else if (!visible && !_backdrop.paused) {
      _backdrop.pauseEngine();
    }
  }

  @override
  void initState() {
    super.initState();
    SoundBoard.instance.music(Bgm.forge); // 22단계: 잔잔한 대장간 곡
  }

  void _onStartPressed() {
    // 짧은 진동으로 눌렀다는 손맛을 준다(진동을 지원하지 않는 기기는 무시됨).
    Buzz.light.play();

    // 홈 화면으로 넘어간다. 홈에서 뒤로 가기를 누르면 타이틀로 돌아온다.
    Navigator.pushNamed(context, Routes.home);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // 1) 움직이는 배경
          // 배경은 매 프레임 다시 그리므로, 그 위의 제목·버튼까지 다시 그리지 않게 경계를 둔다.
          Positioned.fill(
            child: RepaintBoundary(child: GameWidget(game: _backdrop)),
          ),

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
                          label: '시작하기',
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
            fontSize: 16,
            color: Palette.text,
            shadows: _pixelOutline(Palette.nightDeep, 2),
          ),
        ),
      ],
    );
  }
}
