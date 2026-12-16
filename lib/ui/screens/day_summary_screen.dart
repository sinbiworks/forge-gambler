import 'package:material_ui/material_ui.dart';

import '../../logic/run_state.dart';
import '../../nav/routes.dart';
import '../palette.dart';
import 'game_page.dart';
import 'result_screen.dart';

/// 5. 하루 정산 화면. 영업 화면에서 '마감'을 누르면 온다.
///
/// 오늘 번 골드를 보여 주고, 다음으로 갈 곳을 고른다.
/// - 마지막 날이 아니면: 부적 상점 또는 바로 다음 날 영업
/// - 마지막 날이면: 결과 화면
/// 손님별 정산, 평판 변화는 5단계(한 판 흐름)와 11단계(5일 판)에서 채운다.
class DaySummaryScreen extends StatelessWidget {
  const DaySummaryScreen({super.key, required this.run});

  final RunState run;

  void _nextDay(BuildContext context) {
    run.nextDay();
    Navigator.pushReplacementNamed(context, Routes.forge, arguments: run);
  }

  @override
  Widget build(BuildContext context) {
    return GamePage(
      title: '${run.dayLabel} 마감',
      onHome: () => confirmLeaveRun(context),
      children: [
        Text(
          '오늘 영업을 마쳤어요',
          style: const TextStyle(fontSize: 16, color: Palette.textDim),
        ),
        const SizedBox(height: 12),
        Text(
          '가진 골드 ${run.gold}',
          key: const ValueKey('summary-gold'),
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: Palette.glowGold,
          ),
        ),
        const SizedBox(height: 24),
        const ComingSoonBox(note: '손님별 정산과 평판 변화는\n5단계와 11단계에서 채워요'),
        if (run.isLastDay)
          MenuButton(
            label: '결과 보기',
            primary: true,
            onPressed: () => Navigator.pushReplacementNamed(
              context,
              Routes.result,
              arguments: ResultArgs(success: true, run: run),
            ),
          )
        else ...[
          MenuButton(
            label: '부적 상점',
            onPressed: () => Navigator.pushReplacementNamed(
              context,
              Routes.shop,
              arguments: run,
            ),
          ),
          MenuButton(
            label: '다음 날 영업',
            primary: true,
            onPressed: () => _nextDay(context),
          ),
          // 끝이 없는 무한 모드는 여기서 그만둘 수 있다.
          if (run.mode.days == null)
            MenuButton(
              label: '영업 그만하기',
              onPressed: () => Navigator.pushReplacementNamed(
                context,
                Routes.result,
                arguments: ResultArgs(success: true, run: run),
              ),
            ),
        ],
      ],
    );
  }
}
