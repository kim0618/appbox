# 정식판 코드 줄이기(R8)가 광고 SDK의 WorkManager 데이터베이스(Room이 만든 클래스)를 지워
# 앱이 시작하자마자 꺼지는 것을 막는다(2026-12-24 소음 측정기 정식판에서 확인).
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class androidx.work.impl.WorkDatabase_Impl { *; }
-keep class androidx.work.impl.** { *; }
