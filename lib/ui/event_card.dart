// 아침 사건 카드 그림과 카드 화면(20단계).
//
// 그림은 모두 코드로 그린다(저작권 걱정 없음). 12×12 칸 픽셀 지도를 글자로 적어 두고,
// 글자마다 색을 정해 네모를 칠한다. 부적 그림(charm_sprites.dart)과 같은 방식이다.

import 'package:material_ui/material_ui.dart';

import '../logic/day_event.dart';
import 'palette.dart';
import 'pixel_button.dart';

/// 픽셀 지도 글자 → 색. '.'은 비워 둔다.
const Map<String, Color> _ink = {
  'K': Palette.iron,
  'S': Palette.stoneLight,
  'C': Palette.keep,
  'T': Palette.textDim,
  'W': Palette.text,
  'Y': Palette.glowGold,
  'L': Palette.forgeLight,
  'O': Palette.forge,
  'R': Palette.ember,
  'D': Palette.emberDark,
  'B': Palette.glowBlue,
  'G': Palette.success,
  'P': Palette.glowPurple,
  'H': Palette.heart,
};

/// 사건 그림 이름 → 12×12 픽셀 지도. 모르는 이름이면 [_fallbackIcon](해).
const Map<String, List<String>> eventIcons = {
  // 조용한 아침: 해
  'sun': [
    '....Y..Y....',
    '.Y...YY...Y.',
    '.....YY.....',
    '...YYYYYY...',
    '..YYLLLLYY..',
    'YYYLLLLLLYYY',
    '..YLLLLLLY..',
    '..YYLLLLYY..',
    '...YYYYYY...',
    '.....YY.....',
    '.Y...YY...Y.',
    '....Y..Y....',
  ],
  // 좋은 숯: 불씨가 박힌 숯 더미
  'coal': [
    '............',
    '............',
    '.....L......',
    '....KK......',
    '...KKKK.KK..',
    '..KKOKKKKKK.',
    '..KKKKKOKKK.',
    '.KKOKKKKKKKK',
    '.KKKKKKOKKKK',
    'KKKKKOKKKKKK',
    'SSSSSSSSSSSS',
    '............',
  ],
  // 견습생의 손: 풀무와 불꽃
  'apprentice': [
    '............',
    '...DDDDDD...',
    '..DRRRRRRD..',
    '.DRRWRRRRRD.',
    '.DRRRRRRRRD.',
    '.DRRRRRRRRD.',
    '..DRRRRRRD..',
    '...DDDDDD...',
    '.....SS.....',
    '.....SS..L..',
    '.....SS.LOL.',
    '....SSSS.O..',
  ],
  // 장터 날: 줄무늬 천막과 금화
  'market': [
    '.....YY.....',
    '....RWRW....',
    '...RWRWRW...',
    '..RWRWRWRW..',
    '.RWRWRWRWRW.',
    'RRRRRRRRRRRR',
    '.S........S.',
    '.S..OOOO..S.',
    '.S..OYYO..S.',
    '.S..OOOO..S.',
    '.S........S.',
    'SSSSSSSSSSSS',
  ],
  // 마을 축제: 줄에 단 깃발과 꽃가루
  'festival': [
    'S..........S',
    '.SS......SS.',
    '...SSSSSS...',
    '.H..Y..B..G.',
    '.HH.YY.BB.GG',
    '.H..Y..B..G.',
    '............',
    '..P.....Y...',
    '.....L......',
    '...Y....P...',
    '.L.......L..',
    '............',
  ],
  // 대장간 화재: 큰 불길
  'fire': [
    '.....O......',
    '....OO......',
    '....OLO..O..',
    '...OLLO.OO..',
    '..OOLYLOOLO.',
    '..OLYYYLOLO.',
    '.OOLYYYYLLO.',
    '.OLYYWWYYLO.',
    '.OLYWWWWYLO.',
    '..OLYYYYLO..',
    '...OOOOOO...',
    '..DDDDDDDD..',
  ],
  // 장맛비: 구름과 빗줄기
  'rain': [
    '....TTTT....',
    '..TTWWWWTT..',
    '.TWWWWWWWWT.',
    'TWWWWWWWWWWT',
    'TTTTTTTTTTTT',
    '............',
    '.B...B...B..',
    '.B...B...B..',
    '...B...B...B',
    '...B...B...B',
    '.B...B...B..',
    '............',
  ],
  // 깐깐한 감독관: 돋보기
  'inspector': [
    '...SSSSS....',
    '..S.....S...',
    '.S.BBBBB.S..',
    '.S.BW..B.S..',
    '.S.B...B.S..',
    '.S.BBBBB.S..',
    '..S.....S...',
    '...SSSSSD...',
    '........DD..',
    '.........DD.',
    '..........DD',
    '............',
  ],
  // 세금 징수관: 쌓인 금화
  'tax': [
    '............',
    '...YYYYYY...',
    '..YDDDDDDY..',
    '..YYYYYYYY..',
    '...YYYYYY...',
    '..YDDDDDDY..',
    '..YYYYYYYY..',
    '...YYYYYY...',
    '..YDDDDDDY..',
    '..YYYYYYYY..',
    '...YYYYYY...',
    '............',
  ],
  // 좀도둑 소문: 끈으로 묶은 돈자루
  'thief': [
    '.....KK.....',
    '....K..K....',
    '.....KK.....',
    '...SSSSSS...',
    '..SSSSSSSS..',
    '.SSSSYYSSSS.',
    '.SSSYSSSSSS.',
    '.SSSSYYSSSS.',
    '.SSSSSSYSSS.',
    '.SSSSYYSSSS.',
    '..SSSSSSSS..',
    '...SSSSSS...',
  ],
  // 행운의 별
  'star': [
    '.....YY.....',
    '.....YY.....',
    '....YLLY....',
    'YYYYLWWLYYYY',
    '.YYLWWWWLYY.',
    '..YYLWWLYY..',
    '...YLLLLY...',
    '..YYL..LYY..',
    '..YY....YY..',
    '.YY......YY.',
    '.Y........Y.',
    '............',
  ],
};

const String _fallbackIcon = 'sun';

/// 픽셀 지도 [name]을 칸마다 네모로 칠한다.
class EventIconPainter extends CustomPainter {
  const EventIconPainter(this.name);

  final String name;

  @override
  void paint(Canvas canvas, Size size) {
    final map = eventIcons[name] ?? eventIcons[_fallbackIcon]!;
    final cell = size.shortestSide / map.length;
    final paint = Paint()..isAntiAlias = false;
    for (var y = 0; y < map.length; y++) {
      final row = map[y];
      for (var x = 0; x < row.length; x++) {
        final color = _ink[row[x]];
        if (color == null) continue;
        paint.color = color;
        canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell, cell), paint);
      }
    }
  }

  @override
  bool shouldRepaint(EventIconPainter old) => old.name != name;
}

/// 사건 느낌별 카드 테두리 색.
Color toneColor(EventTone tone) => switch (tone) {
  EventTone.good => Palette.success,
  EventTone.bad => Palette.destroy,
  EventTone.choice => Palette.glowGold,
  EventTone.calm => Palette.stoneLight,
};

/// 아침 사건 카드 한 장: 그림, 이름, 설명, 그리고 버튼.
///
/// 고르는 사건이면 선택지마다 버튼이 하나씩 있고([onChoose]), 고를 수 없는 선택지는
/// 까닭([optionBlock])을 함께 쓰고 눌리지 않는다. 고르지 않는 사건은 [영업 시작] 하나다.
class EventCard extends StatelessWidget {
  const EventCard({
    super.key,
    required this.event,
    required this.dayLabel,
    required this.onClose,
    required this.onChoose,
    required this.optionBlock,
    this.chosen,
  });

  final DayEvent event;
  final String dayLabel;

  /// [영업 시작](고르지 않는 사건, 또는 이미 고른 뒤 다시 본 카드).
  final VoidCallback onClose;

  /// [index]번 선택지를 누르면.
  final void Function(int index) onChoose;

  /// [index]번 선택지를 고를 수 없는 까닭. 고를 수 있으면 null.
  final String? Function(int index) optionBlock;

  /// 이미 고른 선택지(다시 펼쳐 본 카드). 그러면 선택지 대신 고른 것을 보여 준다.
  final DayEventOption? chosen;

  @override
  Widget build(BuildContext context) {
    final color = toneColor(event.tone);
    final choosing = event.hasChoice && chosen == null;
    return Container(
      key: const ValueKey('event-card'),
      width: 300,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Palette.night,
        border: Border.all(color: color, width: 3),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$dayLabel 아침',
            style: const TextStyle(fontSize: 13, color: Palette.textDim),
          ),
          const SizedBox(height: 8),
          // 그림 칸: 어두운 바탕 위에 픽셀 그림
          Container(
            width: 96,
            height: 96,
            padding: const EdgeInsets.all(12),
            color: Palette.nightDeep,
            child: CustomPaint(painter: EventIconPainter(event.icon)),
          ),
          const SizedBox(height: 10),
          Text(
            event.name,
            key: const ValueKey('event-name'),
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: color == Palette.stoneLight ? Palette.text : color,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            event.text,
            key: const ValueKey('event-text'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, color: Palette.text),
          ),
          const SizedBox(height: 14),
          if (choosing)
            for (var i = 0; i < event.options.length; i++)
              _option(i, event.options[i])
          else ...[
            if (chosen != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  '고른 것: ${chosen!.label} · ${chosen!.text}',
                  key: const ValueKey('event-chosen'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13, color: Palette.glowGold),
                ),
              ),
            PixelButton(
              key: const ValueKey('event-close'),
              label: '영업 시작',
              width: 200,
              height: 52,
              fontSize: 20,
              onPressed: onClose,
            ),
          ],
        ],
      ),
    );
  }

  Widget _option(int i, DayEventOption o) {
    final block = optionBlock(i);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: PixelButton(
        key: ValueKey('event-option-$i'),
        label: o.label,
        subLabel: block ?? o.text,
        enabled: block == null,
        width: 240,
        height: 60,
        fontSize: 18,
        onPressed: () => onChoose(i),
      ),
    );
  }
}
