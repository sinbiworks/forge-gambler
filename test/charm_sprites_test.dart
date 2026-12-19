// 부적 40종 그림(10-2단계) 테스트: 지도가 모두 있고, 크기가 맞고, 서로 겹치지 않는지.
//
// 실행 위치: 레포 맨 위 폴더에서 `flutter test test/charm_sprites_test.dart`

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forge_gambler/logic/charm.dart';
import 'package:forge_gambler/ui/charm_badge.dart';
import 'package:forge_gambler/ui/charm_sprites.dart';
import 'package:material_ui/material_ui.dart';

final catalog = CharmCatalog.fromJson(
  jsonDecode(File('assets/data/charms.json').readAsStringSync())
      as Map<String, dynamic>,
);

void main() {
  group('픽셀 지도', () {
    test('charms.json의 40종 모두 지도가 있고, 남는 지도도 없다', () {
      final ids = catalog.charms.map((c) => c.id).toSet();
      expect(ids, hasLength(40));
      for (final id in ids) {
        expect(CharmSprites.mapFor(id), isNotNull, reason: id);
      }
      expect(CharmSprites.maps.keys.toSet(), ids);
    });

    test('지도는 모두 16×16이고, 아는 글자만 쓴다', () {
      for (final entry in CharmSprites.maps.entries) {
        final map = entry.value;
        expect(map, hasLength(CharmSprites.size), reason: entry.key);
        for (final row in map) {
          expect(row.length, CharmSprites.size, reason: '${entry.key}: $row');
          for (final ch in row.split('')) {
            expect(
              ch == '.' || CharmSprites.colors.containsKey(ch),
              isTrue,
              reason: '${entry.key}: 모르는 글자 $ch',
            );
          }
        }
      }
    });

    test('같은 지도를 두 부적이 쓰지 않는다', () {
      final seen = <String, String>{};
      for (final entry in CharmSprites.maps.entries) {
        final key = entry.value.join('\n');
        expect(seen[key], isNull, reason: '${entry.key} = ${seen[key]}');
        seen[key] = entry.key;
      }
    });

    test('그림마다 색은 8가지 이하이고, 40칸 이상을 채운다(작게 봐도 보이게)', () {
      for (final entry in CharmSprites.maps.entries) {
        final cells = entry.value.join().split('').where((c) => c != '.');
        expect(cells.toSet().length, lessThanOrEqualTo(8), reason: entry.key);
        expect(cells.length, greaterThanOrEqualTo(40), reason: entry.key);
      }
    });
  });

  group('부적 칸', () {
    setUp(() => CharmBadge.shimmer = false);
    tearDown(() => CharmBadge.shimmer = true);

    testWidgets('네 등급 모두 그림으로 그리고, 지도가 없는 부적은 글자로 그린다', (tester) async {
      const unknown = Charm(
        id: 'not_drawn_yet',
        name: '새 부적',
        glyph: '새',
        rarity: CharmRarity.rare,
        text: '',
        effects: [],
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Row(
            children: [
              CharmBadge(charm: catalog.byId('charcoal')),
              CharmBadge(charm: catalog.byId('iron_chain')),
              CharmBadge(charm: catalog.byId('red_moon')),
              CharmBadge(charm: catalog.byId('phoenix_ash')),
              const CharmBadge(charm: unknown),
            ],
          ),
        ),
      );
      final sprites = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((w) => w.painter)
          .whereType<CharmSpritePainter>();
      expect(sprites, hasLength(4));
      expect(find.text('새'), findsOneWidget);
      // 쓰지 않던 글자는 그림이 있는 부적에서는 안 보인다.
      expect(find.text('숯'), findsNothing);
      expect(find.bySemanticsLabel('불사조의 재 (전설)'), findsOneWidget);
    });
  });
}
