import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'audio/sound_board.dart';

Future<void> main() async {
  // 화면 방향 같은 기기 설정을 바꾸기 전에 Flutter 엔진을 먼저 준비한다.
  WidgetsFlutterBinding.ensureInitialized();

  // 기획안: 안드로이드 세로 화면, 한 손 조작.
  // AndroidManifest.xml에도 세로 고정을 걸어 두었고, 여기서 한 번 더 막는다.
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  // 효과음을 미리 읽어 둔다. 기다리지 않고 바로 화면을 띄운다(소리가 늦게 준비돼도 괜찮다).
  unawaited(SoundBoard.instance.preload());

  runApp(const ForgeGamblerApp());
}
