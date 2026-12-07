// =============================================================================
// AI API 서버 설정
// =============================================================================

class ApiConfig { // AI API 키, 모델 ID, REST 요청 주소를 관리하는 전역 설정 클래스
  ApiConfig._(); // 불필요한 인스턴스 생성을 방지하는 비공개(private) 생성자

  static const String aiApiKey = ''; // Gemini API 인증 키 (보안을 위해 공백 보존)
  static const String aiModel = 'gemini-3.5-flash-lite'; // 사용 중인 Gemini AI 모델명

  static Uri get generateContentUri { // 콘텐츠 생성 API 요청 URL을 생성하여 Uri 객체로 반환하는 static getter
    return Uri.parse( // 문자열 URL을 Uri 객체로 파싱
      'https://generativelanguage.googleapis.com/'
          'v1beta/models/${aiModel.trim()}:generateContent', // 공백 제거된 모델명을 조합한 Endpoint 주소
    );
  }
}
