class ApiConfig {
  ApiConfig._();

  static const String aiApiKey = '';
  static const String aiModel = 'gemini-3.5-flash-lite';

  static Uri get generateContentUri {
    return Uri.parse(
      'https://generativelanguage.googleapis.com/'
      'v1beta/models/${aiModel.trim()}:generateContent',
    );
  }
}
