import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/game.dart';

import '../ui/palette.dart';

/// 타이틀 화면 뒤에서 움직이는 배경: 밤하늘 아래 용광로가 타오르는 대장간.
///
/// 그림 파일 없이 사각형만으로 픽셀아트처럼 그린다.
/// 화면 가로를 [kPixelsAcross]칸으로 나눈 "가상 픽셀" 격자에 맞춰 그려서,
/// 어떤 해상도의 폰에서도 도트가 같은 비율로 보이게 한다.
/// 나중에 진짜 픽셀아트 이미지가 생기면 이 클래스만 바꾸면 된다.
class TitleBackdropGame extends FlameGame {
  TitleBackdropGame();

  @override
  Color backgroundColor() => Palette.nightDeep;

  @override
  Future<void> onLoad() async {
    // 그리는 순서대로 추가한다: 배경 장면 → 그 위에 튀는 불티.
    await add(ForgeScene());
    await add(EmberField());
  }
}

/// 화면 가로를 몇 칸의 가상 픽셀로 나눌지. 작을수록 도트가 커진다.
const double kPixelsAcross = 90;

/// 가상 픽셀 격자 계산을 한곳에 모은 도우미.
///
/// 장면과 불티가 같은 격자를 써야 위치가 어긋나지 않는다.
class PixelGrid {
  PixelGrid(Vector2 screenSize)
    : cell = screenSize.x / kPixelsAcross,
      rows = screenSize.y / (screenSize.x / kPixelsAcross);

  /// 가상 픽셀 한 칸의 실제 화면 크기.
  final double cell;

  /// 화면 세로에 들어가는 가상 픽셀 줄 수.
  final double rows;

  /// 땅이 시작되는 줄. 아래쪽 약 18%를 땅으로 두어 시작 버튼 자리를 만든다.
  double get groundY => (rows * 0.82).floorToDouble();

  /// 용광로 몸통의 왼쪽 끝 칸. 화면 가운데에 놓는다.
  double get furnaceLeft =>
      ((kPixelsAcross - furnaceWidth) / 2).floorToDouble();

  static const double furnaceWidth = 44;
  static const double furnaceHeight = 36;
  static const double chimneyWidth = 14;
  static const double chimneyHeight = 22;

  /// 굴뚝 꼭대기 줄. 불티가 여기서 솟아오른다.
  double get chimneyTop => groundY - furnaceHeight - chimneyHeight;

  /// 굴뚝 가운데 칸.
  double get chimneyCenterX => kPixelsAcross / 2;

  /// 가상 픽셀 좌표의 사각형을 화면에 칠한다.
  /// 경계를 정수 화면 좌표로 맞춰 칸 사이에 실금이 생기지 않게 한다.
  void fill(
    Canvas canvas,
    double x,
    double y,
    double w,
    double h,
    Paint paint,
  ) {
    final left = (x * cell).floorToDouble();
    final top = (y * cell).floorToDouble();
    final right = ((x + w) * cell).ceilToDouble();
    final bottom = ((y + h) * cell).ceilToDouble();
    canvas.drawRect(Rect.fromLTRB(left, top, right, bottom), paint);
  }
}

/// 밤하늘, 별, 달, 용광로, 모루, 땅을 그리는 장면.
class ForgeScene extends Component with HasGameReference<TitleBackdropGame> {
  /// 흐른 시간(초). 별 반짝임과 불꽃 일렁임에 쓴다.
  double _time = 0;

  /// 별 위치는 시드를 고정한 난수로 만들어 켤 때마다 같은 하늘이 나온다.
  final List<_Star> _stars = List.generate(28, (i) {
    final random = math.Random(1000 + i);
    return _Star(
      x: random.nextInt(kPixelsAcross.toInt()).toDouble(),
      // 하늘 위쪽 55% 안에만 뿌린다(비율 값, 그릴 때 줄 수를 곱한다).
      yRatio: random.nextDouble() * 0.55,
      phase: random.nextDouble() * math.pi * 2,
      speed: 0.6 + random.nextDouble() * 1.6,
      big: random.nextInt(6) == 0,
    );
  });

  final Paint _paint = Paint()..isAntiAlias = false;

  @override
  void update(double dt) {
    _time += dt;
  }

  @override
  void render(Canvas canvas) {
    final grid = PixelGrid(game.size);
    _drawSky(canvas, grid);
    _drawStars(canvas, grid);
    _drawMoon(canvas, grid);
    _drawGround(canvas, grid);
    _drawFurnace(canvas, grid);
    _drawAnvil(canvas, grid);
  }

  /// 색 하나로 칠하기 위한 짧은 도우미.
  void _rect(
    Canvas c,
    PixelGrid g,
    double x,
    double y,
    double w,
    double h,
    Color color,
  ) {
    _paint.color = color;
    g.fill(c, x, y, w, h, _paint);
  }

  /// 하늘: 그라데이션 대신 색 띠를 계단처럼 쌓아 픽셀아트 느낌을 낸다.
  void _drawSky(Canvas c, PixelGrid g) {
    final bands = <Color>[
      Palette.nightDeep,
      Palette.night,
      Palette.nightMid,
      Palette.nightLight,
    ];
    // 땅 바로 위까지를 4개의 띠로 나누되, 아래 띠일수록 얇게 한다.
    final skyHeight = g.groundY;
    final cuts = [0.0, 0.42, 0.68, 0.86, 1.0];
    for (var i = 0; i < bands.length; i++) {
      final top = (skyHeight * cuts[i]).floorToDouble();
      final bottom = (skyHeight * cuts[i + 1]).ceilToDouble();
      _rect(c, g, 0, top, kPixelsAcross, bottom - top, bands[i]);
    }
  }

  /// 별: 사인 곡선으로 밝기가 바뀌고, 어두운 순간엔 잠깐 사라진다.
  void _drawStars(Canvas c, PixelGrid g) {
    for (final star in _stars) {
      final glow = math.sin(_time * star.speed + star.phase);
      if (glow < -0.6) continue;
      final y = (star.yRatio * g.groundY).floorToDouble();
      final color = glow > 0.4 ? Palette.text : Palette.textDim;
      _rect(c, g, star.x, y, 1, 1, color);
      if (star.big && glow > 0.7) {
        // 큰 별은 밝을 때 십자 모양으로 빛난다.
        _rect(c, g, star.x - 1, y, 1, 1, Palette.textDim);
        _rect(c, g, star.x + 1, y, 1, 1, Palette.textDim);
        _rect(c, g, star.x, y - 1, 1, 1, Palette.textDim);
        _rect(c, g, star.x, y + 1, 1, 1, Palette.textDim);
      }
    }
  }

  /// 오른쪽 위의 작은 초승달. 줄마다 너비를 정해 둔 도트 그림이다.
  void _drawMoon(Canvas c, PixelGrid g) {
    const left = 70.0;
    const top = 8.0;
    // (시작 칸, 길이) 목록: 바깥 원에서 안쪽을 덜어낸 초승달 모양.
    const rows = <List<double>>[
      [3, 3],
      [1, 4],
      [0, 3],
      [0, 3],
      [0, 3],
      [1, 4],
      [3, 3],
    ];
    for (var i = 0; i < rows.length; i++) {
      _rect(c, g, left + rows[i][0], top + i, rows[i][1], 1, Palette.spark);
    }
  }

  /// 땅: 맨 윗줄은 용광로 불빛을 받아 밝게, 그 아래는 어둡게.
  void _drawGround(Canvas c, PixelGrid g) {
    final y = g.groundY;
    _rect(c, g, 0, y, kPixelsAcross, g.rows - y + 1, Palette.stoneDark);
    _rect(c, g, 0, y, kPixelsAcross, 1, Palette.stone);

    // 용광로 앞바닥에 번지는 불빛. 시간에 따라 넓이가 조금씩 일렁인다.
    final flicker = _flicker();
    final glowHalf = 18 + 4 * flicker;
    _paint.color = Palette.forge.withValues(alpha: 0.22 + 0.08 * flicker);
    g.fill(c, g.chimneyCenterX - glowHalf, y, glowHalf * 2, 3, _paint);
    _paint.color = Palette.forge.withValues(alpha: 0.10);
    g.fill(
      c,
      g.chimneyCenterX - glowHalf - 8,
      y + 3,
      glowHalf * 2 + 16,
      3,
      _paint,
    );
  }

  /// 0~1 사이를 불규칙하게 오가는 값. 사인 두 개를 섞어 불꽃처럼 흔들리게 한다.
  double _flicker() {
    final v = math.sin(_time * 7.3) * 0.6 + math.sin(_time * 12.9 + 1.7) * 0.4;
    return (v + 1) / 2;
  }

  /// 용광로: 벽돌 몸통, 굴뚝, 불이 보이는 아치형 아궁이.
  void _drawFurnace(Canvas c, PixelGrid g) {
    final left = g.furnaceLeft;
    const w = PixelGrid.furnaceWidth;
    const h = PixelGrid.furnaceHeight;
    final top = g.groundY - h;

    // 굴뚝 (몸통보다 먼저 그려 몸통 뒤에 있는 것처럼 보이게 한다)
    final chimneyLeft = g.chimneyCenterX - PixelGrid.chimneyWidth / 2;
    _drawBricks(
      c,
      g,
      chimneyLeft,
      g.chimneyTop,
      PixelGrid.chimneyWidth,
      PixelGrid.chimneyHeight + 1,
    );
    // 굴뚝 테두리 돌
    _rect(
      c,
      g,
      chimneyLeft - 1,
      g.chimneyTop,
      PixelGrid.chimneyWidth + 2,
      2,
      Palette.stoneLight,
    );
    // 굴뚝 입구 안쪽 불빛
    _rect(
      c,
      g,
      chimneyLeft + 2,
      g.chimneyTop,
      PixelGrid.chimneyWidth - 4,
      1,
      Palette.ember,
    );

    // 몸통 벽돌과 윗면 돌판
    _drawBricks(c, g, left, top, w, h);
    _rect(c, g, left - 1, top, w + 2, 2, Palette.stoneLight);

    // 아궁이: 바깥에서 안쪽으로 갈수록 밝아지는 불. 안쪽 크기가 일렁인다.
    final mouthW = 24.0;
    final mouthH = 17.0;
    final mouthLeft = g.chimneyCenterX - mouthW / 2;
    final mouthTop = g.groundY - mouthH - 3;
    _drawArch(
      c,
      g,
      mouthLeft - 1,
      mouthTop - 1,
      mouthW + 2,
      mouthH + 1,
      Palette.stoneDark,
    );
    _drawArch(c, g, mouthLeft, mouthTop, mouthW, mouthH, Palette.emberDark);

    final f = _flicker();
    final layers = <(double inset, Color color)>[
      (2, Palette.ember),
      (4 + f, Palette.forge),
      (6 + f * 1.5, Palette.forgeLight),
      (8 + f * 2, Palette.spark),
    ];
    for (final (inset, color) in layers) {
      final iw = mouthW - inset * 2;
      final ih = mouthH - inset;
      if (iw <= 0 || ih <= 0) continue;
      _drawArch(
        c,
        g,
        (mouthLeft + inset).roundToDouble(),
        (mouthTop + inset).roundToDouble(),
        iw.roundToDouble(),
        ih.roundToDouble(),
        color,
      );
    }

    // 아궁이 아래 문턱 돌
    _rect(
      c,
      g,
      mouthLeft - 2,
      g.groundY - 3,
      mouthW + 4,
      3,
      Palette.stoneLight,
    );
  }

  /// 위쪽 두 모서리를 깎은 사각형 = 픽셀아트식 아치.
  void _drawArch(
    Canvas c,
    PixelGrid g,
    double x,
    double y,
    double w,
    double h,
    Color col,
  ) {
    if (w < 4 || h < 3) {
      _rect(c, g, x, y, w, h, col);
      return;
    }
    _rect(c, g, x + 2, y, w - 4, 1, col);
    _rect(c, g, x + 1, y + 1, w - 2, 1, col);
    _rect(c, g, x, y + 2, w, h - 2, col);
  }

  /// 엇갈려 쌓은 벽돌 무늬. 줄마다 반 칸씩 밀어서 쌓는다.
  void _drawBricks(
    Canvas c,
    PixelGrid g,
    double x,
    double y,
    double w,
    double h,
  ) {
    _rect(c, g, x, y, w, h, Palette.stoneDark); // 벽돌 사이 줄눈 색
    const brickW = 8.0;
    const brickH = 4.0;
    var row = 0;
    for (var by = y; by < y + h; by += brickH, row++) {
      final offset = row.isEven ? 0.0 : -brickW / 2;
      for (var bx = x + offset; bx < x + w; bx += brickW) {
        final left = math.max(bx, x);
        final right = math.min(bx + brickW - 1, x + w);
        final bottom = math.min(by + brickH - 1, y + h);
        if (right <= left || bottom <= by) continue;
        // 벽돌마다 밝기를 살짝 다르게 해서 단조롭지 않게 한다.
        final shade = ((bx * 7 + by * 13).abs() % 3 == 0)
            ? Palette.stoneLight
            : Palette.stone;
        _rect(c, g, left, by, right - left, bottom - by, shade);
      }
    }
  }

  /// 용광로 왼쪽 앞에 놓인 모루. 불 쪽(오른쪽) 가장자리에 불빛을 받는다.
  void _drawAnvil(Canvas c, PixelGrid g) {
    final base = g.groundY;
    const x = 6.0;
    // 받침
    _rect(c, g, x + 3, base - 3, 12, 3, Palette.iron);
    // 허리
    _rect(c, g, x + 6, base - 7, 6, 4, Palette.iron);
    // 윗판과 뿔(왼쪽으로 뾰족)
    _rect(c, g, x + 2, base - 10, 16, 3, Palette.iron);
    _rect(c, g, x - 1, base - 10, 3, 2, Palette.iron);
    _rect(c, g, x - 3, base - 10, 2, 1, Palette.iron);
    // 윗면 반사광과 불빛 받는 오른쪽 모서리
    _rect(c, g, x + 2, base - 10, 16, 1, Palette.ironLight);
    final rim = Palette.forge.withValues(alpha: 0.55 + 0.3 * _flicker());
    _rect(c, g, x + 17, base - 10, 1, 3, rim);
    _rect(c, g, x + 11, base - 7, 1, 4, rim);
    _rect(c, g, x + 14, base - 3, 1, 3, rim);
  }
}

/// 별 하나의 정보.
class _Star {
  const _Star({
    required this.x,
    required this.yRatio,
    required this.phase,
    required this.speed,
    required this.big,
  });

  final double x;
  final double yRatio;
  final double phase;
  final double speed;
  final bool big;
}

/// 굴뚝에서 솟아올라 바람에 흔들리며 식어 가는 불티들.
///
/// Flame의 파티클 대신 직접 만든 이유: 불티를 가상 픽셀 격자에 딱 맞춰
/// 사각형 한 칸으로 그려야 픽셀아트 느낌이 살기 때문이다.
class EmberField extends Component with HasGameReference<TitleBackdropGame> {
  EmberField({int seed = 42}) : _random = math.Random(seed);

  final math.Random _random;
  final List<_Ember> _embers = [];
  final Paint _paint = Paint()..isAntiAlias = false;

  /// 다음 불티를 내보낼 때까지 남은 시간(초).
  double _spawnTimer = 0;

  /// 동시에 떠 있을 수 있는 최대 불티 수. 저사양 폰을 생각해 제한한다.
  static const int maxEmbers = 60;

  @override
  void update(double dt) {
    final grid = PixelGrid(game.size);

    _spawnTimer -= dt;
    while (_spawnTimer <= 0 && _embers.length < maxEmbers) {
      _spawnTimer += 0.06 + _random.nextDouble() * 0.1;
      _embers.add(
        _Ember(
          // 굴뚝 입구 폭 안에서 무작위로 출발
          x: grid.chimneyCenterX + (_random.nextDouble() - 0.5) * 8,
          y: grid.chimneyTop,
          vy: -(14 + _random.nextDouble() * 16),
          drift: _random.nextDouble() * math.pi * 2,
          life: 1.6 + _random.nextDouble() * 2.0,
          big: _random.nextInt(5) == 0,
        ),
      );
    }
    if (_spawnTimer < 0) _spawnTimer = 0;

    for (final e in _embers) {
      e.age += dt;
      e.y += e.vy * dt;
      // 좌우로 살랑살랑, 위로 갈수록 조금씩 오른쪽 바람을 탄다.
      e.x += (math.sin(e.age * 3 + e.drift) * 6 + 3) * dt;
    }
    _embers.removeWhere((e) => e.age >= e.life || e.y < -2);
  }

  @override
  void render(Canvas canvas) {
    final grid = PixelGrid(game.size);
    for (final e in _embers) {
      final t = e.age / e.life; // 0(갓 나옴) → 1(다 식음)
      final color = t < 0.25
          ? Palette.spark
          : t < 0.55
          ? Palette.forgeLight
          : t < 0.8
          ? Palette.forge
          : Palette.ember;
      _paint.color = color;
      final size = (e.big && t < 0.5) ? 2.0 : 1.0;
      grid.fill(
        canvas,
        e.x.floorToDouble(),
        e.y.floorToDouble(),
        size,
        size,
        _paint,
      );
    }
  }
}

/// 불티 하나의 상태.
class _Ember {
  _Ember({
    required this.x,
    required this.y,
    required this.vy,
    required this.drift,
    required this.life,
    required this.big,
  });

  double x;
  double y;
  final double vy;
  final double drift;
  final double life;
  final bool big;
  double age = 0;
}
