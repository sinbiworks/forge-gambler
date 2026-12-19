import 'package:material_ui/material_ui.dart';

import '../logic/customer.dart';
import 'palette.dart';

/// 손님 얼굴을 코드로 그린다(외부 그림 파일 없음, 저작권 걱정 없음).
///
/// 검 그림과 같은 "픽셀 지도" 방식: 글자 하나가 픽셀 하나이고, 글자마다 색이 정해져 있다.
/// 손님 종류마다 얼굴 지도가 하나씩 있다(12칸 × 12줄).
class CustomerPortraitPainter extends CustomPainter {
  CustomerPortraitPainter(this.kind);

  final CustomerKind kind;

  // 공통 글자: S 피부, s 피부 그림자, E 눈, M 입, O 외곽선
  // 동네 주민: 머릿수건(R)과 갈색 머리(h), 앞치마 끈(W)
  static const List<String> _villager = [
    '....RRRR....',
    '..RRRRRRRR..',
    '.RRRRRRRRRR.',
    '.hhSSSSSShh.',
    '.hSSSSSSSSh.',
    '.SSESSSSESS.',
    '.SSSSSSSSSS.',
    '.sSSSMMSSSs.',
    '..sSSSSSSs..',
    '...ssssss...',
    '..WWwwwwWW..',
    '.WWwwwwwwWW.',
  ];

  // 모험가: 초록 두건(G, g)과 갈색 가죽 옷깃(L)
  static const List<String> _adventurer = [
    '...GGGGGG...',
    '..GGGGGGGG..',
    '.GGgGGGGgGG.',
    '.GgSSSSSSgG.',
    '.GSSSSSSSSG.',
    '.GSESSSSESG.',
    '.GSSSSSSSSG.',
    '.GsSSMMSSsG.',
    '..gsSSSSsg..',
    '...ssssss...',
    '..LLLLLLLL..',
    '.LLLLllLLLL.',
  ];

  // 기사: 쇠 투구(I, i)와 투구 틈(K), 붉은 깃털(F), 갑옷 어깨(A)
  static const List<String> _knight = [
    '.....FF.....',
    '....FFF.....',
    '...IIIIII...',
    '..IIIIIIII..',
    '.IIiiiiiiII.',
    '.IKKKKKKKKI.',
    '.IIEIIIIEII.',
    '.IiiiiiiiiI.',
    '.IIiIiiIiII.',
    '..IIIIIIII..',
    '.AAAAAAAAAA.',
    'AAaaAAAAaaAA',
  ];

  // 왕실 사자: 금관(C, c)과 붉은 보석(J), 흰 머리·수염(B), 보랏빛 망토(P, p)에 금 깃
  static const List<String> _royal = [
    '..C..CC..C..',
    '..CCCCCCCC..',
    '..CcCJJCcC..',
    '.BBSSSSSSBB.',
    '.BSSSSSSSSB.',
    '.SSESSSSESS.',
    '.SSSSSSSSSS.',
    '.sSSSMMSSSs.',
    '..BBSSSSBB..',
    '...BBBBBB...',
    '.PPPCCCCPPP.',
    'PPpPPPPPPpPP',
  ];

  static const Map<String, Color> _colors = {
    'S': Color(0xFFF2C39A),
    's': Color(0xFFC98E63),
    'E': Palette.nightDeep,
    'M': Color(0xFF8A3A2A),
    'R': Color(0xFFD4483B),
    'h': Color(0xFF6B3A1E),
    'W': Color(0xFFE8E0C8),
    'w': Color(0xFFB9AE8E),
    'G': Color(0xFF3F8F4A),
    'g': Color(0xFF2A6534),
    'L': Color(0xFF8A5A2B),
    'l': Color(0xFF6B4320),
    'I': Color(0xFFB8BED0),
    'i': Color(0xFF7D8398),
    'K': Palette.nightDeep,
    'F': Color(0xFFE5484D),
    'A': Color(0xFF9AA2B8),
    'a': Color(0xFF6A7088),
    'C': Color(0xFFF2C14E),
    'c': Color(0xFFB8862B),
    'J': Color(0xFFD6334A),
    'B': Color(0xFFE9E4D8),
    'P': Color(0xFF7A3FA0),
    'p': Color(0xFF55286F),
  };

  List<String> get _map => switch (kind) {
    CustomerKind.villager => _villager,
    CustomerKind.adventurer => _adventurer,
    CustomerKind.knight => _knight,
    CustomerKind.royal => _royal,
  };

  @override
  void paint(Canvas canvas, Size size) {
    final map = _map;
    final px = (size.shortestSide / map.length).floorToDouble().clamp(
      1.0,
      20.0,
    );
    final left = (size.width - px * map.first.length) / 2;
    final top = (size.height - px * map.length) / 2;
    final paint = Paint();
    for (var y = 0; y < map.length; y++) {
      final row = map[y];
      for (var x = 0; x < row.length; x++) {
        final color = _colors[row[x]];
        if (color == null) continue;
        paint.color = color;
        canvas.drawRect(
          Rect.fromLTWH(left + x * px, top + y * px, px + 0.5, px + 0.5),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(CustomerPortraitPainter old) => old.kind != kind;
}

/// 손님 얼굴 네모 칸. [kind]가 null이면 빈 자리(물음표).
class CustomerPortrait extends StatelessWidget {
  const CustomerPortrait({super.key, required this.kind, this.size = 48});

  final CustomerKind? kind;
  final double size;

  @override
  Widget build(BuildContext context) {
    final k = kind;
    return Container(
      width: size,
      height: size,
      color: Palette.stone,
      alignment: Alignment.center,
      child: k == null
          ? const Text(
              '?',
              style: TextStyle(fontSize: 22, color: Palette.textDim),
            )
          : CustomPaint(
              painter: CustomerPortraitPainter(k),
              size: Size.square(size),
            ),
    );
  }
}
