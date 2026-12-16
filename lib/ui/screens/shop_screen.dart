import 'package:material_ui/material_ui.dart';

import '../../logic/run_state.dart';
import '../../nav/routes.dart';
import '../palette.dart';
import 'game_page.dart';

/// 6. 부적 상점. 하루 정산 뒤에 들러 부적을 사는 곳이다.
///
/// 부적 카드는 9단계, 상점(진열, 가격, 새로고침)은 10단계에서 채운다.
class ShopScreen extends StatelessWidget {
  const ShopScreen({super.key, required this.run});

  final RunState run;

  @override
  Widget build(BuildContext context) {
    return GamePage(
      title: '부적 상점',
      onHome: () => confirmLeaveRun(context),
      children: [
        Text(
          '가진 골드 ${run.gold}',
          style: const TextStyle(fontSize: 18, color: Palette.glowGold),
        ),
        const SizedBox(height: 24),
        const ComingSoonBox(note: '부적 카드는 9단계, 상점은 10단계에서 채워요'),
        MenuButton(
          label: '다음 날 영업',
          primary: true,
          onPressed: () {
            run.nextDay();
            Navigator.pushReplacementNamed(
              context,
              Routes.forge,
              arguments: run,
            );
          },
        ),
      ],
    );
  }
}
