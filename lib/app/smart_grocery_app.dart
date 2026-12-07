import 'dart:async'; // Future, Stream, Timer 등 비동기 처리
import 'dart:convert'; // JSON, UTF-8 등 데이터 변환

import 'package:flutter/material.dart'; // Material 디자인 위젯과 테마
import 'package:flutter/services.dart'; // 클립보드·플랫폼 연동 등 Flutter 서비스
import 'package:flutter_tts/flutter_tts.dart'; // TTS: 문자열을 음성으로 읽기
import 'package:image_picker/image_picker.dart'; // 카메라 촬영·갤러리 사진 선택
import 'package:shared_preferences/shared_preferences.dart'; // 기기의 간단한 데이터 저장
import 'package:speech_to_text/speech_to_text.dart'; // STT: 음성을 문자열로 인식
import 'package:url_launcher/url_launcher.dart'; // URL을 브라우저 또는 외부 앱으로 열기

// ../는 현재 폴더의 상위 폴더를 의미하는 상대 경로
import '../services/grocery_api_service.dart'; // AI API 요청 서비스
import '../services/recipe_photo_service.dart'; // 요리 예시 사진 검색 서비스
import 'app_theme.dart'; // 같은 app 폴더에 있는 테마 파일

// part: 여러 Dart 파일을 이 파일과 하나의 라이브러리로 묶음
// 각 part 파일에는 part of 'smart_grocery_app.dart'; 선언이 필요하다.
// 같은 라이브러리이므로 이 파일의 import와 _로 시작하는 비공개 이름도 공유한다.
// 단, 다른 라이브러리의 비공개 이름까지 사용할 수 있는 것은 아니다.
part 'grocery_data.dart'; // 데이터 모델 및 저장소 로직 파트 파일 지정
part 'grocery_home.dart'; // 홈 화면 및 탭별 메인 UI 파트 파일 지정
part 'grocery_shopping.dart'; // 장보기 리스트 생성/수정/상세 파트 파일 지정
part 'grocery_widgets.dart'; // 공통 위젯, 레시피 카드, 핸즈프리 AI 요리 파트 파일 지정
