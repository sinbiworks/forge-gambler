import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'ads/ad_service.dart';
import 'ads/real_ads.dart';
import 'app.dart';
import 'audio/sound_board.dart';
import 'save/auto_save.dart';

Future<void> main() async {
  // 화면 방향 같은 기기 설정을 바꾸기 전에 Flutter 엔진을 먼저 준비한다.
  WidgetsFlutterBinding.ensureInitialized();

  // 기획안: 안드로이드 세로 화면, 한 손 조작.
  // AndroidManifest.xml에도 세로 고정을 걸어 두었고, 여기서 한 번 더 막는다.
  // 웹(PC 브라우저)은 창 방향을 바꿀 수 없으니 건너뛰고, 대신 화면 가운데에
  // 폰 모양 세로 틀을 그린다(app.dart의 WebPhoneFrame).
  if (!kIsWeb) {
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  }

  // 효과음을 미리 읽어 둔다. 기다리지 않고 바로 화면을 띄운다(소리가 늦게 준비돼도 괜찮다).
  unawaited(SoundBoard.instance.preload());

  // 자동 저장(14단계): 설정을 읽고, 이어 할 판이 있는지 본다. 파일 하나라 금방 끝난다.
  await AutoSave.instance.init();

  // 광고(15단계): 안드로이드 폰에서만 AdMob을 쓴다. 웹·PC·테스트는 광고 없이 바로 보상.
  // 광고 준비는 기다리지 않는다(광고가 늦게 준비돼도 게임은 바로 시작한다).
  // 웹 빌드에는 광고 플러그인이 아예 들어가지 않는다(ads/real_ads.dart).
  final realAds = createRealAdService();
  if (realAds != null) AdService.instance = realAds;
  unawaited(AdService.instance.init());

  runApp(const ForgeGamblerApp());
}
