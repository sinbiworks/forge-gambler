# 에셋 출처 (CREDITS)

이 게임의 그림, 소리, 폰트 출처를 모두 적는 곳입니다.

## 규칙

- **쓸 수 있는 것:** 저작권이 없는 에셋만 씁니다.
  - CC0(퍼블릭 도메인 기증) 또는 퍼블릭 도메인 에셋
  - 이 레포의 코드로 직접 그리거나 만든 그림과 소리
- **쓰지 않는 것:** 출처 표기가 필요한 라이선스(CC BY, OFL 등), 상업적 사용 제한이 있는 것, 출처를 확인할 수 없는 것
- 새 에셋을 넣을 때마다 아래 표에 한 줄씩 추가합니다. CC0여도 어디서 받았는지 적어 둡니다.

## 지금 레포에 있는 에셋

| 에셋 | 파일 | 만든 사람 / 출처 | 라이선스 | 규칙에 맞나 |
| --- | --- | --- | --- | --- |
| 타이틀 배경 (밤하늘, 용광로, 모루, 불티) | `lib/game/title_backdrop_game.dart` | 코드로 직접 그림 | 이 레포의 코드 | 맞음 |
| 영업 화면 그림 (모루, 검, 부서진 조각, 금화, 버튼, 확률 막대) | `lib/ui/anvil_painter.dart`, `lib/ui/forge_screen.dart`, `lib/ui/pixel_button.dart` | 코드로 직접 그림 | 이 레포의 코드 | 맞음 |
| 타이밍 게이지 (판정 구역, 움직이는 표시), 망치질 흔들림·번쩍임 | `lib/ui/timing_gauge.dart`, `lib/ui/forge_screen.dart` | 코드로 직접 그림 | 이 레포의 코드 | 맞음 |
| 무기 5종과 등급별 모습 (검·망치·철퇴·도끼·방패, 녹슨 쇠·문양 강철·보석 장식·전설) | `lib/ui/weapon_sprites.dart`, `lib/ui/anvil_painter.dart` | 코드로 직접 그림 | 이 레포의 코드 | 맞음 |
| 손님 얼굴 (동네 주민, 모험가, 기사) | `lib/ui/customer_portrait.dart` | 코드로 직접 그림 | 이 레포의 코드 | 맞음 |
| 타이틀 화면 스크린샷 | `docs/title_screen.png` | 이 앱의 테스트 렌더 화면 | 이 레포의 결과물 | 맞음 (안에 갈무리 폰트 글자가 보임) |
| 갈무리(Galmuri) 2.40.3 한글 픽셀 폰트 | `assets/fonts/Galmuri11.ttf`, `assets/fonts/Galmuri11-Bold.ttf` | Lee Minseo (quiple), https://github.com/quiple/galmuri | SIL Open Font License 1.1 (`assets/fonts/Galmuri-OFL.txt`) | **안 맞음: 교체 필요** (OFL은 라이선스 문서를 함께 넣어야 함) |
| 안드로이드 앱 아이콘 | `android/app/src/main/res/mipmap-*/ic_launcher.png` | Flutter 프로젝트 기본 아이콘 (Flutter 로고) | Flutter 템플릿 기본값, 로고는 Google 상표 | **안 맞음: 교체 필요** |
| 웹 아이콘 | `web/favicon.png`, `web/icons/*.png` | Flutter 프로젝트 기본 아이콘 | 위와 같음 | **안 맞음: 교체 필요** (웹은 개발용이라 우선순위 낮음) |
| 윈도우 아이콘 | `windows/runner/resources/app_icon.ico` | Flutter 프로젝트 기본 아이콘 | 위와 같음 | **안 맞음: 교체 필요** (윈도우는 개발용이라 우선순위 낮음) |

## 교체 계획

규칙에 안 맞는 에셋은 [로드맵](docs/ROADMAP.md) 6단계(저작권 없는 이미지·효과음 적용)에서 바꿉니다.

- 폰트: CC0나 퍼블릭 도메인 한글 폰트로 바꾸거나, 픽셀 글자를 코드로 직접 그립니다.
- 앱 아이콘: 코드로 그린 대장간 아이콘으로 바꿉니다.
- 소리: 아직 없습니다. 넣을 때는 CC0 소리나 코드로 합성한 소리만 씁니다.

## 데이터

| 데이터 | 파일 | 출처 |
| --- | --- | --- |
| 강화 확률표 | `assets/data/enhance_table.json` | 대장간 도박사 기획안의 확률표 |
