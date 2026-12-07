import 'package:flutter/material.dart';

// const: 컴파일 시 결정되는 상수
// Color(0xAARRGGBB): 투명도(AA), 빨강(RR), 초록(GG), 파랑(BB)을 16진수로 표현
// FF는 불투명, 00은 완전 투명
const Color appGreen = Color(0xFF54B88D);         // 앱의 주요 초록색
const Color appBackground = Color(0xFFFAFAFA);    // 화면 기본 배경색
const Color appMintLight = Color(0xFFE8F8F0);     // 연한 민트색
const Color appTextPrimary = Color(0xFF202939);   // 주요 글자색
const Color appTextSecondary = Color(0xFF738096); // 보조 글자색
const Color appSoftGrey = Color(0xFFF1F4F8);      // 연한 회색 배경

// ThemeData 객체를 만들어 반환하는 함수
// 이 함수를 호출해 MaterialApp의 theme 등에 전달할 수 있다.
ThemeData buildAppTheme() {
  return ThemeData(
    useMaterial3: true, // Material 3 디자인 사용
    scaffoldBackgroundColor: appBackground, // Scaffold 기본 배경색

    // seedColor를 기준으로 색상 체계를 만들고 일부 색상을 직접 지정
    colorScheme: ColorScheme.fromSeed(
      seedColor: appGreen, // 색상 체계 생성의 기준색
      primary: appGreen,   // 주요 색상
      surface: Colors.white, // 표면의 기본 색상
    ),

    // 앱 바의 공통 스타일
    appBarTheme: const AppBarTheme(
      backgroundColor: appBackground, // 앱 바 배경색
      foregroundColor: appTextPrimary, // 제목·아이콘 등의 기본 색상
      surfaceTintColor: Colors.transparent, // 표면에 적용되는 틴트 색상을 투명하게 설정
      elevation: 0, // 그림자 높이
    ),

    // TextField 등의 입력 장식에 적용할 공통 스타일
    inputDecorationTheme: InputDecorationTheme(
      filled: true, // 입력 영역의 배경을 채움
      fillColor: appSoftGrey, // 채울 배경색
      contentPadding: const EdgeInsets.all(18), // 입력 내용의 안쪽 여백

      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18), // 모서리 둥글기
        borderSide: BorderSide.none, // 기본 테두리 선 없음
      ),

      // 입력란이 활성화되어 있고 포커스가 없을 때의 테두리
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide.none,
      ),

      // 입력란을 선택해 포커스가 있을 때의 테두리
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: appGreen, width: 1.5),
      ),
    ),

    // FilledButton에 적용할 공통 스타일
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: appGreen, // 버튼 배경색
        foregroundColor: Colors.white, // 버튼 글자·아이콘색
        minimumSize: const Size(0, 56), // 최소 너비 0, 최소 높이 56
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    ),

    // OutlinedButton에 적용할 공통 스타일
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: appGreen, // 버튼 글자·아이콘색
        minimumSize: const Size(0, 52), // 최소 너비 0, 최소 높이 52
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    ),

    // NavigationBar에 적용할 공통 스타일
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: Colors.white, // 내비게이션 바 배경색
      indicatorColor: appMintLight, // 선택된 항목의 표시 배경색
    ),
  );
}