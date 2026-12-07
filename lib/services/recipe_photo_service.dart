import 'dart:async'; // Future, TimeoutException 등 비동기 관련 기능
import 'dart:convert'; // JSON 해석과 UTF-8 디코딩

import 'package:flutter/foundation.dart'; // debugPrint 등 Flutter 기반 기능
import 'package:http/http.dart' as http; // HTTP 요청 시 http라는 별칭 사용

// =============================================================================
// 사진 검색 오류
// =============================================================================

class RecipePhotoException implements Exception { // 레시피 사진 검색 전용 사용자 정의 예외 클래스
  final String message; // 오류 설명 문구

  const RecipePhotoException(this.message); // 예외 생성자

  @override // Exception 인터페이스 toString 재정의
  String toString() => message; // 예외 메시지 반환
}

// =============================================================================
// 보조 함수
// =============================================================================

String _readString(dynamic value) { // dynamic 값에서 문자열을 읽고 앞뒤 공백을 정제하는 함수
  return value is String ? value.trim() : ''; // String 검증 후 공백 제거 및 반환
}

String _plainText(String text) { // 메타데이터의 HTML 태그 및 특수 문자를 순수 텍스트로 정제
  return text
      .replaceAll(RegExp(r'<[^>]*>'), ' ') // HTML 태그 공백 대체
      .replaceAll('&amp;', '&') // 특수문자 & 디코딩
      .replaceAll('&quot;', '"') // 쌍따옴표 디코딩
      .replaceAll('&#39;', "'") // 홑따옴표 디코딩
      .replaceAll('&lt;', '<') // 부등호 < 디코딩
      .replaceAll('&gt;', '>') // 부등호 > 디코딩
      .replaceAll('&nbsp;', ' ') // 공백 디코딩
      .replaceAll(RegExp(r'\s+'), ' ') // 연속 공백 단일화
      .trim(); // 앞뒤 공백 제거
}

Uri? _resolveAllowedUrl(String raw, {required Set<String> allowedHosts}) { // 허용된 Wikimedia HTTPS 전용 Uri 생성 및 검증
  final text = raw.trim(); // 주소 문자열 공백 제거

  if (text.isEmpty) return null; // 빈 주소는 null 반환

  final parsed = Uri.tryParse(text); // URI 파싱 시도
  if (parsed == null) return null; // 파싱 실패 시 null

  var resolved = Uri.parse('https://commons.wikimedia.org/').resolveUri(parsed); // 상대 주소를 Commons 기본 주소 기준으로 완성

  if (!allowedHosts.contains(resolved.host.toLowerCase())) { // 허용된 호스트 목록에 포함되는지 검사
    return null;
  }

  if (resolved.scheme == 'http') { // HTTP 프로토콜인 경우 HTTPS로 자동 변경
    resolved = resolved.replace(scheme: 'https');
  }

  if (resolved.scheme != 'https' || // HTTPS가 아니거나 사용자 정보/비표준 포트가 포함된 주소 제외
      resolved.userInfo.isNotEmpty ||
      (resolved.hasPort && resolved.port != 443)) {
    return null;
  }

  return resolved; // 검증 완료된 안전한 Uri 반환
}

String _describeUrl(String raw) { // 에러 진단 메시지 작성을 위해 주소의 프로토콜 및 호스트 정보를 디버그용 문자열로 생성
  final parsed = Uri.tryParse(raw); // 주소 파싱

  final scheme = parsed?.scheme ?? ''; // 프로토콜 추출
  final host = parsed?.host ?? ''; // 호스트 추출

  return '주소: ${raw.isEmpty ? "(없음)" : raw}\n' // 주소 정보
      '프로토콜: ${scheme.isEmpty ? "(없음)" : scheme}\n' // 프로토콜 정보
      '호스트: ${host.isEmpty ? "(없음)" : host}'; // 호스트 정보
}

// =============================================================================
// 사진 정보 모델
// =============================================================================

class RecipePhoto { // 검색된 요리 이미지 및 출처/라이선스 정보를 담는 모델
  final String url; // 화면에 표시할 이미지 썸네일 주소
  final String source; // 이미지 원본 페이지 주소
  final String author; // 이미지 작성자
  final String license; // 라이선스 명칭
  final String licenseUrl; // 라이선스 정보 페이지 주소

  const RecipePhoto({ // 불변 생성자
    required this.url,
    required this.source,
    required this.author,
    required this.license,
    required this.licenseUrl,
  });
}

// =============================================================================
// Wikimedia 사진 검색 서비스
// =============================================================================

class RecipePhotoService { // Wikimedia Commons API 기반 레시피 이미지 검색 서비스
  static const Set<String> _imageHosts = { // 허용할 이미지 호스트 세트
    'upload.wikimedia.org',
    'thumb.wikimedia.org', // 썸네일 호스트
    'commons.wikimedia.org',
  };

  static const Set<String> _sourceHosts = {'commons.wikimedia.org'}; // 허용할 원본 출처 호스트 세트

  final Map<String, Future<RecipePhoto?>> _cache = {}; // 동일 검색어 재요청 방지를 위한 비동기 결과 캐시 맵

  Future<RecipePhoto?> find(String query) { // 검색어로 레시피 사진을 조회하는 메인 메서드 (캐싱 지원)
    final trimmed = query.trim(); // 검색어 공백 정제
    final cacheKey = trimmed.replaceAll(RegExp(r'\s+'), ' ').toLowerCase(); // 소문자 정규화 캐시 키 생성

    return _cache.putIfAbsent(cacheKey, () => _searchWithDiagnostics(trimmed)); // 캐시 키가 있으면 기존 Future 반환, 없으면 검색 실행
  }

  void clearCache() { // 저장된 검색 캐시 전체 삭제
    _cache.clear();
  }

  Future<RecipePhoto?> _searchWithDiagnostics(String query) async { // 예외 및 진단 로그 처리를 포함한 비동기 사진 검색 메서드
    try {
      final result = await _search(query); // 메인 검색 수행

      debugPrint( // 디버그 콘솔 로깅
        '[RecipePhoto] 검색 성공\n'
            '검색어: $query\n'
            '사진 주소: ${result.url}',
      );

      return result; // 결과 반환
    } on RecipePhotoException catch (error) { // 예외 로깅 후 재던지기
      debugPrint('[RecipePhoto] ${error.message}');
      rethrow;
    } on TimeoutException { // 요청 타임아웃 예외
      throw RecipePhotoException(
        '사진 검색 요청이 15초 안에 끝나지 않았습니다.\n\n'
            '검색어: $query\n\n'
            '인터넷 연결 또는 Wikimedia 서버 응답 지연을 확인하세요.',
      );
    } on http.ClientException catch (error) { // 클라이언트 네트워크 오류 예외
      throw RecipePhotoException(
        'Wikimedia 검색 서버에 연결하지 못했습니다.\n\n'
            '검색어: $query\n'
            '오류: ${error.message}\n\n'
            '인터넷 연결과 앱의 인터넷 권한을 확인하세요.\n'
            '웹 실행 중이라면 브라우저 개발자 도구에서 '
            '네트워크·CORS 오류도 확인하세요.',
      );
    } on FormatException catch (error) { // JSON 포맷 해독 오류 예외
      throw RecipePhotoException(
        'Wikimedia 검색 응답을 해석하지 못했습니다.\n\n'
            '설명: ${error.message}',
      );
    } catch (error) { // 기타 예상치 못한 에러
      throw RecipePhotoException(
        '사진 검색 중 예상하지 못한 오류가 발생했습니다.\n\n'
            '오류 종류: ${error.runtimeType}\n'
            '내용: $error',
      );
    }
  }

  Future<RecipePhoto> _search(String query) async { // Wikimedia Commons API 호출 및 사진 결과 정제 알고리즘
    if (query.isEmpty) { // 검색어가 비어 있는 경우
      throw const RecipePhotoException(
        'AI 추천 결과의 imageQuery가 비어 있습니다.\n\n'
            '사진 검색어가 없어 요청하지 않았습니다.',
      );
    }

    final uri = Uri.https('commons.wikimedia.org', '/w/api.php', { // API 요청 GET Uri 생성
      'action': 'query',
      'format': 'json',
      'formatversion': '2',
      'origin': '*',
      'generator': 'search',
      'gsrsearch': '$query filetype:bitmap', // 비트맵 이미지 파일 한정 검색
      'gsrnamespace': '6', // 파일 이름공간
      'gsrlimit': '5', // 검색 결과 상위 5개 한정
      'prop': 'imageinfo',
      'iiprop': 'url|extmetadata',
      'iiurlwidth': '500', // 썸네일 너비 500px 요청
    });

    final response = await http.get(uri).timeout(const Duration(seconds: 15)); // GET 요청 및 15초 타임아웃 적용

    if (response.statusCode != 200) { // HTTP 200 성공 상태가 아닌 경우
      throw RecipePhotoException(
        'Wikimedia 검색 요청이 실패했습니다.\n\n'
            'HTTP 상태 코드: ${response.statusCode}\n'
            '검색어: $query\n\n'
            '${_httpExplanation(response.statusCode)}',
      );
    }

    final dynamic decoded = jsonDecode(utf8.decode(response.bodyBytes)); // 응답 바이트를 UTF-8 문자열로 디코딩 후 JSON 파싱

    if (decoded is! Map) { // 최상위 JSON 파싱 결과 검증
      throw const RecipePhotoException('Wikimedia 응답이 JSON 객체 형식이 아닙니다.');
    }

    final apiError = decoded['error']; // API 오류 응답 검사

    if (apiError is Map) { // API 본문 내 error 필드가 존재하는 경우
      throw RecipePhotoException(
        'Wikimedia API가 오류를 반환했습니다.\n\n'
            '오류 코드: ${apiError['code'] ?? "미제공"}\n'
            '설명: ${apiError['info'] ?? "미제공"}\n'
            '검색어: $query',
      );
    }

    final queryData = decoded['query']; // 쿼리 결과 객체 추출

    if (queryData == null) { // 검색 결과가 없는 경우
      throw RecipePhotoException(
        '검색 결과가 반환되지 않았습니다.\n\n'
            '검색어: $query\n\n'
            '해당 검색 조건에 맞는 사진이 없을 수 있습니다.\n'
            '주소 차단이나 저작권 필터로 제외된 단계는 아닙니다.',
      );
    }

    if (queryData is! Map) { // 쿼리 결과 객체 형태 검증
      throw const RecipePhotoException('Wikimedia 응답의 query 형식이 예상과 다릅니다.');
    }

    final pages = queryData['pages']; // 검색된 페이지 결과 목록

    if (pages is! List) { // 결과 목록 타입 검증
      throw const RecipePhotoException('Wikimedia 응답에 예상한 사진 목록(pages)이 없습니다.');
    }

    if (pages.isEmpty) { // 결과 목록이 빈 배열인 경우
      throw RecipePhotoException(
        '사진 검색 결과가 없습니다.\n\n'
            '검색어: $query',
      );
    }

    final sorted = pages.whereType<Map>().toList() // 검색 인덱스 오름차순으로 정렬
      ..sort(
            (a, b) => ((a['index'] as num?)?.toInt() ?? 999).compareTo(
          (b['index'] as num?)?.toInt() ?? 999,
        ),
      );

    if (sorted.isEmpty) { // 정렬된 결과가 빈 경우
      throw const RecipePhotoException('검색 목록에 올바른 형식의 사진 항목이 없습니다.');
    }

    final rejected = <String>[]; // 표시 조건에서 제외된 항목들의 사유 목록

    for (final page in sorted) { // 검색된 사진 결과 항목들 순회
      final title = _readString(page['title']); // 파일 제목
      final label = title.isEmpty ? '제목 없는 결과' : title;

      final infos = page['imageinfo']; // 이미지 상세 메타데이터 정보

      if (infos is! List || infos.isEmpty || infos.first is! Map) { // 메타데이터 부재 검사
        rejected.add(
          '$label\n'
              '- 이미지 상세 정보(imageinfo)가 없습니다.',
        );
        continue;
      }

      final info = infos.first as Map;
      final metadata = info['extmetadata']; // 확장 메타데이터 맵

      String meta(String key) { // 메타데이터 내부 키값 파싱 및 텍스트 정제 보조 지역 함수
        if (metadata is! Map) return '';

        final entry = metadata[key];
        if (entry is! Map) return '';

        return _plainText(_readString(entry['value']));
      }

      final rawImageUrl = _readString(info['thumburl']); // 썸네일 주소
      final rawSourceUrl = _readString(info['descriptionurl']); // 원본 출처 주소

      final imageUri = _resolveAllowedUrl( // 이미지 Uri 검증
        rawImageUrl,
        allowedHosts: _imageHosts,
      );

      final sourceUri = _resolveAllowedUrl( // 출처 Uri 검증
        rawSourceUrl,
        allowedHosts: _sourceHosts,
      );

      final author = meta('Artist'); // 작성자
      final license = meta('LicenseShortName'); // 라이선스 명칭
      final restrictions = meta('Restrictions'); // 사용 제한 사항

      final reasons = <String>[]; // 현재 사진 제외 사유 모음

      if (imageUri == null) { // 허용되지 않은 이미지 주소
        reasons.add(
          '이미지 주소가 허용한 HTTPS Wikimedia 주소가 아닙니다.\n'
              '${_describeUrl(rawImageUrl)}',
        );
      }

      if (sourceUri == null) { // 허용되지 않은 출처 주소
        reasons.add(
          '출처 주소가 허용한 HTTPS Commons 주소가 아닙니다.\n'
              '${_describeUrl(rawSourceUrl)}',
        );
      }

      if (author.isEmpty) { // 작성자 정보 부재
        reasons.add('작성자 정보(Artist)가 없습니다.');
      }

      if (license.isEmpty) { // 라이선스 정보 부재
        reasons.add('라이선스 정보(LicenseShortName)가 없습니다.');
      }

      if (restrictions.isNotEmpty) { // 이용 제한 사항 존재
        reasons.add('제한 정보(Restrictions)가 있습니다: $restrictions');
      }

      if (reasons.isNotEmpty) { // 제외 사유가 있는 경우 기재 후 건너뜀
        rejected.add(
          '$label\n'
              '${reasons.map((reason) => "- $reason").join("\n")}',
        );
        continue;
      }

      if (imageUri != null && sourceUri != null) { // 모든 조건(보안, 라이선스, 작성자)을 충족한 경우 반환
        return RecipePhoto(
          url: imageUri.toString(),
          source: sourceUri.toString(),
          author: author,
          license: license,
          licenseUrl: meta('LicenseUrl'),
        );
      }
    }

    throw RecipePhotoException( // 조건에 맞는 사진이 하나도 없는 경우 처리
      '검색 결과 ${sorted.length}개가 모두 표시 조건에서 제외됐습니다.\n\n'
          '검색어: $query\n\n'
          '${rejected.join("\n\n")}\n\n'
          '이는 앱의 표시 조건에서 제외됐다는 뜻이며, '
          '해당 사진이 모두 저작권상 이용 불가라는 뜻은 아닙니다.',
    );
  }

  String _httpExplanation(int statusCode) { // HTTP 상태 코드에 따른 설명 문구 반환
    switch (statusCode) {
      case 403:
        return '서버가 요청을 거부했습니다. '
            '접근 정책이나 네트워크 차단 여부를 확인해야 합니다.';
      case 429:
        return '요청 횟수가 제한되었을 수 있습니다. '
            '잠시 후 다시 시도하세요.';
      case 500:
      case 502:
      case 503:
      case 504:
        return '서버 또는 중간 네트워크의 '
            '일시적인 오류일 수 있습니다.';
      default:
        return 'HTTP 상태 코드를 기준으로 '
            '네트워크와 서버 응답을 확인해야 합니다.';
    }
  }
}
