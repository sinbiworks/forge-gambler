// 광고 테스트(15단계: 보상형 광고 연동 준비). 화면과 광고 SDK 없이 규칙만 확인한다.
//
// 기획안:
// - 보상형 · 되돌리기: 파괴 직후 광고를 보면 파괴 전 단계로 돌아간다. 판당 1번.
// - 전면 광고: 판 결과 화면에서 3판마다 1번. 설치 후 24시간 동안은 띄우지 않는다.
//
// 실행 위치: 레포 맨 위 폴더에서 `flutter test test/logic/ad_revive_test.dart`

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forge_gambler/ads/ad_service.dart';
import 'package:forge_gambler/logic/charm.dart';
import 'package:forge_gambler/logic/customer.dart';
import 'package:forge_gambler/logic/enhance_engine.dart';
import 'package:forge_gambler/logic/forge_session.dart';

import 'reputation_test.dart' show FixedRandom, catalog, risky, table;

ForgeSession openSession({
  List<int> rolls = const [99],
  List<String> charms = const [],
}) {
  final s = ForgeSession(
    EnhanceEngine(table, random: FixedRandom(rolls)),
    startGold: 1000,
    customers: ScriptedCustomers([risky, risky, risky]),
    charms: CharmLoadout(slots: catalog.slots),
  );
  for (final id in charms) {
    expect(s.addCharm(catalog.byId(id)!), isTrue, reason: id);
  }
  s.startDay(1);
  return s;
}

void main() {
  group('광고 되돌리기', () {
    test('파괴 직후에만 되돌릴 수 있고, 파괴 전 단계·주문·평판으로 돌아간다', () {
      final s = openSession();
      expect(s.canAdRevive, isFalse); // 아직 아무 일도 없음
      s.acceptOffer();
      final goldBefore = s.gold;
      final cost = s.nextCost;
      final heartsBefore = s.reputation;
      final r = s.hammer()!;
      expect(r.isDestroyed, isTrue);
      expect(s.order, isNull);
      expect(s.reputation, heartsBefore - 1);
      expect(s.canAdRevive, isTrue);

      expect(s.reviveFromAd(), isTrue);
      expect(s.order, risky); // 주문이 되살아난다
      expect(s.level, 5); // 파괴 전 단계
      expect(s.hasWeapon, isTrue);
      expect(s.reputation, heartsBefore); // 잃은 하트도 돌아온다
      expect(s.gold, goldBefore - cost); // 그 망치질 비용은 낸 채로(위약금은 돌려받음)
      expect(s.records, isEmpty); // 파괴 기록이 지워진다
      expect(s.canAdRevive, isFalse);
      expect(s.adReviveUsed, isTrue);
    });

    test('판당 1번: 한 번 쓰면 다음 파괴에는 나오지 않는다', () {
      final s = openSession();
      s.acceptOffer();
      s.hammer();
      expect(s.reviveFromAd(), isTrue);
      final r = s.hammer()!; // 되살아난 무기가 또 파괴된다
      expect(r.isDestroyed, isTrue);
      expect(s.canAdRevive, isFalse);
      expect(s.reviveFromAd(), isFalse);
    });

    test('다른 행동을 하면(다음 손님) 되돌릴 수 없다', () {
      final s = openSession();
      s.acceptOffer();
      s.hammer();
      expect(s.canAdRevive, isTrue);
      s.callNextCustomer();
      expect(s.canAdRevive, isFalse);
      expect(s.adReviveUsed, isFalse); // 쓰지 않았으니 다음 파괴에 다시 나온다
    });

    test('파괴가 아니면 되돌릴 수 없다', () {
      final s = openSession(rolls: [0]); // 성공
      s.acceptOffer();
      final r = s.hammer()!;
      expect(r.isDestroyed, isFalse);
      expect(s.canAdRevive, isFalse);
    });

    test('썼는지는 저장되고, 다시 불러와도 판당 1번이 지켜진다', () {
      final s = openSession();
      s.acceptOffer();
      s.hammer();
      s.reviveFromAd();
      final saved = jsonDecode(jsonEncode(s.toSave())) as Map<String, Object?>;
      final t = openSession();
      t.loadSave(saved, catalog);
      expect(t.adReviveUsed, isTrue);
      expect(t.hammer()!.isDestroyed, isTrue);
      expect(t.canAdRevive, isFalse);
    });

    test('광고 없는 기기(테스트·웹)는 바로 보상을 주고, 끝까지 안 보면 보상이 없다', () async {
      final ads = NoAdService();
      expect(await ads.showRewarded(AdPlacement.revive), isTrue);
      ads.grantRewards = false;
      expect(await ads.showRewarded(AdPlacement.revive), isFalse);
      expect(ads.rewardedShown, [AdPlacement.revive, AdPlacement.revive]);
      expect(ads.showsRealAds, isFalse);
    });
  });

  group('전면 광고 규칙', () {
    final installed = DateTime(2026, 12, 20, 9);

    test('설치 후 24시간 동안은 띄우지 않는다(판 수는 센다)', () {
      final p = InterstitialPolicy(installedAt: installed);
      final soon = installed.add(const Duration(hours: 23));
      expect([
        for (var i = 0; i < 6; i++) p.onRunFinished(soon),
      ], everyElement(isFalse));
      expect(p.finishedRuns, 6);
    });

    test('24시간이 지나면 3판마다 1번', () {
      final p = InterstitialPolicy(installedAt: installed);
      final later = installed.add(const Duration(days: 2));
      expect(
        [for (var i = 0; i < 6; i++) p.onRunFinished(later)],
        [false, false, true, false, false, true],
      );
    });

    test('광고 제거 팩을 사면 띄우지 않는다', () {
      final p = InterstitialPolicy(installedAt: installed, adsRemoved: true);
      final later = installed.add(const Duration(days: 2));
      expect([
        for (var i = 0; i < 3; i++) p.onRunFinished(later),
      ], everyElement(isFalse));
    });

    test('저장했다가 되살린다. 처음이면 지금을 설치 시각으로 삼는다', () {
      final p = InterstitialPolicy(installedAt: installed, finishedRuns: 4);
      final back = InterstitialPolicy.fromSave(
        jsonDecode(jsonEncode(p.toSave())) as Map<String, Object?>,
        DateTime(2030),
      );
      expect(back.installedAt, installed);
      expect(back.finishedRuns, 4);
      final fresh = InterstitialPolicy.fromSave(null, installed);
      expect(fresh.installedAt, installed);
      expect(fresh.finishedRuns, 0);
    });
  });

  group('안드로이드 설정', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();

    test('AdMob 앱 ID가 매니페스트와 코드에서 같다(없으면 앱이 켜지자마자 멈춘다)', () {
      expect(manifest, contains('com.google.android.gms.ads.APPLICATION_ID'));
      expect(manifest, contains(AdIds.app));
    });

    test('광고를 받으려면 인터넷 권한이 있다', () {
      expect(manifest, contains('android.permission.INTERNET'));
    });

    test('지금은 구글 공개 테스트 ID만 쓴다', () {
      expect(AdIds.isTest, isTrue);
      expect(AdIds.rewarded, startsWith('ca-app-pub-3940256099942544/'));
      expect(AdIds.interstitial, startsWith('ca-app-pub-3940256099942544/'));
    });
  });
}
