// 26단계: 스토어 등록 자료가 구글 플레이 규격에 맞는지 확인한다.
//
// - 그림 크기: 아이콘 512×512, 그래픽 이미지 1024×500, 스크린샷 9:16(1080×1920) 2장 이상
// - 글자 수: 간단한 설명 80자, 자세한 설명 4000자 이내
// - 개인정보처리방침 초안에 꼭 들어갈 내용(광고 SDK, 문의처)

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

/// PNG 파일 머리(IHDR)에서 가로·세로 픽셀 수를 읽는다. 그림 라이브러리 없이 읽는다.
(int, int) pngSize(String path) {
  final bytes = File(path).readAsBytesSync();
  // PNG 서명 8바이트 다음, IHDR 조각의 길이(4)와 이름(4) 뒤에 가로·세로가 4바이트씩 있다.
  expect(bytes.sublist(1, 4), 'PNG'.codeUnits, reason: '$path 는 PNG가 아님');
  final data = ByteData.sublistView(bytes);
  return (data.getUint32(16), data.getUint32(20));
}

/// 마크다운에서 '## 제목' 다음 첫 코드 블록(```) 안 글자를 꺼낸다.
String block(String doc, String heading) {
  final start = doc.indexOf(heading);
  expect(start, greaterThanOrEqualTo(0), reason: '$heading 절이 없음');
  final open = doc.indexOf('```\n', start) + 4;
  final close = doc.indexOf('\n```', open);
  return doc.substring(open, close);
}

void main() {
  test('아이콘·그래픽 이미지 크기가 플레이 규격과 같다', () {
    expect(pngSize('docs/store/icon_512.png'), (512, 512));
    expect(pngSize('docs/store/feature_graphic_1024x500.png'), (1024, 500));
  });

  test('휴대전화 스크린샷은 2장 이상, 모두 1080×1920', () {
    final shots =
        Directory('docs/store/screenshots')
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.png'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    expect(shots.length, inInclusiveRange(2, 8));
    for (final f in shots) {
      expect(pngSize(f.path), (1080, 1920), reason: f.path);
    }
  });

  test('스토어 설명 글자 수가 제한 안에 든다', () {
    final doc = File('docs/store/STORE_LISTING.md').readAsStringSync();
    expect(block(doc, '## 2. 앱 이름').runes.length, lessThanOrEqualTo(30));
    expect(block(doc, '## 3. 간단한 설명').runes.length, lessThanOrEqualTo(80));
    final full = block(doc, '## 4. 자세한 설명');
    expect(full.runes.length, lessThanOrEqualTo(4000));
    // 출시·다운로드 링크는 넣지 않는다.
    expect(full.contains('http'), isFalse);
  });

  test('개인정보처리방침 초안에 광고 SDK와 문의처가 들어 있다', () {
    final doc = File('docs/PRIVACY_POLICY.md').readAsStringSync();
    expect(doc, contains('Google Mobile Ads SDK'));
    expect(doc, contains('광고 ID'));
    expect(doc, contains('## 6. 문의'));
    expect(doc, contains('https://policies.google.com/privacy'));
  });
}
