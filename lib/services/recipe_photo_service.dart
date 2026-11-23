import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

// =============================================================================
// 사진 검색 오류
// =============================================================================

class RecipePhotoException implements Exception {
  final String message;

  const RecipePhotoException(this.message);

  @override
  String toString() => message;
}

// =============================================================================
// 보조 함수
// =============================================================================

String _readString(dynamic value) {
  return value is String ? value.trim() : '';
}

String _plainText(String text) {
  return text
      .replaceAll(RegExp(r'<[^>]*>'), ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&nbsp;', ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

/// 허용된 Wikimedia 주소만 HTTPS로 사용합니다.
/// 프로토콜 생략 주소와 상대 주소도 먼저 해석합니다.
Uri? _resolveAllowedUrl(String raw, {required Set<String> allowedHosts}) {
  final text = raw.trim();

  if (text.isEmpty) return null;

  final parsed = Uri.tryParse(text);
  if (parsed == null) return null;

  var resolved = Uri.parse('https://commons.wikimedia.org/').resolveUri(parsed);

  if (!allowedHosts.contains(resolved.host.toLowerCase())) {
    return null;
  }

  if (resolved.scheme == 'http') {
    resolved = resolved.replace(scheme: 'https');
  }

  if (resolved.scheme != 'https' ||
      resolved.userInfo.isNotEmpty ||
      (resolved.hasPort && resolved.port != 443)) {
    return null;
  }

  return resolved;
}

String _describeUrl(String raw) {
  final parsed = Uri.tryParse(raw);

  final scheme = parsed?.scheme ?? '';
  final host = parsed?.host ?? '';

  return '주소: ${raw.isEmpty ? "(없음)" : raw}\n'
      '프로토콜: ${scheme.isEmpty ? "(없음)" : scheme}\n'
      '호스트: ${host.isEmpty ? "(없음)" : host}';
}

// =============================================================================
// 사진 정보
// 기존 RecipePhotoView에서 사용하는 필드를 유지합니다.
// =============================================================================

class RecipePhoto {
  final String url;
  final String source;
  final String author;
  final String license;
  final String licenseUrl;

  const RecipePhoto({
    required this.url,
    required this.source,
    required this.author,
    required this.license,
    required this.licenseUrl,
  });
}

// =============================================================================
// Wikimedia 사진 검색
// =============================================================================

class RecipePhotoService {
  static const Set<String> _imageHosts = {
    'upload.wikimedia.org',

    // 실제 검색 응답에서 확인된 썸네일 호스트입니다.
    'thumb.wikimedia.org',

    'commons.wikimedia.org',
  };

  static const Set<String> _sourceHosts = {'commons.wikimedia.org'};

  final Map<String, Future<RecipePhoto?>> _cache = {};

  Future<RecipePhoto?> find(String query) {
    final trimmed = query.trim();
    final cacheKey = trimmed.replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

    return _cache.putIfAbsent(cacheKey, () => _searchWithDiagnostics(trimmed));
  }

  void clearCache() {
    _cache.clear();
  }

  Future<RecipePhoto?> _searchWithDiagnostics(String query) async {
    try {
      final result = await _search(query);

      debugPrint(
        '[RecipePhoto] 검색 성공\n'
        '검색어: $query\n'
        '사진 주소: ${result.url}',
      );

      return result;
    } on RecipePhotoException catch (error) {
      debugPrint('[RecipePhoto] ${error.message}');
      rethrow;
    } on TimeoutException {
      throw RecipePhotoException(
        '사진 검색 요청이 15초 안에 끝나지 않았습니다.\n\n'
        '검색어: $query\n\n'
        '인터넷 연결 또는 Wikimedia 서버 응답 지연을 확인하세요.',
      );
    } on http.ClientException catch (error) {
      throw RecipePhotoException(
        'Wikimedia 검색 서버에 연결하지 못했습니다.\n\n'
        '검색어: $query\n'
        '오류: ${error.message}\n\n'
        '인터넷 연결과 앱의 인터넷 권한을 확인하세요.\n'
        '웹 실행 중이라면 브라우저 개발자 도구에서 '
        '네트워크·CORS 오류도 확인하세요.',
      );
    } on FormatException catch (error) {
      throw RecipePhotoException(
        'Wikimedia 검색 응답을 해석하지 못했습니다.\n\n'
        '설명: ${error.message}',
      );
    } catch (error) {
      throw RecipePhotoException(
        '사진 검색 중 예상하지 못한 오류가 발생했습니다.\n\n'
        '오류 종류: ${error.runtimeType}\n'
        '내용: $error',
      );
    }
  }

  Future<RecipePhoto> _search(String query) async {
    if (query.isEmpty) {
      throw const RecipePhotoException(
        'AI 추천 결과의 imageQuery가 비어 있습니다.\n\n'
        '사진 검색어가 없어 요청하지 않았습니다.',
      );
    }

    final uri = Uri.https('commons.wikimedia.org', '/w/api.php', {
      'action': 'query',
      'format': 'json',
      'formatversion': '2',
      'origin': '*',
      'generator': 'search',
      'gsrsearch': '$query filetype:bitmap',
      'gsrnamespace': '6',
      'gsrlimit': '5',
      'prop': 'imageinfo',
      'iiprop': 'url|extmetadata',
      'iiurlwidth': '500',
    });

    final response = await http.get(uri).timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw RecipePhotoException(
        'Wikimedia 검색 요청이 실패했습니다.\n\n'
        'HTTP 상태 코드: ${response.statusCode}\n'
        '검색어: $query\n\n'
        '${_httpExplanation(response.statusCode)}',
      );
    }

    final dynamic decoded = jsonDecode(utf8.decode(response.bodyBytes));

    if (decoded is! Map) {
      throw const RecipePhotoException('Wikimedia 응답이 JSON 객체 형식이 아닙니다.');
    }

    final apiError = decoded['error'];

    if (apiError is Map) {
      throw RecipePhotoException(
        'Wikimedia API가 오류를 반환했습니다.\n\n'
        '오류 코드: ${apiError['code'] ?? "미제공"}\n'
        '설명: ${apiError['info'] ?? "미제공"}\n'
        '검색어: $query',
      );
    }

    final queryData = decoded['query'];

    if (queryData == null) {
      throw RecipePhotoException(
        '검색 결과가 반환되지 않았습니다.\n\n'
        '검색어: $query\n\n'
        '해당 검색 조건에 맞는 사진이 없을 수 있습니다.\n'
        '주소 차단이나 저작권 필터로 제외된 단계는 아닙니다.',
      );
    }

    if (queryData is! Map) {
      throw const RecipePhotoException('Wikimedia 응답의 query 형식이 예상과 다릅니다.');
    }

    final pages = queryData['pages'];

    if (pages is! List) {
      throw const RecipePhotoException('Wikimedia 응답에 예상한 사진 목록(pages)이 없습니다.');
    }

    if (pages.isEmpty) {
      throw RecipePhotoException(
        '사진 검색 결과가 없습니다.\n\n'
        '검색어: $query',
      );
    }

    final sorted = pages.whereType<Map>().toList()
      ..sort(
        (a, b) => ((a['index'] as num?)?.toInt() ?? 999).compareTo(
          (b['index'] as num?)?.toInt() ?? 999,
        ),
      );

    if (sorted.isEmpty) {
      throw const RecipePhotoException('검색 목록에 올바른 형식의 사진 항목이 없습니다.');
    }

    final rejected = <String>[];

    for (final page in sorted) {
      final title = _readString(page['title']);
      final label = title.isEmpty ? '제목 없는 결과' : title;

      final infos = page['imageinfo'];

      if (infos is! List || infos.isEmpty || infos.first is! Map) {
        rejected.add(
          '$label\n'
          '- 이미지 상세 정보(imageinfo)가 없습니다.',
        );
        continue;
      }

      final info = infos.first as Map;
      final metadata = info['extmetadata'];

      String meta(String key) {
        if (metadata is! Map) return '';

        final entry = metadata[key];
        if (entry is! Map) return '';

        return _plainText(_readString(entry['value']));
      }

      final rawImageUrl = _readString(info['thumburl']);
      final rawSourceUrl = _readString(info['descriptionurl']);

      final imageUri = _resolveAllowedUrl(
        rawImageUrl,
        allowedHosts: _imageHosts,
      );

      final sourceUri = _resolveAllowedUrl(
        rawSourceUrl,
        allowedHosts: _sourceHosts,
      );

      final author = meta('Artist');
      final license = meta('LicenseShortName');
      final restrictions = meta('Restrictions');

      final reasons = <String>[];

      if (imageUri == null) {
        reasons.add(
          '이미지 주소가 허용한 HTTPS Wikimedia 주소가 아닙니다.\n'
          '${_describeUrl(rawImageUrl)}',
        );
      }

      if (sourceUri == null) {
        reasons.add(
          '출처 주소가 허용한 HTTPS Commons 주소가 아닙니다.\n'
          '${_describeUrl(rawSourceUrl)}',
        );
      }

      if (author.isEmpty) {
        reasons.add('작성자 정보(Artist)가 없습니다.');
      }

      if (license.isEmpty) {
        reasons.add('라이선스 정보(LicenseShortName)가 없습니다.');
      }

      if (restrictions.isNotEmpty) {
        reasons.add('제한 정보(Restrictions)가 있습니다: $restrictions');
      }

      if (reasons.isNotEmpty) {
        rejected.add(
          '$label\n'
          '${reasons.map((reason) => "- $reason").join("\n")}',
        );
        continue;
      }

      if (imageUri != null && sourceUri != null) {
        return RecipePhoto(
          url: imageUri.toString(),
          source: sourceUri.toString(),
          author: author,
          license: license,
          licenseUrl: meta('LicenseUrl'),
        );
      }
    }

    throw RecipePhotoException(
      '검색 결과 ${sorted.length}개가 모두 표시 조건에서 제외됐습니다.\n\n'
      '검색어: $query\n\n'
      '${rejected.join("\n\n")}\n\n'
      '이는 앱의 표시 조건에서 제외됐다는 뜻이며, '
      '해당 사진이 모두 저작권상 이용 불가라는 뜻은 아닙니다.',
    );
  }

  String _httpExplanation(int statusCode) {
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
