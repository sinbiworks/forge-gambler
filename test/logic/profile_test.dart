// 명성 상점·해금과 치장 테스트(16단계). 화면 없이 규칙만 확인한다.
//
// 기획안: 판이 끝나면 점수와 번 골드의 10%가 명성으로 바뀌고, 명성으로 영구 강화,
// 해금, 치장을 산다. 확률을 직접 올리는 영구 강화는 합쳐서 +3%p까지.
//
// 실행 위치: 레포 맨 위 폴더에서 `flutter test test/logic/profile_test.dart`

import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:forge_gambler/logic/charm.dart';
import 'package:forge_gambler/logic/customer.dart';
import 'package:forge_gambler/logic/enhance_engine.dart';
import 'package:forge_gambler/logic/forge_session.dart';
import 'package:forge_gambler/logic/run_state.dart';
import 'package:forge_gambler/meta/cosmetics.dart';
import 'package:forge_gambler/meta/profile.dart';
import 'package:forge_gambler/meta/upgrades.dart';

import 'reputation_test.dart' show FixedRandom, catalog, table;

/// 명성 [fame]을 가진 프로필.
Profile richProfile([int fame = 5000]) => Profile()..fame = fame;

/// 영업 상태 하나(+0 → 목표 +1 동네 주민 손님만 오고, 굴림 0은 늘 성공).
ForgeSession easySession({int slots = 5}) => ForgeSession(
  EnhanceEngine(table, random: FixedRandom([0])),
  charms: CharmLoadout(slots: slots),
  customers: ScriptedCustomers([
    const Order(kind: CustomerKind.villager, startLevel: 0, target: 1),
  ]),
);

void main() {
  group('명성 얻기', () {
    test('번 골드(보수 - 망치 비용) 10% + 최고 납품 ×3 + 남은 하트 ×5', () {
      final s = easySession()..startDay(1);
      s.acceptOffer();
      s.hammer();
      s.deliver(); // 보수 30을 받는다
      final run = RunState(session: s);
      final award = FameRules.award(run, success: true);
      expect(award.fromGold, 2); // 보수 30 - 망치 비용 2 = 28의 10%
      expect(award.fromLevel, 3); // +1 × 3
      expect(award.fromHearts, 15); // 하트 3 × 5
      expect(award.clearBonus, 0); // 클리어 판은 왕실 보수 400이 이미 번 골드에 든다
      expect(award.total, 20);
    });

    test('판이 끝나면 명성이 쌓이고 판 수를 센다', () {
      final p = Profile();
      final run = RunState(session: easySession()..startDay(1));
      final a = p.finishRun(run, success: true);
      expect(p.fame, a.total);
      expect(p.totalFame, a.total);
      expect(p.runsFinished, 1);
      expect(p.runsCleared, 1);
      p.finishRun(run, success: false);
      expect(p.runsFinished, 2);
      expect(p.runsCleared, 1);
    });
  });

  group('영구 강화', () {
    test('값은 기획안 표 그대로, 끝까지 올리면 더 못 산다', () {
      expect(Upgrade.vault.costs, [50, 100, 200]);
      expect(Upgrade.shelf.costs, [150, 400]);
      expect(Upgrade.merchantFriend.costs, [120]);
      expect(Upgrade.trustedSign.costs, [300]);
      expect(Upgrade.trainedHand.costs, [100, 250, 500]);
      expect(Upgrade.starterPick.costs, [200]);
      final p = richProfile(400);
      expect(p.buyUpgrade(Upgrade.vault), BuyResult.ok);
      expect(p.buyUpgrade(Upgrade.vault), BuyResult.ok);
      expect(p.fame, 250);
      expect(p.buyUpgrade(Upgrade.vault), BuyResult.ok);
      expect(p.buyUpgrade(Upgrade.vault), BuyResult.maxed);
      expect(p.fame, 50);
      expect(p.buyUpgrade(Upgrade.trustedSign), BuyResult.notEnoughFame);
      expect(p.upgradeLevel(Upgrade.vault), 3);
    });

    test('판에 적용: 시작 골드 +20씩, 칸 +1씩, 하트 +1, 성공 +1%p씩(최대 3)', () {
      final p = richProfile();
      for (final u in Upgrade.values) {
        while (p.buyUpgrade(u) == BuyResult.ok) {}
      }
      final perks = p.perksFor(catalog);
      expect(perks.startGoldBonus, 60);
      expect(perks.extraSlots, 2);
      expect(perks.extraHearts, 1);
      expect(perks.successBonus, 3);
      expect(perks.freeRefresh, isTrue);
      expect(p.canPickStarter, isTrue);
    });

    test('믿음직한 간판: 하트 4개로 시작하고, 왕실 주문 +1도 4개까지', () {
      final run = RunState(perks: const RunPerks(extraHearts: 1));
      expect(run.maxReputation, 4);
      expect(run.reputation, 4);
      final s = easySession()..startDay(1);
      run.session = s;
      expect(s.maxReputation, 4);
      expect(s.reputation, 4);
      expect(s.changeReputation(5), 0); // 4개를 넘지 않는다
      expect(s.changeReputation(-1), -1);
      expect(s.changeReputation(5), 1);
    });

    test('손에 익은 망치: 다음 시도 성공 확률이 그만큼 오른다', () {
      ForgeSession at4() => ForgeSession(
        EnhanceEngine(table, random: FixedRandom([0])),
        customers: ScriptedCustomers([
          const Order(kind: CustomerKind.adventurer, startLevel: 4, target: 6),
        ]),
      )..startDay(1);
      final plain = at4()..acceptOffer();
      final trained = at4();
      RunState(perks: const RunPerks(successBonus: 3)).session = trained;
      trained.acceptOffer();
      final base = table.stepAt(4).odds.success; // +4 → +5 기본 65%
      expect(plain.nextOdds!.success, base);
      expect(trained.nextOdds!.success, base + 3);
    });

    test('영구 강화는 판 저장에 같이 들어가, 이어 해도 그대로다', () {
      final run = RunState(
        perks: const RunPerks(
          extraHearts: 1,
          extraSlots: 1,
          successBonus: 2,
          startGoldBonus: 40,
          unlockedCharmIds: {'iron_hammer'},
        ),
      )..charmCatalog = catalog;
      run.session = easySession(slots: catalog.slots + 1)..startDay(1);
      final json =
          jsonDecode(jsonEncode(RunSave.encode(run))) as Map<String, Object?>;
      final back = RunSave.decode(json, table: table, catalog: catalog)!;
      expect(back.perks.extraHearts, 1);
      expect(back.maxReputation, 4);
      expect(back.reputation, 4);
      expect(back.session!.successBonus, 2);
      expect(back.session!.charms.slots, catalog.slots + 1);
      expect(back.perks.unlockedCharmIds, {'iron_hammer'});
    });
  });

  group('부적 해금', () {
    final locked = catalog.charms.where((c) => !c.startsUnlocked).toList();

    test('처음엔 15종만 열리고, 새 25종은 등급별 명성으로 연다', () {
      expect(catalog.startingUnlocked, hasLength(15));
      expect(locked, hasLength(25));
      expect(Profile.unlockCost(CharmRarity.common), 20);
      expect(Profile.unlockCost(CharmRarity.rare), 40);
      expect(Profile.unlockCost(CharmRarity.epic), 60);
      expect(Profile.unlockCost(CharmRarity.legendary), 90);
    });

    test('해금하면 다음 판 상점에 나온다', () {
      final p = richProfile(100);
      final c = locked.firstWhere((c) => c.rarity == CharmRarity.legendary);
      expect(p.unlockCharm(c), BuyResult.ok);
      expect(p.fame, 10);
      expect(p.unlockCharm(c), BuyResult.alreadyOwned);
      final run = RunState(perks: p.perksFor(catalog))..charmCatalog = catalog;
      final shopIds = run.shop!.unlocked.map((c) => c.id).toSet();
      expect(shopIds, contains(c.id));
      expect(shopIds, hasLength(16));
      // 해금하지 않은 판(영구 강화 없음)은 처음 15종만.
      final plain = RunState()..charmCatalog = catalog;
      expect(plain.shop!.unlocked, hasLength(15));
    });

    test('처음 열린 부적은 해금할 것이 없다', () {
      final p = richProfile(100);
      expect(
        p.unlockCharm(catalog.startingUnlocked.first),
        BuyResult.alreadyOwned,
      );
      expect(p.fame, 100);
    });

    test('시작 부적 고르기: 해금한 일반 부적 중 3장', () {
      final p = Profile();
      final picks = p.starterChoices(catalog, Random(1));
      expect(picks, hasLength(3));
      for (final c in picks) {
        expect(c.rarity, CharmRarity.common);
        expect(c.startsUnlocked, isTrue);
      }
      expect(picks.map((c) => c.id).toSet(), hasLength(3));
    });
  });

  group('치장', () {
    test('상점 19종(망치 4, 모루 3, 무기 외형 5, 간판 2+하드 전용 1, 벽 장식 4)', () {
      int count(CosmeticKind k) => Cosmetics.all
          .where(
            (c) =>
                c.kind == k &&
                (c.forSale || c.source == CosmeticSource.hardClear),
          )
          .length;
      expect(count(CosmeticKind.hammer), 4);
      expect(count(CosmeticKind.anvil), 3);
      expect(count(CosmeticKind.weaponSkin), 5);
      expect(count(CosmeticKind.sign), 3);
      expect(count(CosmeticKind.wall), 4);
      // 무기 외형은 다섯 무기에 하나씩
      expect(
        Cosmetics.ofKind(CosmeticKind.weaponSkin).map((c) => c.weapon).toSet(),
        hasLength(5),
      );
      // id는 겹치지 않는다
      expect(
        Cosmetics.all.map((c) => c.id).toSet(),
        hasLength(Cosmetics.all.length),
      );
    });

    test('가격은 기획안 범위 안, 뽑기 없이 정해진 값', () {
      final ranges = {
        CosmeticKind.hammer: (80, 250),
        CosmeticKind.anvil: (100, 250),
        CosmeticKind.weaponSkin: (150, 300),
        CosmeticKind.sign: (100, 200),
        CosmeticKind.wall: (60, 150),
      };
      for (final c in Cosmetics.forSale) {
        final (lo, hi) = ranges[c.kind]!;
        expect(c.price, inInclusiveRange(lo, hi), reason: c.name);
      }
    });

    test('사고 입히기, 무기 외형과 벽 장식은 다시 누르면 벗는다', () {
      final p = richProfile(1000);
      final hammer = Cosmetics.byId('hammer_silver')!;
      expect(p.isEquipped(hammer), isFalse);
      expect(p.toggleEquip(hammer), isFalse); // 안 가진 것은 못 입힌다
      expect(p.buyCosmetic(hammer), BuyResult.ok);
      expect(p.fame, 1000 - hammer.price);
      expect(p.buyCosmetic(hammer), BuyResult.alreadyOwned);
      expect(p.equippedId(CosmeticKind.hammer), 'hammer_basic'); // 아직 기본
      p.toggleEquip(hammer);
      expect(p.equippedId(CosmeticKind.hammer), 'hammer_silver');

      final wall = Cosmetics.byId('wall_crest')!;
      expect(p.equipped(CosmeticKind.wall), isNull); // 벽 장식 기본은 없음
      p.buyCosmetic(wall);
      p.toggleEquip(wall);
      expect(p.equipped(CosmeticKind.wall), wall);
      p.toggleEquip(wall);
      expect(p.equipped(CosmeticKind.wall), isNull);

      final skin = Cosmetics.byId('skin_sword_frost')!;
      p.buyCosmetic(skin);
      p.toggleEquip(skin);
      expect(p.equippedSkins, {'skin_sword_frost'});
      p.toggleEquip(skin);
      expect(p.equippedSkins, isEmpty);
    });

    test('하드 전용 간판·무한 모드 보상은 상점에서 팔지 않는다(조건으로만 얻음)', () {
      final p = richProfile();
      final hard = Cosmetics.byId('sign_hard')!;
      expect(p.buyCosmetic(hard), BuyResult.notForSale);
      expect(p.grantCosmetic(hard), isTrue);
      expect(p.owns(hard), isTrue);
      expect(p.grantCosmetic(hard), isFalse);
      expect(
        p.buyCosmetic(Cosmetics.byId('hammer_star')!),
        BuyResult.notForSale,
      );
    });

    test('명성이 모자라면 살 수 없다', () {
      final p = richProfile(10);
      expect(
        p.buyCosmetic(Cosmetics.byId('wall_swords')!),
        BuyResult.notEnoughFame,
      );
      expect(p.fame, 10);
    });
  });

  test('저장하고 되살린다. 모르는 이름은 건너뛴다', () {
    final p = richProfile(2000);
    p.buyUpgrade(Upgrade.vault);
    p.buyUpgrade(Upgrade.trustedSign);
    p.unlockCharm(catalog.charms.firstWhere((c) => !c.startsUnlocked));
    final anvil = Cosmetics.byId('anvil_gold')!;
    p.buyCosmetic(anvil);
    p.toggleEquip(anvil);
    final skin = Cosmetics.byId('skin_axe_north')!;
    p.buyCosmetic(skin);
    p.toggleEquip(skin);
    p.totalFame = 3000;
    p.runsFinished = 7;

    final json = jsonDecode(jsonEncode(p.toSave())) as Map<String, Object?>;
    (json['upgrades'] as Map)['사라진강화'] = 1;
    (json['ownedCosmetics'] as List).add('사라진치장');
    final back = Profile()..loadSave(json);
    expect(back.fame, p.fame);
    expect(back.totalFame, 3000);
    expect(back.runsFinished, 7);
    expect(back.upgradeLevel(Upgrade.vault), 1);
    expect(back.upgradeLevel(Upgrade.trustedSign), 1);
    expect(back.unlockedCharms, p.unlockedCharms);
    expect(back.equipped(CosmeticKind.anvil), anvil);
    expect(back.equippedSkins, {'skin_axe_north'});
    expect(back.owns(Cosmetics.byId('hammer_dragon')!), isFalse);
  });
}
