import 'package:material_ui/material_ui.dart';

import '../audio/sound_board.dart';
import 'palette.dart';

/// 둥근 모서리 없이 각진 픽셀아트 스타일 버튼.
///
/// 누르고 있는 동안 아래로 살짝 눌려 들어가 보이도록 그림자를 줄인다.
/// [enabled]가 false면 회색으로 바뀌고 눌러도 아무 일도 없다.
/// [subLabel]을 주면 큰 글자 아래에 작은 글자 한 줄이 붙는다(예: 시도 비용).
/// [fireOnDown]이 true면 손가락을 뗄 때가 아니라 닿는 순간 [onPressed]를 부른다.
/// 망치처럼 "누른 순간"의 타이밍이 중요한 버튼에 쓴다.
/// 보통 버튼은 손가락을 뗄 때 '틱' 소리를 낸다. 망치처럼 따로 소리를 내는
/// 버튼([fireOnDown])이나 [clickSound]를 끈 버튼은 내지 않는다.
class PixelButton extends StatefulWidget {
  const PixelButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.subLabel,
    this.enabled = true,
    this.width = 220,
    this.height = 64,
    this.fontSize = 24,
    this.color = Palette.forge,
    this.pressedColor = Palette.ember,
    this.shadowColor = Palette.emberDark,
    this.fireOnDown = false,
    this.clickSound = true,
  });

  final String label;
  final String? subLabel;
  final VoidCallback onPressed;
  final bool enabled;
  final double width;
  final double height;
  final double fontSize;
  final Color color;
  final Color pressedColor;
  final Color shadowColor;
  final bool fireOnDown;
  final bool clickSound;

  @override
  State<PixelButton> createState() => _PixelButtonState();
}

class _PixelButtonState extends State<PixelButton> {
  bool _pressed = false;

  static const double _depth = 6;

  void _setPressed(bool value) {
    if (!widget.enabled) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled;
    final offset = _pressed ? _depth - 2 : 0.0;
    final face = !enabled
        ? Palette.stone
        : (_pressed ? widget.pressedColor : widget.color);
    final shadow = enabled ? widget.shadowColor : Palette.stoneDark;
    final textColor = enabled ? Palette.text : Palette.textDim;

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      // fireOnDown이면 Listener로 손가락이 닿는 즉시 부른다. GestureDetector의 탭은
      // 다른 제스처와 겨룰 때 판정이 조금 늦어질 수 있어서, 타이밍 판정에는 쓰지 않는다.
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) {
          if (enabled && widget.fireOnDown) widget.onPressed();
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _setPressed(true),
          onTapCancel: () => _setPressed(false),
          onTapUp: (_) {
            _setPressed(false);
            if (enabled && !widget.fireOnDown) {
              if (widget.clickSound) SoundBoard.instance.play(Sfx.tap);
              widget.onPressed();
            }
          },
          child: SizedBox(
            width: widget.width,
            height: widget.height + _depth,
            child: Stack(
              children: [
                // 버튼 아래 그림자(두께)
                Positioned(
                  left: 0,
                  right: 0,
                  top: _depth,
                  height: widget.height,
                  child: Container(color: shadow),
                ),
                // 버튼 윗면
                Positioned(
                  left: 0,
                  right: 0,
                  top: offset,
                  height: widget.height,
                  child: Container(
                    decoration: BoxDecoration(
                      color: face,
                      border: Border.all(color: Palette.nightDeep, width: 3),
                    ),
                    alignment: Alignment.center,
                    // 글자를 크게 키운 기기(접근성 설정)에서도 버튼 높이 안에 들어가도록,
                    // 넘칠 때만 글씨 묶음 전체를 줄인다(25단계 저사양 점검).
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.label,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: widget.fontSize,
                              color: textColor,
                              shadows: [
                                Shadow(
                                  color: shadow,
                                  offset: const Offset(2, 2),
                                ),
                              ],
                            ),
                          ),
                          if (widget.subLabel != null) ...[
                            const SizedBox(height: 4),
                            // 작은 글씨는 한 줄로만 쓴다. 버튼이 좁으면(두 버튼을 나란히
                            // 둘 때) 줄을 바꾸지 않고 글씨를 조금 줄여 버튼 안에 맞춘다.
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  widget.subLabel!,
                                  maxLines: 1,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: textColor,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
