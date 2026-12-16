import 'package:material_ui/material_ui.dart';

import '../../logic/run_state.dart';
import '../../nav/routes.dart';
import '../palette.dart';
import 'game_page.dart';

/// 결과 화면에 넘겨줄 값: 성공했는지와 끝난 판.
class ResultArgs {
  const ResultArgs({required this.success, this.run});

  /// 판 정보 없이 결과 화면이 열렸을 때 쓰는 빈 값.
  const ResultArgs.empty() : success = true, run = null;

  final bool success;
  final RunState? run;
}

/// 11. 결과 화면. 한 판이 끝나면 성공·실패를 보여 주고, '홈으로'를 누르면 홈으로 간다.
///
/// 지금은 마지막 날까지 영업하면 성공이다.
/// 진짜 성공·실패 조건(평판, 왕실 주문)은 5·11·12단계에서 정한다.
class ResultScreen extends StatelessWidget {
  const ResultScreen({super.key, required this.args});

  final ResultArgs args;

  @override
  Widget build(BuildContext context) {
    final run = args.run;
    final success = args.success;
    return GamePage(
      title: '결과',
      showHome: false, // 아래 큰 '홈으로' 버튼 하나로 충분하다.
      children: [
        const SizedBox(height: 24),
        Text(
          success ? '성공!' : '실패…',
          key: const ValueKey('result-title'),
          style: TextStyle(
            fontSize: 48,
            fontWeight: FontWeight.w700,
            color: success ? Palette.success : Palette.destroy,
          ),
        ),
        const SizedBox(height: 16),
        if (run != null)
          Text(
            '${run.mode.label} · ${run.day}일 영업\n남은 골드 ${run.gold}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 18,
              height: 1.6,
              color: Palette.text,
            ),
          ),
        const SizedBox(height: 40),
        MenuButton(
          label: '홈으로',
          primary: true,
          onPressed: () => goHome(context),
        ),
      ],
    );
  }
}
