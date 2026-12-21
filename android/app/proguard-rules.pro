# 출시(release) 빌드에서 R8이 코드를 줄일 때 "지우면 안 되는 것"을 적는 파일.
# Flutter가 이 파일을 release 빌드에 자동으로 넣고, build.gradle.kts에서도 한 번 더 지정한다.
#
# ── 켜자마자 꺼지는 문제(build-25) ─────────────────────────────────────────
# 광고 플러그인(google_mobile_ads → play-services-ads)이 WorkManager 2.7.0을 함께 들여온다.
# WorkManager는 앱이 켜질 때(MainActivity보다 먼저) 자기 데이터베이스 클래스
# WorkDatabase_Impl을 "이름으로 찾아서" 기본 생성자로 만든다(리플렉션).
# R8은 코드에서 직접 부르는 곳이 없는 그 생성자를 지워 버려서, 앱이 시작하자마자
#   "Unable to get provider androidx.startup.InitializationProvider
#    / Failed to create an instance of androidx.work.impl.WorkDatabase"
# 로 죽었다. 아래 규칙으로 그 클래스와 생성자를 남긴다.
# 참고: https://github.com/googleads/googleads-mobile-flutter/issues/1532
-keep class androidx.work.impl.WorkDatabase { *; }
-keep class androidx.work.impl.WorkDatabase_Impl { *; }
# Room 데이터베이스는 모두 같은 방식(이름으로 찾아 기본 생성자 호출)으로 만들어진다.
-keep class * extends androidx.room.RoomDatabase { <init>(); }
