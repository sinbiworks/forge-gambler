import 'package:material_ui/material_ui.dart';

import 'palette.dart';

/// 둥근 모서리 없이 각진 픽셀아트 스타일 버튼.
///
/// 누르고 있는 동안 아래로 살짝 눌려 들어가 보이도록 그림자를 줄인다.
/// [enabled]가 false면 회색으로 바뀌고 눌러도 아무 일도 없다.
/// [subLabel]을 주면 큰 글자 아래에 작은 글자 한 줄이 붙는다(예: 시도 비용).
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
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapCancel: () => _setPressed(false),
        onTapUp: (_) {
          _setPressed(false);
          if (enabled) widget.onPressed();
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
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.label,
                        style: TextStyle(
                          fontFamily: 'Galmuri11',
                          fontWeight: FontWeight.w700,
                          fontSize: widget.fontSize,
                          color: textColor,
                          shadows: [
                            Shadow(color: shadow, offset: const Offset(2, 2)),
                          ],
                        ),
                      ),
                      if (widget.subLabel != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          widget.subLabel!,
                          style: TextStyle(
                            fontFamily: 'Galmuri11',
                            fontSize: 13,
                            color: textColor,
                          ),
                        ),
                      ],
                    ],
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
