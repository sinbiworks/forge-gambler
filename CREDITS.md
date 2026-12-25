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
| 타이틀 화면 스크린샷 | `docs/title_screen.png` | 이 앱의 테스트 렌더 화면 | 이 레포의 결과물 | 맞음 (예전 갈무리 폰트 글자가 보임, 앱에는 더 이상 실리지 않음) |
| 효과음 8개 (망치 쨍, 퍼펙트, 빗나감, 성공, 하락, 파괴, 납품 동전, 버튼 틱) | `assets/sfx/*.wav` | `tool/make_sfx.py`로 사인파·잡음을 코드로 합성 | 이 레포의 코드 | 맞음 |
| 부적 40종 그림 (부적 이름에 맞는 16×16 픽셀 그림, 4등급 테두리·바탕·모서리 장식·반짝임) | `lib/ui/charm_sprites.dart`, `lib/ui/charm_badge.dart` | 코드로 직접 그림 | 이 레포의 코드 | 맞음 |
| 안드로이드 앱 아이콘 (모루 위 검과 불티) | `android/app/src/main/res/mipmap-*/ic_launcher.png` | `tool/make_icons.py`로 24×24 픽셀 지도를 코드로 그림 | 이 레포의 코드 | 맞음 |
| 웹·윈도우 아이콘 | `web/favicon.png`, `web/icons/*.png`, `windows/runner/resources/app_icon.ico` | `tool/make_icons.py` (위와 같은 그림) | 이 레포의 코드 | 맞음 |
| 치장 그림 (망치 버튼 색, 모루 색, 무기 외형 색, 대장간 간판, 벽 장식 4종 픽셀 그림) | `lib/meta/cosmetics.dart`, `lib/ui/forge_look.dart`, `lib/ui/anvil_painter.dart` | 코드로 직접 그림 | 이 레포의 코드 | 맞음 |
| 아침 사건 카드 그림 11종 (해, 숯, 풀무, 천막, 깃발, 불길, 비구름, 돋보기, 금화, 돈자루, 별 픽셀 그림) | `lib/ui/event_card.dart` | 코드로 직접 그림(20단계) | 이 레포의 코드 | 맞음 |
| 효과음 14개 더 (단계별 성공음 +1~+10, 심장 박동, 왕실 나팔, 판 실패, 사건 카드) | `assets/sfx/success_*.wav`, `heartbeat.wav`, `fanfare.wav`, `fail.wav`, `card.wav` | `tool/make_sfx.py`로 코드로 합성(22단계) | 이 레포의 코드 | 맞음 |
| 배경음악 2곡 (잔잔한 대장간 곡, 왕실 주문 긴장 곡) | `assets/music/forge_calm.wav`, `assets/music/royal_tense.wav` | `tool/make_sfx.py`로 삼각파·네모파·잡음을 코드로 합성해 만든 반복 곡(22단계) | 이 레포의 코드 | 맞음 |
| 파티클 연출 (불꽃, 성공 빛가루, 파괴 조각, 금화)과 +7 긴장 붉은 가장자리 | `lib/ui/forge_fx.dart` | 코드로 직접 그림(22단계) | 이 레포의 코드 | 맞음 |
| 도감 화면 그림 (무기 그림자, 빈칸) | `lib/ui/screens/codex_screen.dart` | 코드로 직접 그림(21단계, 무기·부적·손님·사건 그림 재사용) | 이 레포의 코드 | 맞음 |
| 스토어 등록 그림 (아이콘 512, 그래픽 이미지 1024×500, 스크린샷 4장) | `docs/store/` | 게임 화면을 그대로 캡처하거나(`tool/store/store_shots_test.dart`) 캡처에서 오려 붙임(`tool/store/make_feature_graphic.py`), 아이콘은 `tool/make_icons.py` 그림(26단계) | 이 레포의 코드 | 맞음 |
| 스토어 스크린샷의 글자 모양 | (앱·레포에 글꼴 파일 넣지 않음) | 테스트 화면은 한글을 못 그려서, 캡처할 때만 실행 컴퓨터에 깔린 글꼴(WenQuanYi Zen Hei)로 글자를 그림. 글꼴 파일은 앱과 레포에 들어가지 않음. 폰으로 찍은 캡처로 바꾸면 기기 글꼴이 됨 | 글꼴 파일 배포 없음 | 맞음 |
| 글꼴 | (앱에 넣지 않음) | 기기 기본 글꼴(안드로이드 한글 글꼴)을 그대로 씀 | 앱에 싣는 파일 없음 | 맞음 |

## 바꾼 기록

- 7단계(2026-12-17): 갈무리 폰트(OFL) → 기기 기본 글꼴, Flutter 기본 아이콘 → 코드로 그린 아이콘, 효과음(코드 합성) 추가.
- 2026-12-18: 앱에서 쓰지 않던 갈무리 폰트 파일(`assets/fonts/`의 ttf 2개와 라이선스 문서)을 레포에서 지움.
- 소리 재생에는 `audioplayers` 패키지(MIT 라이선스, 코드 라이브러리)를 씁니다. 소리 자체는 위 표의 합성음입니다.

## 데이터

| 데이터 | 파일 | 출처 |
| --- | --- | --- |
| 강화 확률표 | `assets/data/enhance_table.json` | 대장간 도박사 기획안의 확률표 |
| 아침 사건 카드 11종 | `assets/data/events.json` | 직접 만든 내용(20단계, 기획안 로드맵의 예시 화재·장터 날·세금 징수관 포함) |
