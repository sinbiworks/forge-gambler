import 'package:material_ui/material_ui.dart';

import '../../nav/routes.dart';
import '../palette.dart';
import '../pixel_button.dart';

/// 타이틀·영업을 뺀 화면들이 같이 쓰는 틀.
///
/// 맨 위에 [홈] 버튼과 화면 제목이 있고, 그 아래에 화면 내용([children])이 세로로 놓인다.
/// [onHome]을 주지 않으면 홈 버튼은 바로 홈으로 간다([goHome]).
/// 판 도중 화면(하루 정산, 상점)은 [onHome]에 [confirmLeaveRun]을 넣어 한 번 묻게 한다.
class GamePage extends StatelessWidget {
  const GamePage({
    super.key,
    required this.title,
    required this.children,
    this.onHome,
    this.showHome = true,
  });

  final String title;
  final List<Widget> children;
  final VoidCallback? onHome;
  final bool showHome;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Palette.nightDeep,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(
            children: [
              // 맨 위 줄: 홈 버튼 · 제목 · (왼쪽과 균형을 맞추는 빈칸)
              SizedBox(
                height: 46,
                child: Row(
                  children: [
                    if (showHome)
                      SmallNavButton(
                        label: '홈',
                        onPressed: onHome ?? () => goHome(context),
                      )
                    else
                      const SizedBox(width: SmallNavButton.width),
                    Expanded(
                      child: Text(
                        title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: Palette.forgeLight,
                        ),
                      ),
                    ),
                    const SizedBox(width: SmallNavButton.width),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // 내용이 길어도 작은 폰에서 잘리지 않게 스크롤할 수 있게 한다.
              Expanded(
                child: SingleChildScrollView(child: Column(children: children)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 화면 위쪽에 두는 작은 이동 버튼(홈, 마감 등).
class SmallNavButton extends StatelessWidget {
  const SmallNavButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.enabled = true,
  });

  static const double width = 72;

  final String label;
  final VoidCallback onPressed;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return PixelButton(
      label: label,
      onPressed: onPressed,
      enabled: enabled,
      width: width,
      height: 34,
      fontSize: 15,
      color: Palette.nightLight,
      pressedColor: Palette.nightMid,
      shadowColor: Palette.night,
    );
  }
}

/// 메뉴용 큰 버튼. 화면 폭에 맞춰 넓게 그린다.
class MenuButton extends StatelessWidget {
  const MenuButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.subLabel,
    this.enabled = true,
    this.primary = false,
  });

  final String label;
  final String? subLabel;
  final VoidCallback onPressed;
  final bool enabled;

  /// true면 주황(가장 중요한 버튼), false면 남색.
  final bool primary;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: PixelButton(
        label: label,
        subLabel: subLabel,
        onPressed: onPressed,
        enabled: enabled,
        width: 260,
        height: subLabel == null ? 54 : 64,
        fontSize: 20,
        color: primary ? Palette.forge : Palette.nightLight,
        pressedColor: primary ? Palette.ember : Palette.nightMid,
        shadowColor: primary ? Palette.emberDark : Palette.night,
      ),
    );
  }
}

/// 아직 내용이 없는 화면에 붙이는 "준비 중" 안내 상자.
/// [note]에 어느 단계에서 무엇을 채우는지 적어 둔다.
class ComingSoonBox extends StatelessWidget {
  const ComingSoonBox({super.key, required this.note});

  final String note;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 24),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Palette.night,
        border: Border.all(color: Palette.stoneLight, width: 2),
      ),
      child: Text(
        '준비 중이에요\n$note',
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 15,
          height: 1.6,
          color: Palette.textDim,
        ),
      ),
    );
  }
}
