// Flutter 앱의 진입점(Entry point)
// 1. Flutter 기능을 사용할 수 있도록 material.dart를 import
// 2. 앱의 시작 위젯인 SmartGroceryApp을 import
// 3. 다른 파일이 main.dart를 import할 때 SmartGroceryApp도 사용할 수 있도록 해당 이름만 외부에 다시 공개(export)
// 4. main()에서 Flutter 바인딩을 준비
// 5. runApp()에 SmartGroceryApp을 전달하여 앱을 시작

// - import: 현재 파일에서 다른 라이브러리의 이름을 사용
// - export: 다른 파일이 현재 라이브러리를 import할 때 이름을 사용할 수 있게 외부로 다시 공개
// - show: 공개하거나 가져올 이름의 범위를 지정 - 여기선 대상 라이브러리의 공개 이름 중 SmartGroceryApp만 선택해 내보냄

// package:flutter/material.dart는 Flutter의 Material 라이브러리

// - WidgetsFlutterBinding: Flutter 프레임워크와 엔진을 연결하는 바인딩 관련 클래스
// - runApp: 전달받은 위젯을 앱의 루트 위젯으로 연결하는 함수
// [ material.dart에는 Material 디자인 기반 UI를 만들 때 사용하는 여러 위젯도 포함 ]
// 이 main.dart가 해당 위젯을 모두 직접 사용하는 것은 아님 실제로 이 파일에서 필요한 핵심 이름은 WidgetsFlutterBinding과 runApp

import 'package:flutter/material.dart';
import 'app/smart_grocery_app.dart';
// 중요: 위의 import가 main()에서 SmartGroceryApp을 사용할 수 있게 함.
export 'app/smart_grocery_app.dart' show SmartGroceryApp;

// [수업 자료와 비교: Firebase 초기화]
// 수업의 Firebase 예제에서는 화면을 띄우기 전에 Firebase.initializeApp()의
// 완료를 기다리기 위해 다음과 같은 형태를 사용
//
//   Future<void> main() async {
//     WidgetsFlutterBinding.ensureInitialized();
//     await Firebase.initializeApp(...);
//     runApp(const WeatherLabApp());
//   }

void main() {
  WidgetsFlutterBinding.ensureInitialized();  // SharedPreferences 등 플랫폼 채널 비동기 초기화가 runApp 전에 안전하게 동작하도록 보장.
  runApp(const SmartGroceryApp());  // SmartGrocery 앱 실행
}