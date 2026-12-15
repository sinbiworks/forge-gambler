import 'package:flutter_test/flutter_test.dart';

import 'package:forge_gambler/app.dart';

void main() {
  testWidgets('타이틀 화면에 게임 이름과 시작 버튼이 보인다', (tester) async {
    await tester.pumpWidget(const ForgeGamblerApp());
    // 배경 애니메이션이 계속 돌기 때문에 pumpAndSettle 대신 한 프레임만 진행한다.
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('대장간 도박사'), findsOneWidget);
    expect(find.text('영업 시작'), findsOneWidget);
  });

  testWidgets('시작 버튼을 누르면 준비 중 안내가 뜬다', (tester) async {
    await tester.pumpWidget(const ForgeGamblerApp());
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('영업 시작'));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('영업 화면은 준비 중이에요!'), findsOneWidget);
  });
}
