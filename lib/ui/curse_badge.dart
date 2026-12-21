import 'package:material_ui/material_ui.dart';

import '../logic/charm.dart';
import 'palette.dart';

// 하드 모드 제약(17단계)을 그리는 작은 표시들. 그림 파일 없이 코드로 그린다.
//
// - [CurseMark]: 검붉은 네모 안에 한 글자. 무게가 무거울수록 테두리가 굵어진다.
// - [CurseStrip]: 받은 제약을 한 줄로 늘어놓고, 길게 누르면 내용을 띄운다
//   (영업 화면 하트 줄 옆, 상점 위쪽에서 쓴다).

/// 제약 무게별 테두리 색. 가벼움은 주황, 아주 무거움은 붉은빛으로 갈수록 진해진다.
Color colorForCurseWeight(CurseWeight weight) => switch (weight) {
  CurseWeight.light => Palette.down,
  CurseWeight.medium => Palette.forge,
  CurseWeight.heavy => Palette.ember,
  CurseWeight.severe => Palette.destroy,
};

/// 제약 하나를 나타내는 작은 네모 표시.
class CurseMark extends StatelessWidget {
  const CurseMark({super.key, required this.curse, this.size = 18});

  final Curse curse;
  final double size;

  @override
  Widget build(BuildContext context) {
    final rim = colorForCurseWeight(curse.weight);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Palette.stoneDark,
        // 무게가 무거울수록 테두리가 굵다(1~2.5픽셀).
        border: Border.all(color: rim, width: 1 + curse.weight.index * 0.5),
      ),
      child: Text(
        curse.glyph,
        style: TextStyle(
          fontSize: size * 0.55,
          height: 1,
          color: rim,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// 받은 제약을 한 줄로 그린다. 길게(또는 짧게) 누르면 전체 목록과 내용을 보여 준다.
/// 제약이 없으면 아무것도 그리지 않는다.
class CurseStrip extends StatelessWidget {
  const CurseStrip({super.key, required this.curses, this.size = 16});

  final List<Curse> curses;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (curses.isEmpty) return const SizedBox.shrink();
    return GestureDetector(
      key: const ValueKey('curse-strip'),
      onLongPress: () => showCurseList(context, curses),
      onTap: () => showCurseList(context, curses),
      child: Wrap(
        spacing: 2,
        runSpacing: 2,
        children: [for (final c in curses) CurseMark(curse: c, size: size)],
      ),
    );
  }
}

/// 받은 제약 목록 창.
Future<void> showCurseList(BuildContext context, List<Curse> curses) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      key: const ValueKey('curse-list'),
      backgroundColor: Palette.night,
      shape: const RoundedRectangleBorder(),
      title: Text(
        '받은 제약 ${curses.length}개',
        style: const TextStyle(color: Palette.text, fontSize: 18),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final c in curses)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    CurseMark(curse: c, size: 26),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${c.name} · ${c.weight.label}\n${c.text}',
                        style: const TextStyle(
                          color: Palette.text,
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 6),
            const Text(
              '제약은 판이 끝날 때까지 남아요. 부적을 팔아도 사라지지 않아요.',
              style: TextStyle(color: Palette.textDim, fontSize: 12),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('닫기', style: TextStyle(color: Palette.text)),
        ),
      ],
    ),
  );
}
