import 'package:flutter_test/flutter_test.dart';
import 'package:forge_gambler/logic/customer.dart';
import 'package:forge_gambler/logic/weapon.dart';
import 'package:forge_gambler/ui/weapon_sprites.dart';

void main() {
  group('무기 등급', () {
    test('단계별 등급: +0~3 녹슨, +4~6 문양 강철, +7~9 보석 장식, +10 전설', () {
      final expected = {
        0: WeaponTier.rusty,
        3: WeaponTier.rusty,
        4: WeaponTier.patterned,
        6: WeaponTier.patterned,
        7: WeaponTier.jeweled,
        9: WeaponTier.jeweled,
        10: WeaponTier.legendary,
      };
      expected.forEach((level, tier) {
        expect(WeaponTier.forLevel(level), tier, reason: '+$level');
      });
    });

    test('범위를 벗어나면 가까운 끝 등급', () {
      expect(WeaponTier.forLevel(-1), WeaponTier.rusty);
      expect(WeaponTier.forLevel(12), WeaponTier.legendary);
    });

    test('이름은 등급 + 종류', () {
      expect(weaponDisplayName(WeaponKind.sword, 2), '녹슨 검');
      expect(weaponDisplayName(WeaponKind.axe, 5), '문양 강철 도끼');
      expect(weaponDisplayName(WeaponKind.mace, 8), '보석 장식 철퇴');
      expect(weaponDisplayName(WeaponKind.shield, 10), '전설의 방패');
    });
  });

  group('손님이 들고 오는 무기', () {
    test('다섯 종류가 모두 나오고, 어느 한 종류로 쏠리지 않는다', () {
      final gen = CustomerGenerator(seed: 7);
      final counts = {for (final k in WeaponKind.values) k: 0};
      for (var i = 0; i < 1000; i++) {
        final weapon = gen.next(1).weapon;
        counts[weapon] = counts[weapon]! + 1;
      }
      for (final entry in counts.entries) {
        // 똑같은 확률이면 1000번 중 약 200번. 넉넉하게 120~280이면 통과.
        expect(entry.value, inInclusiveRange(120, 280), reason: '${entry.key}');
      }
    });

    test('주문 카드 이름은 맡긴 무기 종류를 따른다', () {
      const order = Order(
        kind: CustomerKind.villager,
        weapon: WeaponKind.hammer,
        startLevel: 1,
        target: 3,
      );
      expect(order.weaponName, '망치');
    });
  });

  group('픽셀 지도', () {
    test('모든 지도는 줄 길이가 같고 아는 글자만 쓴다', () {
      for (final map in WeaponSprites.allMaps) {
        expect(map, isNotEmpty);
        final width = map.first.length;
        for (final row in map) {
          expect(row.length, width, reason: row);
          expect(
            RegExp(r'^[.EBbRrPGJHh]+$').hasMatch(row),
            isTrue,
            reason: row,
          );
        }
      }
    });

    test('모루 위에 들어가도록 가로 15칸, 세로 26줄을 넘지 않는다', () {
      for (final map in WeaponSprites.allMaps) {
        expect(map.first.length, lessThanOrEqualTo(15));
        expect(map.length, lessThanOrEqualTo(26));
      }
    });

    test('전설(+10)은 아래 등급과 모양 자체가 다르다', () {
      for (final kind in WeaponKind.values) {
        expect(
          WeaponSprites.mapFor(kind, WeaponTier.legendary),
          isNot(WeaponSprites.mapFor(kind, WeaponTier.jeweled)),
          reason: kind.label,
        );
      }
    });

    test('등급마다 지도의 모든 글자에 색이 있다', () {
      for (final kind in WeaponKind.values) {
        for (final tier in WeaponTier.values) {
          final colors = WeaponSprites.colorsFor(kind, tier);
          final used = WeaponSprites.mapFor(kind, tier).join().split('').toSet()
            ..remove('.');
          expect(colors.keys.toSet().containsAll(used), isTrue);
        }
      }
    });
  });
}
