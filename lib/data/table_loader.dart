import 'dart:convert';

import 'package:flutter/services.dart';

import '../logic/charm.dart';
import '../logic/enhance_table.dart';

/// 앱 안에 넣어 둔 확률표 파일 위치. pubspec.yaml의 assets 항목에 들어 있어야 한다.
const String kEnhanceTableAsset = 'assets/data/enhance_table.json';

/// 앱에 들어 있는 확률표(JSON)를 읽어 [EnhanceTable]로 만든다.
///
/// 파일 읽기는 비동기라서 Future로 돌려준다. 화면은 다 읽을 때까지 잠깐 기다린다.
/// [bundle]을 넣으면 그걸로 읽는다(테스트에서 가짜 파일을 쓸 때).
Future<EnhanceTable> loadEnhanceTable([AssetBundle? bundle]) async {
  final text = await (bundle ?? rootBundle).loadString(kEnhanceTableAsset);
  return EnhanceTable.fromJson(jsonDecode(text) as Map<String, dynamic>);
}

/// 부적 카드 목록 파일 위치(9단계).
const String kCharmsAsset = 'assets/data/charms.json';

/// 하드 모드 제약 목록 파일 위치(17단계).
const String kCursesAsset = 'assets/data/curses.json';

/// 아침 사건 카드 목록 파일 위치(20단계).
const String kEventsAsset = 'assets/data/events.json';

/// 앱에 들어 있는 부적 목록(JSON), 하드 모드 제약 목록, 아침 사건 카드 목록을 읽어
/// [CharmCatalog]로 만든다.
Future<CharmCatalog> loadCharmCatalog([AssetBundle? bundle]) async {
  final b = bundle ?? rootBundle;
  final text = await b.loadString(kCharmsAsset);
  final curses = await b.loadString(kCursesAsset);
  final events = await b.loadString(kEventsAsset);
  return CharmCatalog.fromJson(
    jsonDecode(text) as Map<String, dynamic>,
    jsonDecode(curses) as Map<String, dynamic>,
    jsonDecode(events) as Map<String, dynamic>,
  );
}
