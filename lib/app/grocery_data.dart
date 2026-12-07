part of 'smart_grocery_app.dart'; // smart_grocery_app.dart의 파트 파일 지정

// =============================================================================
// 공통 보조 함수
// =============================================================================

int _idSequence = 0; // 마이크로초와 조합하여 유일 ID를 생성하기 위한 시퀀스 카운터

String newId() { // 현재 시각 마이크로초와 시퀀스를 조합해 중복 없는 고유 ID 생성
  return '${DateTime.now().microsecondsSinceEpoch}_${_idSequence++}'; // ID 문자열 반환 및 시퀀스 증가
}

DateTime calendarDay(DateTime date) { // 시·분·초를 제외하고 연·월·일만 추출한 UTC 날짜 객체 생성
  return DateTime.utc(date.year, date.month, date.day); // UTC 기준 연월일 반환
}

String formatDate(DateTime date) { // 날짜를 'YYYY.MM.DD' 형식으로 포맷팅하는 함수
  final month = date.month.toString().padLeft(2, '0'); // 월을 2자리 문자열로 지정
  final day = date.day.toString().padLeft(2, '0'); // 일을 2자리 문자열로 지정
  return '${date.year}.$month.$day'; // 포맷 완료된 날짜 문자열 반환
}

String normalizeName(String name) { // 식재료 비교를 위해 중간 공백을 제거하고 소문자로 표준화
  return name.replaceAll(RegExp(r'\s+'), '').toLowerCase(); // 공백 제거 및 소문자 변환
}

String errorMessage(Object error) { // 예외 객체에서 'Exception: ' 문구를 제외하고 오류 설명만 추출
  return error.toString().replaceFirst('Exception: ', ''); // 문자열 변환 후 정제
}

Map<String, dynamic> jsonMap(dynamic value) { // dynamic 파싱 결과를 Map<String, dynamic> 타입으로 검증 및 형변환
  if (value is! Map) { // Map 객체가 아닌 경우 예외 처리
    throw const FormatException('저장 데이터 형식이 올바르지 않습니다.');
  }
  return Map<String, dynamic>.from(value); // 안전한 타입 맵 반환
}

DateTime? readDate(dynamic value) { // 문자열날짜 데이터를 안전하게 DateTime으로 변환 (null 대응)
  if (value == null) return null; // 값이 없으면 null 반환
  return DateTime.parse(value as String); // ISO8601 문자열을 DateTime으로 파싱
}

List<String> splitTip(String tip) { // 줄바꿈과 불릿 기호(-, •)를 제거하여 팁 문장 배열로 분리
  return tip
      .split(RegExp(r'[\r\n]+')) // 줄바꿈 기호 기준 분할
      .map((line) => line.replaceFirst(RegExp(r'^\s*[-•]\s*'), '').trim()) // 불릿 기호 및 여백 정제
      .where((line) => line.isNotEmpty) // 빈 문장 제외
      .toList(); // 리스트 변환 반환
}

bool isPositiveAmount(String value) { // 입력값이 양의 숫자 또는 양의 분수(예: '1/2')인지 검증
  final text = value.trim(); // 공백 제거
  final number = double.tryParse(text); // 소수 숫자 변환 시도

  if (number != null) { // 숫자 파싱 성공 시
    return number.isFinite && number > 0; // 양수 유효성 판별
  }

  final fraction = RegExp(r'^(\d+)\s*/\s*(\d+)$').firstMatch(text); // '분자/분모' 분수 패턴 검사
  if (fraction == null) return false; // 정규식 미일치 시 false

  final numerator = int.tryParse(fraction.group(1)!); // 분자 변환
  final denominator = int.tryParse(fraction.group(2)!); // 분모 변환

  return numerator != null &&
      denominator != null &&
      numerator > 0 &&
      denominator > 0; // 분자·분모 모두 양수인 분수 판별
}

void showMessage(BuildContext context, String message) { // 스낵바를 통해 스크린 하단에 안내 메시지 표시
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message), behavior: SnackBarBehavior.floating), // 플로팅 스타일 스낵바
  );
}

Future<void> openExternalSearch(BuildContext context, Uri uri) async { // 외부 웹 브라우저나 앱으로 링크 실행
  final launched = await launchUrl(uri, mode: LaunchMode.externalApplication); // 외부 브라우저 오픈

  if (!launched && context.mounted) { // 열기 실패 시 안내 팝업
    showMessage(context, '외부 브라우저나 앱을 열 수 없습니다.');
  }
}

Future<bool> runAction( // 비동기 작업 실행 및 성공/실패 메시지·예외 처리를 공통 담당하는 위퍼 함수
    BuildContext context,
    Future<void> Function() action, {
      String? successMessage,
    }) async {
  try {
    await action(); // 비동기 전달 액션 실행

    if (context.mounted && successMessage != null) { // 성공 시 성공 메시지 팝업
      showMessage(context, successMessage);
    }

    return true; // 작업 정상 완료
  } catch (error) {
    if (context.mounted) { // 에러 발생 시 예외 메시지 출력
      showMessage(context, errorMessage(error));
    }
    return false; // 작업 실패 반환
  }
}

Future<bool> confirmDelete( // 삭제 승인 여부를 묻는 공통 확인 알림창 호출 함수
    BuildContext context, {
      required String title, // 알림창 타이틀
      required String description, // 상세 설명 문구
    }) async {
  final result = await showDialog<bool>( // 확인 다이얼로그 호출
    context: context,
    builder: (dialogContext) {
      return AlertDialog( // 머티리얼 경고창
        title: Text(title),
        content: Text(description),
        actions: [
          TextButton( // 취소 버튼
            onPressed: () => Navigator.pop(dialogContext, false), // false 반환
            child: const Text('취소'),
          ),
          TextButton( // 삭제 진행 버튼
            onPressed: () => Navigator.pop(dialogContext, true), // true 반환
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent), // 빨간색 강조
            child: const Text('삭제'),
          ),
        ],
      );
    },
  );

  return result == true; // 삭제 동의 여부 bool 반환
}

Future<DateTime?> pickAppDate( // 머티리얼 데이트 피커를 호출하여 날짜 선택값을 반환하는 함수
    BuildContext context, {
      DateTime? initial, // 초기 날짜
      String helpText = '날짜 선택', // 가이드 텍스트
    }) {
  final now = DateTime.now(); // 현재 시간
  final first = DateTime(now.year - 30); // 선택 최저 한도 (30년 전)
  final last = DateTime(now.year + 30, 12, 31); // 선택 최대 한도 (30년 후)

  var selected = initial ?? now; // 초기 지정값 설정

  if (selected.isBefore(first) || selected.isAfter(last)) { // 범위를 벗어나면 현재 날짜로 원복
    selected = now;
  }

  return showDatePicker( // 데이트 피커 오픈
    context: context,
    initialDate: selected,
    firstDate: first,
    lastDate: last,
    helpText: helpText,
    cancelText: '취소',
    confirmText: '확인',
  );
}

Widget surface({ // 공통 흰색 둥근 카드 패널을 생성하는 래퍼 위젯
  required Widget child,
  EdgeInsets padding = const EdgeInsets.all(18), // 기본 안쪽 여백
}) {
  return Container( // 디자인 패널 컨테이너
    padding: padding,
    decoration: BoxDecoration(
      color: Colors.white, // 흰색 배경
      borderRadius: BorderRadius.circular(22), // 모서리 라운딩 22
      border: Border.all(color: const Color(0xFFEDF0F2)), // 흐린 회색 테두리
    ),
    child: child,
  );
}

// =============================================================================
// 장보기 데이터 모델
// =============================================================================

class ShoppingEntry { // 장보기 목록 내부 개별 품목 데이터 모델
  final String id; // 품목 고유 ID
  final String name; // 품목 명칭
  final String quantity; // 수량/용량 단위 문자열
  final String category; // 식재료 카테고리
  final String memo; // 품목 관련 메모

  bool checked; // 구매 완료 체크 상태
  bool registered; // 냉장고에 등록 반영되었는지 여부
  DateTime? purchasedAt; // 구매 일시

  ShoppingEntry({ // 생성자
    required this.id,
    required this.name,
    this.quantity = '',
    this.category = '기타',
    this.memo = '',
    this.checked = false,
    this.registered = false,
    this.purchasedAt,
  });

  Map<String, dynamic> toJson() { // JSON 저장용 Map 변환 메서드
    return {
      'id': id,
      'name': name,
      'quantity': quantity,
      'category': category,
      'memo': memo,
      'checked': checked,
      'registered': registered,
      'purchasedAt': purchasedAt?.toIso8601String(), // 날짜 ISO8601 변환
    };
  }

  factory ShoppingEntry.fromJson(Map<String, dynamic> json) { // JSON Map 기반 팩토리 직렬화 생성자
    final wasTransferred = json['transferred'] as bool? ?? false; // 구 버전 데이터 호환용 이관 상태 값

    return ShoppingEntry(
      id: json['id'] as String,
      name: json['name'] as String,
      quantity: json['quantity'] as String? ?? '',
      category: json['category'] as String? ?? '기타',
      memo: json['memo'] as String? ?? '',
      checked: (json['checked'] as bool? ?? false) || wasTransferred,
      registered: json['registered'] as bool? ?? wasTransferred,
      purchasedAt: readDate(json['purchasedAt']), // 구매일 날짜 변환
    );
  }
}

class ShoppingGroup { // 장보기 그룹(리스트) 전체 모델
  final String id; // 그룹 ID
  String name; // 그룹 이름
  DateTime? plannedDate; // 장보기 예정일
  bool fridgeEnabled; // 냉장고 연동 및 추천 반영 활성 여부
  final List<ShoppingEntry> entries; // 그룹 내 품목 리스트

  ShoppingGroup({ // 생성자
    required this.id,
    required this.name,
    this.plannedDate,
    this.fridgeEnabled = false,
    List<ShoppingEntry>? entries,
  }) : entries = entries ?? []; // 전달값이 없으면 빈 리스트로 초기화

  int get checkedCount { // 구매 체크 완료된 품목 수 계산 getter
    return entries.where((entry) => entry.checked).length;
  }

  int get pendingCount { // 구매 체크는 되었으나 아직 냉장고 반영이 안 된 대기 품목 수
    return entries.where((entry) => entry.checked && !entry.registered).length;
  }

  Map<String, dynamic> toJson() { // 저장용 Map 변환
    return {
      'id': id,
      'name': name,
      'plannedDate': plannedDate?.toIso8601String(),
      'fridgeEnabled': fridgeEnabled,
      'entries': entries.map((entry) => entry.toJson()).toList(), // 하위 항목 맵핑
    };
  }

  factory ShoppingGroup.fromJson(Map<String, dynamic> json) { // 역직렬화 생성자
    final entries = (json['entries'] as List? ?? [])
        .map((entry) => ShoppingEntry.fromJson(jsonMap(entry)))
        .toList();

    return ShoppingGroup(
      id: json['id'] as String,
      name: json['name'] as String,
      plannedDate: readDate(json['plannedDate']),
      fridgeEnabled:
      json['fridgeEnabled'] as bool? ??
          entries.any((entry) => entry.registered), // 저장값 부재 시 냉장고 반영 항목 존재 여부로 판별
      entries: entries,
    );
  }
}

// =============================================================================
// 냉장고 데이터 모델
// =============================================================================

class FoodItem { // 냉장고에 보유 중인 식재료 개별 모델
  final String id; // 식재료 고유 ID
  final String name; // 식재료 이름

  String storage; // 보관 방법 (냉장/냉동/실온)
  DateTime? purchasedAt; // 구매 일자
  DateTime? expiryDate; // 예상 소비기한 / 권장 표기 일자
  bool manualExpiry; // 직접 수동 입력 여부 (true면 AI 예측으로 덮어쓰지 않음)
  String tip; // 해당 식재료 손질 및 보관 팁

  final bool basic; // 양념/기본재료 여부 (상시 보유)
  final String? sourceListId; // 출처 장보기 그룹 ID
  final String? sourceEntryId; // 출처 장보기 항목 ID

  FoodItem({ // 생성자
    required this.id,
    required this.name,
    this.storage = '냉장',
    this.purchasedAt,
    this.expiryDate,
    this.manualExpiry = false,
    this.tip = '',
    this.basic = false,
    this.sourceListId,
    this.sourceEntryId,
  });

  int? get daysLeft { // 남은 보관 일수 계산 (오늘 기준 D-Day 계산)
    if (expiryDate == null) return null;

    return calendarDay(expiryDate!)
        .difference(calendarDay(DateTime.now()))
        .inDays; // 잔여 일수 차이 반환
  }

  String get dDayLabel { // 남은 일수에 따른 D-Day 라벨 문구 생성
    final days = daysLeft;

    if (days == null) return '날짜 미설정';
    if (days < 0) return '기준일 ${-days}일 경과'; // 경과 시 문구
    if (days == 0) return 'D-Day'; // 당일

    return 'D-$days'; // 잔여 D-Day
  }

  Map<String, dynamic> toJson() { // JSON 저장용 Map 변환
    return {
      'id': id,
      'name': name,
      'storage': storage,
      'purchasedAt': purchasedAt?.toIso8601String(),
      'expiryDate': expiryDate?.toIso8601String(),
      'manualExpiry': manualExpiry,
      'tip': tip,
      'basic': basic,
      'sourceListId': sourceListId,
      'sourceEntryId': sourceEntryId,
    };
  }

  factory FoodItem.fromJson(Map<String, dynamic> json) { // JSON 직렬화 역복원 생성자
    final id = json['id'] as String;

    return FoodItem(
      id: id,
      name: json['name'] as String,
      storage: json['storage'] as String? ?? '냉장',
      purchasedAt: readDate(json['purchasedAt']),
      expiryDate: readDate(json['expiryDate']),
      manualExpiry: json['manualExpiry'] as bool? ?? false,
      tip: json['tip'] as String? ?? '',
      basic: json['basic'] as bool? ?? id.startsWith('basic_'), // ID 접두사로 기본재료 호환 검사
      sourceListId: json['sourceListId'] as String?,
      sourceEntryId: json['sourceEntryId'] as String?,
    );
  }
}

// =============================================================================
// 요리 추천 데이터 및 검증 모델
// =============================================================================

class RecipeIngredient { // 레시피 내부 식재료 및 계량 정보 모델
  final String name; // 재료 명칭
  final String amount; // 계량 수량 (예: '2', '1/2')
  final String unit; // 계량 단위 (예: '개', '큰술')
  final String? foodId; // 매칭된 냉장고 보유 식재료 ID (없으면 null)
  final bool isMain; // 레시피상 주요 재료 여부

  const RecipeIngredient({ // 생성자
    required this.name,
    required this.amount,
    required this.unit,
    required this.foodId,
    required this.isMain,
  });

  String get amountLabel => '$amount$unit'; // 수량과 단위를 합친 표기 문자열

  factory RecipeIngredient.fromJson( // AI 추천 JSON 응답 검증 및 생성자
      Map<String, dynamic> json,
      Set<String> availableIds,
      ) {
    final name = (json['name'] ?? '').toString().trim();
    final amount = (json['amount'] ?? '').toString().trim();
    final unit = (json['unit'] ?? '').toString().trim();
    final rawId = json['foodId']?.toString().trim();
    final isMain = json['isMain'];

    if (name.isEmpty ||
        unit.isEmpty ||
        !isPositiveAmount(amount) ||
        isMain is! bool) { // 필수 항목 수량 및 형식 검증
      throw const FormatException('재료 계량 정보가 올바르지 않습니다.');
    }

    final foodId = rawId == null || rawId.isEmpty ? null : rawId;

    if (foodId != null && !availableIds.contains(foodId)) { // 실제 존재하는 보유 재료 ID인지 교차 검증
      throw const FormatException('존재하지 않는 보유 재료 ID입니다.');
    }

    return RecipeIngredient(
      name: name,
      amount: amount,
      unit: unit,
      foodId: foodId,
      isMain: isMain,
    );
  }
}

class Recipe { // 추천 레시피 모델 객체
  final String name; // 요리명
  final int servings; // 인분 (예: 2인분)
  final int minutes; // 소요 시간 (분)
  final String reason; // AI 추천 사유
  final String imageQuery; // 사진 검색 키워드
  final String youtubeSearchQuery; // 유튜브 검색어
  final String chefTip; // 셰프 팁
  final List<RecipeIngredient> ingredients; // 필용 재료 목록
  final List<String> steps; // 조리 단계 목록

  const Recipe({ // 생성자
    required this.name,
    required this.servings,
    required this.minutes,
    required this.reason,
    required this.imageQuery,
    this.youtubeSearchQuery = '',
    this.chefTip = '',
    required this.ingredients,
    required this.steps,
  });

  static const _seasonings = { // 주재료 검증 시 필터링할 조미료/양념 목록
    '물',
    '소금',
    '후추',
    '설탕',
    '간장',
    '진간장',
    '국간장',
    '식초',
    '식용유',
    '올리브유',
    '참기름',
    '들기름',
    '고춧가루',
    '고추장',
    '된장',
    '굴소스',
    '케첩',
    '마요네즈',
    '맛술',
    '미림',
    '물엿',
    '올리고당',
    '다진마늘',
    '마늘',
    '깨',
    '통깨',
    '버터',
    '전분',
    '전분가루',
    '식용소금',
  };

  List<RecipeIngredient> get ownedIngredients { // 이미 보유하고 있는 주/부재료 리스트 추출
    return ingredients.where((item) => item.foodId != null).toList();
  }

  List<RecipeIngredient> get extraIngredients { // 추가로 장보기가 필요한 재료 리스트 추출
    return ingredients.where((item) => item.foodId == null).toList();
  }

  factory Recipe.fromJson(Map<String, dynamic> json, Set<String> availableIds) { // 레시피 JSON 파싱 및 유효성 검증 생성자
    final name = (json['name'] ?? '').toString().trim();
    final reason = (json['reason'] ?? '').toString().trim();

    final servings = json['servings'];
    final minutes = json['minutes'];
    final rawIngredients = json['ingredients'];
    final rawSteps = json['steps'];

    if (name.isEmpty ||
        reason.isEmpty ||
        servings is! int ||
        servings < 1 ||
        servings > 10 ||
        minutes is! int ||
        minutes < 1 ||
        minutes > 300 ||
        rawIngredients is! List ||
        rawSteps is! List) { // 필수 규격 데이터 타당성 검사
      throw const FormatException('요리 정보 형식이 올바르지 않습니다.');
    }

    final ingredients = rawIngredients
        .map((entry) => RecipeIngredient.fromJson(jsonMap(entry), availableIds))
        .toList();

    final steps = rawSteps
        .whereType<String>()
        .map((step) => step.trim())
        .where((step) => step.isNotEmpty)
        .toList();

    final mainIngredients = ingredients.where((item) { // 진짜 주재료(양념 제외) 필터링
      return item.isMain && !_seasonings.contains(normalizeName(item.name));
    }).toList();

    final names = mainIngredients
        .map((item) => normalizeName(item.name))
        .toSet();

    final ownedMainIds = mainIngredients
        .where((item) => item.foodId != null)
        .map((item) => item.foodId!)
        .toList();

    if (steps.isEmpty ||
        names.length < 2 ||
        ownedMainIds.isEmpty ||
        ownedMainIds.toSet().length != ownedMainIds.length) { // 주재료 최소 2종 및 보유 주요 재료 포함 조건 검증
      throw const FormatException('주요 재료 조건을 만족하지 않는 추천입니다.');
    }

    if (RegExp(r'(계란후라이|달걀후라이|계란프라이|달걀프라이|스크램블)')
        .hasMatch(normalizeName(name))) { // 단순 계란 요리 추천 필터링
      throw const FormatException('단순 달걀 요리는 제외합니다.');
    }

    final ytQuery = (json['youtubeSearchQuery'] ?? '').toString().trim();

    return Recipe(
      name: name,
      servings: servings,
      minutes: minutes,
      reason: reason,
      imageQuery: (json['imageQuery'] ?? '').toString().trim(),
      youtubeSearchQuery: ytQuery.isEmpty ? '$name 황금레시피' : ytQuery,
      chefTip: (json['chefTip'] ?? '').toString().trim(),
      ingredients: ingredients,
      steps: steps,
    );
  }
}

// =============================================================================
// 중앙 앱 데이터 저장소 (ChangeNotifier)
// =============================================================================

class GroceryStore extends ChangeNotifier { // 전역 상태 관리 및 SharedPreferences 로컬 데이터 저장소
  static const storageKey = 'smart_grocery_complete_v3'; // 기기 로컬 저장소 키

  final GroceryApiService ai = GroceryApiService(); // AI API 서비스 객체

  List<ShoppingGroup> groups = []; // 전체 장보기 리스트
  List<FoodItem> foods = []; // 냉장고 식재료 리스트
  List<String> allergies = []; // 사용자 등록 알레르기 리스트
  List<Recipe> recipes = []; // 추천 받은 레시피 리스트
  List recipeSources = []; // 추천 시 참고한 웹 출처 목록

  bool loading = true; // 로컬 데이터 로딩 중 상태
  bool busy = false; // 작업 수행 중 상태
  bool ready = false; // 저장소 준비 완료 여부
  bool hasRecommended = false; // 레시피 추천 완료 여부

  String? loadError; // 로드 실패 시 예외 메시지

  ShoppingGroup? findGroup(String id) { // 그룹 ID로 장보기 그룹 조회 (없으면 null)
    for (final group in groups) {
      if (group.id == id) return group;
    }
    return null;
  }

  ShoppingGroup group(String id) { // 그룹 ID로 장보기 그룹 조회 (없으면 예외)
    final result = findGroup(id);

    if (result == null) {
      throw Exception('리스트를 찾을 수 없습니다.');
    }
    return result;
  }

  FoodItem food(String id) { // ID로 특정 식재료 가져오기
    return foods.firstWhere((food) => food.id == id);
  }

  List<FoodItem> get visibleFoods { // 현재 냉장고 탭 화면에 노출할 식재료 목록 필터링
    return foods.where((food) {
      final sourceId = food.sourceListId;

      if (sourceId == null) return true; // 출처 리스트가 없으면 항상 노출

      final source = findGroup(sourceId);

      if (source == null || !source.fridgeEnabled) return false; // 출처 리스트가 없거나 연동 비활성이면 숨김

      return source.entries.any(
            (entry) =>
        entry.id == food.sourceEntryId && entry.checked && entry.registered,
      );
    }).toList();
  }

  void clearRecipes() { // 추천 받은 레시피 데이터 초기화
    recipes = [];
    recipeSources = [];
    hasRecommended = false;
  }

  void refreshDay() { // 날짜 변경 시 추천 상태 초기화 및 리스너 알림
    clearRecipes();
    notifyListeners();
  }

  Map<String, dynamic> _snapshot() { // 현재 상태를 로컬 저장용 JSON 스냅샷 Map으로 인코딩
    return {
      'schemaVersion': 3,
      'shoppingLists': groups.map((group) => group.toJson()).toList(),
      'fridge': foods.map((food) => food.toJson()).toList(),
      'allergies': List<String>.from(allergies),
    };
  }

  void _restore(Map<String, dynamic> data) { // JSON 스냅샷 Map에서 앱 내부 데이터로 복원
    groups = (data['shoppingLists'] as List? ?? [])
        .map((entry) => ShoppingGroup.fromJson(jsonMap(entry)))
        .toList();

    foods = (data['fridge'] as List? ?? [])
        .map((entry) => FoodItem.fromJson(jsonMap(entry)))
        .toList();

    allergies = List<String>.from(data['allergies'] as List? ?? []);
  }

  Future<void> _write() async { // SharedPreferences에 현재 스냅샷 저장
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString(storageKey, jsonEncode(_snapshot()));

    if (!saved) {
      throw Exception('기기에 데이터를 저장하지 못했습니다.');
    }
  }

  Future<void> load() async { // 앱 스타트업 시 기기 저장소 데이터 로드
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(storageKey);

      if (raw != null) {
        _restore(jsonMap(jsonDecode(raw))); // 데이터 복원
      } else {
        await _migrate(prefs); // 신규 또는 구버전 이관
        await _write();
      }

      ready = true;
      loadError = null;
    } catch (error) {
      ready = false;
      loadError =
      '저장 데이터를 불러오지 못했습니다.\n'
          '${errorMessage(error)}\n\n'
          '기존 데이터 보호를 위해 변경 기능을 중지했습니다.';
    } finally {
      loading = false;
      notifyListeners(); // 화면 갱신
    }
  }

  Future<void> _migrate(SharedPreferences prefs) async { // 이전 구버전 구조 데이터 마이그레이션
    final legacyRaw = prefs.getString('smart_grocery_v1');

    final legacy = legacyRaw == null
        ? <String, dynamic>{}
        : jsonMap(jsonDecode(legacyRaw));

    foods = (legacy['fridge'] as List? ?? [])
        .map((entry) => FoodItem.fromJson(jsonMap(entry)))
        .toList();

    allergies = legacy['allergies'] is List
        ? List<String>.from(legacy['allergies'] as List)
        : prefs.getStringList('smart_grocery_allergies_v1') ?? [];

    if (legacy['shoppingLists'] is List) {
      groups = (legacy['shoppingLists'] as List)
          .map((entry) => ShoppingGroup.fromJson(jsonMap(entry)))
          .toList();
    } else {
      final separate = prefs.getString('smart_grocery_shopping_lists_v1');

      if (separate != null) {
        groups = (jsonDecode(separate) as List)
            .map((entry) => ShoppingGroup.fromJson(jsonMap(entry)))
            .toList();
      } else {
        final oldItems = legacy['shopping'] as List? ?? [];

        if (oldItems.isNotEmpty) {
          groups = [
            ShoppingGroup(
              id: newId(),
              name: '기존 장보기',
              entries: oldItems.map((raw) {
                final item = jsonMap(raw);

                return ShoppingEntry(
                  id: item['id'] as String,
                  name: item['name'] as String,
                );
              }).toList(),
            ),
          ];
        }
      }
    }

    final links = <String, List<String>>{};

    for (final group in groups) {
      for (final entry in group.entries) {
        links[entry.id] = [group.id, entry.id];
        links['shopping_${entry.id}'] = [group.id, entry.id];
      }
    }

    foods = foods.map((food) {
      if (food.sourceListId != null || food.basic) return food;

      final link = links[food.id];
      if (link == null) return food;

      final data = food.toJson();
      data['sourceListId'] = link[0];
      data['sourceEntryId'] = link[1];

      return FoodItem.fromJson(data);
    }).toList();
  }

  Future<void> change(Future<void> Function() mutation) async { // 모든 상태 변경을 안전하게 롤백 지원하며 실행하는 래퍼
    if (!ready) {
      throw Exception('저장소를 사용할 수 없습니다.');
    }

    if (busy) {
      throw Exception('처리 중입니다. 잠시 후 다시 시도하세요.');
    }

    final backup = _snapshot(); // 에러 발생 대비 메모리 백업

    busy = true;
    notifyListeners();

    try {
      await mutation(); // 바인딩 액션 실행
      await _write(); // 기기 저장
      clearRecipes(); // 이전 추천 결과 리셋
    } catch (_) {
      _restore(backup); // 오류 발생 시 복구
      rethrow;
    } finally {
      busy = false;
      notifyListeners(); // 최종 상태 알림
    }
  }

  Future<void> addGroup(String name, DateTime? plannedDate, String id) { // 신규 장보기 그룹 생성
    return change(() async {
      groups.insert(
        0,
        ShoppingGroup(id: id, name: name, plannedDate: plannedDate),
      );
    });
  }

  Future<void> editGroup(String id, String name, DateTime? date) { // 장보기 그룹 정보(이름, 날짜) 수정
    return change(() async {
      final current = group(id);
      current.name = name;
      current.plannedDate = date;
    });
  }

  Future<void> duplicateGroup(String id) { // 장보기 그룹 복제
    return change(() async {
      final original = group(id);

      groups.insert(
        0,
        ShoppingGroup(
          id: newId(),
          name: '${original.name} (복사)',
          plannedDate: original.plannedDate,
          fridgeEnabled: false,
          entries: original.entries.map((entry) {
            return ShoppingEntry(
              id: newId(),
              name: entry.name,
              quantity: entry.quantity,
              category: entry.category,
              memo: entry.memo,
            );
          }).toList(),
        ),
      );
    });
  }

  Future<void> deleteGroup(String id) { // 장보기 그룹 삭제
    return change(() async {
      foods.removeWhere((food) => food.sourceListId == id);
      groups.removeWhere((group) => group.id == id);
    });
  }

  Future<void> addEntry(String groupId, ShoppingEntry entry) { // 장보기 그룹에 새 품목 추가
    return change(() async {
      group(groupId).entries.add(entry);
    });
  }

  Future<void> deleteEntry(String groupId, String entryId) { // 장보기 그룹에서 품목 삭제
    return change(() async {
      foods.removeWhere(
            (food) => food.sourceListId == groupId && food.sourceEntryId == entryId,
      );

      group(groupId).entries.removeWhere((entry) => entry.id == entryId);
    });
  }

  Future<void> checkEntry(String groupId, String entryId, bool checked) { // 품목 구매 체크 상태 토글
    return change(() async {
      final entry = group(groupId).entries
          .firstWhere((entry) => entry.id == entryId);

      entry.checked = checked;

      if (checked) {
        entry.purchasedAt ??= DateTime.now(); // 구매일 설정
      } else {
        entry.registered = false;
      }
    });
  }

  Future<void> registerGroup(String groupId) { // 장보기 리스트 체크 품목들을 냉장고에 일괄 반영
    return change(() async {
      final current = group(groupId);

      if (current.checkedCount == 0) {
        throw Exception('먼저 구매한 품목을 체크하세요.');
      }

      current.fridgeEnabled = true;

      for (final entry in current.entries) {
        if (!entry.checked) continue;

        final exists = foods.any(
              (food) =>
          food.sourceListId == current.id && food.sourceEntryId == entry.id,
        );

        if (!exists) {
          foods.add(
            FoodItem(
              id: 'shopping_${entry.id}',
              name: entry.name,
              purchasedAt: entry.purchasedAt,
              sourceListId: current.id,
              sourceEntryId: entry.id,
            ),
          );
        }

        entry.registered = true;
      }
    });
  }

  Future<void> disableGroup(String groupId) { // 장보기 그룹의 냉장고 연동 해제
    return change(() async {
      group(groupId).fridgeEnabled = false;
    });
  }

  Future<void> saveBasics(List<String> names) { // 상시 보유 기본재료 저장
    return change(() async {
      final selected = names.map(normalizeName).toSet();

      foods.removeWhere(
            (food) => food.basic && !selected.contains(normalizeName(food.name)),
      );

      final existing = foods
          .where((food) => food.basic)
          .map((food) => normalizeName(food.name))
          .toSet();

      for (final name in names) {
        if (!existing.add(normalizeName(name))) continue;

        foods.add(
          FoodItem(
            id: 'basic_${newId()}',
            name: name,
            basic: true,
            storage: '실온',
            tip:
            '제품의 개봉 후 보관 지침을 확인하고 '
                '필요하면 보관 위치를 변경하세요.',
          ),
        );
      }
    });
  }

  Future<void> saveAllergies(List<String> values) { // 사용자 알레르기 설정 저장
    return change(() async {
      allergies = List<String>.from(values);
    });
  }

  Future<void> setStorage(String id, String storage) { // 특정 식재료 보관 장소 변경
    return change(() async {
      final current = food(id);
      current.storage = storage;
      current.tip = '';

      if (!current.manualExpiry) {
        current.expiryDate = null;
      }
    });
  }

  Future<void> setExpiry(String id, DateTime date) { // 특정 식재료 날짜 수동 입력
    return change(() async {
      final current = food(id);
      current.expiryDate = date;
      current.manualExpiry = true;
    });
  }

  Future<void> deleteFood(String id) { // 냉장고 식재료 삭제
    return change(() async {
      final current = food(id);
      final source = current.sourceListId == null
          ? null
          : findGroup(current.sourceListId!);

      if (source != null) {
        for (final entry in source.entries) {
          if (entry.id == current.sourceEntryId) {
            entry.registered = false;
          }
        }
      }

      foods.removeWhere((food) => food.id == id);
    });
  }

  Future<void> estimate(String id) { // AI 식재료 보관 팁 및 예상일 산출 요청
    return change(() async {
      final current = food(id);
      final purchased = current.purchasedAt;

      if (purchased == null) {
        throw Exception('구매일이 없어 보관 기간을 추정할 수 없습니다.');
      }

      final data = await ai.request('estimate', {
        'name': current.name,
        'storage': current.storage,
        'purchasedAt': formatDate(purchased),
        'today': formatDate(DateTime.now()),
      });

      final days = data['days'] as int?;

      if (!current.manualExpiry) {
        current.expiryDate = days == null
            ? null
            : DateTime(purchased.year, purchased.month, purchased.day + days);
      }

      current.tip = (data['tips'] as List).cast<String>().join('\n');
    });
  }

  Future<void> recommend() async { // 보유 식재료 기반 AI 황금레시피 추천 요청
    if (!ready || busy) {
      throw Exception('다른 작업이 끝난 뒤 다시 시도하세요.');
    }

    final available =
    visibleFoods.where((food) {
      final days = food.daysLeft;
      return days == null || days >= 0;
    }).toList()..sort(
          (a, b) => (a.daysLeft ?? 99999).compareTo(b.daysLeft ?? 99999),
    );

    if (available.isEmpty) {
      throw Exception('추천에 활용할 냉장고 재료를 등록하세요.');
    }

    busy = true;
    notifyListeners();

    try {
      final result = await ai.request('recipes', {
        'today': formatDate(DateTime.now()),
        'allergies': List<String>.from(allergies),
        'ingredients': available.map((food) {
          return {
            'id': food.id,
            'name': food.name,
            'storage': food.storage,
            'daysLeft': food.daysLeft,
            'isBasic': food.basic,
          };
        }).toList(),
      });

      final ids = available.map((food) => food.id).toSet();
      final resultRecipes = <Recipe>[];
      final names = <String>{};

      for (final raw in result['recipes'] as List) {
        try {
          final recipe = Recipe.fromJson(jsonMap(raw), ids);

          if (names.add(normalizeName(recipe.name))) {
            resultRecipes.add(recipe);
          }

          if (resultRecipes.length == 3) break;
        } on FormatException {
          // 검증 조건 미충족 항목 제외
        }
      }

      final rawSources = result['groundingSources'];
      recipeSources = rawSources is List
          ? rawSources
          .whereType()
          .map((s) => Map<String, String>.from(s))
          .toList()
          : [];

      recipes = resultRecipes;
      hasRecommended = true;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  // ---------------------------------------------------------------------------
  // 영수증 Vision 스캔 결과 원스톱 반영
  // ---------------------------------------------------------------------------
  Future<int> applyScannedReceipt({ // 스캔된 영수증 결과를 장보기 및 냉장고 스토어에 원스톱 적용
    required String groupId,
    required DateTime purchasedAt,
    required List scannedItems,
  }) async {
    var registeredCount = 0;

    await change(() async {
      final current = group(groupId);
      current.fridgeEnabled = true;

      for (final raw in scannedItems) {
        final name = (raw['name'] ?? '').toString().trim();
        if (name.isEmpty) continue;

        final quantity = (raw['quantity'] ?? '').toString().trim();
        final category = (raw['category'] ?? '기타').toString().trim();
        final storage = (raw['storage'] ?? '냉장').toString().trim();
        final tip = (raw['tip'] ?? '').toString().trim();
        final days = raw['days'] is int ? raw['days'] as int : null;
        final matchedId = raw['matchedEntryId']?.toString().trim();

        ShoppingEntry? targetEntry;
        if (matchedId != null && matchedId.isNotEmpty) {
          for (final entry in current.entries) {
            if (entry.id == matchedId) {
              targetEntry = entry;
              break;
            }
          }
        }

        if (targetEntry == null) {
          targetEntry = ShoppingEntry(
            id: newId(),
            name: name,
            quantity: quantity,
            category: category,
            memo: '영수증 자동 인식',
            checked: true,
            registered: true,
            purchasedAt: purchasedAt,
          );
          current.entries.add(targetEntry);
        } else {
          targetEntry.checked = true;
          targetEntry.registered = true;
          targetEntry.purchasedAt = purchasedAt;
        }

        final expiryDate = days == null
            ? null
            : DateTime(
          purchasedAt.year,
          purchasedAt.month,
          purchasedAt.day + days,
        );

        foods.removeWhere(
              (f) =>
          f.sourceListId == current.id && f.sourceEntryId == targetEntry!.id,
        );

        foods.add(
          FoodItem(
            id: 'shopping_${targetEntry.id}',
            name: name,
            storage: ['냉장', '냉동', '실온'].contains(storage) ? storage : '냉장',
            purchasedAt: purchasedAt,
            expiryDate: expiryDate,
            manualExpiry: false,
            tip: tip,
            sourceListId: current.id,
            sourceEntryId: targetEntry.id,
          ),
        );

        registeredCount++;
      }
    });

    return registeredCount;
  }

  // ---------------------------------------------------------------------------
  // 요리 완료 시 자동 재고 차감 & 부족 재료 장바구니 역전송
  // ---------------------------------------------------------------------------
  Future completeRecipeCooking( // 조리 완료 시 사용된 식재료 차감 및 부족 재료 보충 장보기 리스트 자동 생성
      Recipe recipe, {
        required bool removeUsedMainFoods,
        required bool addMissingToShopping,
      }) async {
    var removedCount = 0;
    var addedShoppingCount = 0;

    await change(() async {
      if (removeUsedMainFoods) {
        final usedIds = recipe.ownedIngredients
            .where((item) => item.foodId != null)
            .map((item) => item.foodId!)
            .toSet();

        for (final id in usedIds) {
          final index = foods.indexWhere((f) => f.id == id);
          if (index == -1) continue;

          final target = foods[index];
          if (target.basic) continue; // 기본재료 제외

          if (target.sourceListId != null) {
            final source = findGroup(target.sourceListId!);
            if (source != null) {
              for (final entry in source.entries) {
                if (entry.id == target.sourceEntryId) {
                  entry.registered = false;
                }
              }
            }
          }

          foods.removeAt(index); // 재고 차감
          removedCount++;
        }
      }

      if (addMissingToShopping && recipe.extraIngredients.isNotEmpty) {
        final targetGroup = ShoppingGroup(
          id: newId(),
          name: '${recipe.name} 보충 장보기',
          plannedDate: DateTime.now(),
          entries: recipe.extraIngredients.map((item) {
            return ShoppingEntry(
              id: newId(),
              name: item.name,
              quantity: item.amountLabel,
              category: '기타',
              memo: '${recipe.name} 요리 후 자동 추가',
            );
          }).toList(),
        );
        groups.insert(0, targetGroup);
        addedShoppingCount = targetGroup.entries.length;
      }
    });

    return {
      'removed': removedCount,
      'added': addedShoppingCount,
    };
  }
}
