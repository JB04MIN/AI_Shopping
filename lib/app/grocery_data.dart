part of 'smart_grocery_app.dart';

// =============================================================================
// 공통 함수
// =============================================================================

int _idSequence = 0;

String newId() {
  return '${DateTime.now().microsecondsSinceEpoch}_${_idSequence++}';
}

DateTime calendarDay(DateTime date) {
  return DateTime.utc(date.year, date.month, date.day);
}

String formatDate(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '${date.year}.$month.$day';
}

String normalizeName(String name) {
  return name.replaceAll(RegExp(r'\s+'), '').toLowerCase();
}

String errorMessage(Object error) {
  return error.toString().replaceFirst('Exception: ', '');
}

Map<String, dynamic> jsonMap(dynamic value) {
  if (value is! Map) {
    throw const FormatException('저장 데이터 형식이 올바르지 않습니다.');
  }
  return Map<String, dynamic>.from(value);
}

DateTime? readDate(dynamic value) {
  if (value == null) return null;
  return DateTime.parse(value as String);
}

List<String> splitTip(String tip) {
  return tip
      .split(RegExp(r'[\r\n]+'))
      .map((line) => line.replaceFirst(RegExp(r'^\s*[-•]\s*'), '').trim())
      .where((line) => line.isNotEmpty)
      .toList();
}

bool isPositiveAmount(String value) {
  final text = value.trim();
  final number = double.tryParse(text);

  if (number != null) {
    return number.isFinite && number > 0;
  }

  final fraction = RegExp(r'^(\d+)\s*/\s*(\d+)$').firstMatch(text);
  if (fraction == null) return false;

  final numerator = int.tryParse(fraction.group(1)!);
  final denominator = int.tryParse(fraction.group(2)!);

  return numerator != null &&
      denominator != null &&
      numerator > 0 &&
      denominator > 0;
}

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
  );
}

Future<void> openExternalSearch(BuildContext context, Uri uri) async {
  final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!launched && context.mounted) {
    showMessage(context, '외부 브라우저나 앱을 열 수 없습니다.');
  }
}

Future<bool> runAction(
    BuildContext context,
    Future<void> Function() action, {
      String? successMessage,
    }) async {
  try {
    await action();

    if (context.mounted && successMessage != null) {
      showMessage(context, successMessage);
    }

    return true;
  } catch (error) {
    if (context.mounted) {
      showMessage(context, errorMessage(error));
    }
    return false;
  }
}

Future<bool> confirmDelete(
    BuildContext context, {
      required String title,
      required String description,
    }) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: Text(title),
        content: Text(description),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            child: const Text('삭제'),
          ),
        ],
      );
    },
  );

  return result == true;
}

Future<DateTime?> pickAppDate(
    BuildContext context, {
      DateTime? initial,
      String helpText = '날짜 선택',
    }) {
  final now = DateTime.now();
  final first = DateTime(now.year - 30);
  final last = DateTime(now.year + 30, 12, 31);

  var selected = initial ?? now;

  if (selected.isBefore(first) || selected.isAfter(last)) {
    selected = now;
  }

  return showDatePicker(
    context: context,
    initialDate: selected,
    firstDate: first,
    lastDate: last,
    helpText: helpText,
    cancelText: '취소',
    confirmText: '확인',
  );
}

Widget surface({
  required Widget child,
  EdgeInsets padding = const EdgeInsets.all(18),
}) {
  return Container(
    padding: padding,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: const Color(0xFFEDF0F2)),
    ),
    child: child,
  );
}

// =============================================================================
// 장보기 데이터
// =============================================================================

class ShoppingEntry {
  final String id;
  final String name;
  final String quantity;
  final String category;
  final String memo;

  bool checked;
  bool registered;
  DateTime? purchasedAt;

  ShoppingEntry({
    required this.id,
    required this.name,
    this.quantity = '',
    this.category = '기타',
    this.memo = '',
    this.checked = false,
    this.registered = false,
    this.purchasedAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'quantity': quantity,
      'category': category,
      'memo': memo,
      'checked': checked,
      'registered': registered,
      'purchasedAt': purchasedAt?.toIso8601String(),
    };
  }

  factory ShoppingEntry.fromJson(Map<String, dynamic> json) {
    final wasTransferred = json['transferred'] as bool? ?? false;

    return ShoppingEntry(
      id: json['id'] as String,
      name: json['name'] as String,
      quantity: json['quantity'] as String? ?? '',
      category: json['category'] as String? ?? '기타',
      memo: json['memo'] as String? ?? '',
      checked: (json['checked'] as bool? ?? false) || wasTransferred,
      registered: json['registered'] as bool? ?? wasTransferred,
      purchasedAt: readDate(json['purchasedAt']),
    );
  }
}

class ShoppingGroup {
  final String id;
  String name;
  DateTime? plannedDate;
  bool fridgeEnabled;
  final List<ShoppingEntry> entries;

  ShoppingGroup({
    required this.id,
    required this.name,
    this.plannedDate,
    this.fridgeEnabled = false,
    List<ShoppingEntry>? entries,
  }) : entries = entries ?? [];

  int get checkedCount {
    return entries.where((entry) => entry.checked).length;
  }

  int get pendingCount {
    return entries.where((entry) => entry.checked && !entry.registered).length;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'plannedDate': plannedDate?.toIso8601String(),
      'fridgeEnabled': fridgeEnabled,
      'entries': entries.map((entry) => entry.toJson()).toList(),
    };
  }

  factory ShoppingGroup.fromJson(Map<String, dynamic> json) {
    final entries = (json['entries'] as List? ?? [])
        .map((entry) => ShoppingEntry.fromJson(jsonMap(entry)))
        .toList();

    return ShoppingGroup(
      id: json['id'] as String,
      name: json['name'] as String,
      plannedDate: readDate(json['plannedDate']),
      fridgeEnabled:
      json['fridgeEnabled'] as bool? ??
          entries.any((entry) => entry.registered),
      entries: entries,
    );
  }
}

// =============================================================================
// 냉장고 데이터
// =============================================================================

class FoodItem {
  final String id;
  final String name;

  String storage;
  DateTime? purchasedAt;
  DateTime? expiryDate;
  bool manualExpiry;
  String tip;

  final bool basic;
  final String? sourceListId;
  final String? sourceEntryId;

  FoodItem({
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

  int? get daysLeft {
    if (expiryDate == null) return null;

    return calendarDay(expiryDate!)
        .difference(calendarDay(DateTime.now()))
        .inDays;
  }

  String get dDayLabel {
    final days = daysLeft;

    if (days == null) return '날짜 미설정';
    if (days < 0) return '기준일 ${-days}일 경과';
    if (days == 0) return 'D-Day';

    return 'D-$days';
  }

  Map<String, dynamic> toJson() {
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

  factory FoodItem.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String;

    return FoodItem(
      id: id,
      name: json['name'] as String,
      storage: json['storage'] as String? ?? '냉장',
      purchasedAt: readDate(json['purchasedAt']),
      expiryDate: readDate(json['expiryDate']),
      manualExpiry: json['manualExpiry'] as bool? ?? false,
      tip: json['tip'] as String? ?? '',
      basic: json['basic'] as bool? ?? id.startsWith('basic_'),
      sourceListId: json['sourceListId'] as String?,
      sourceEntryId: json['sourceEntryId'] as String?,
    );
  }
}

// =============================================================================
// 요리 추천 데이터 및 검증
// =============================================================================

class RecipeIngredient {
  final String name;
  final String amount;
  final String unit;
  final String? foodId;
  final bool isMain;

  const RecipeIngredient({
    required this.name,
    required this.amount,
    required this.unit,
    required this.foodId,
    required this.isMain,
  });

  String get amountLabel => '$amount$unit';

  factory RecipeIngredient.fromJson(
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
        isMain is! bool) {
      throw const FormatException('재료 계량 정보가 올바르지 않습니다.');
    }

    final foodId = rawId == null || rawId.isEmpty ? null : rawId;

    if (foodId != null && !availableIds.contains(foodId)) {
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

class Recipe {
  final String name;
  final int servings;
  final int minutes;
  final String reason;
  final String imageQuery;
  final String youtubeSearchQuery;
  final String chefTip;
  final List<RecipeIngredient> ingredients;
  final List<String> steps;

  const Recipe({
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

  static const _seasonings = {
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

  List<RecipeIngredient> get ownedIngredients {
    return ingredients.where((item) => item.foodId != null).toList();
  }

  List<RecipeIngredient> get extraIngredients {
    return ingredients.where((item) => item.foodId == null).toList();
  }

  factory Recipe.fromJson(Map<String, dynamic> json, Set<String> availableIds) {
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
        rawSteps is! List) {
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

    final mainIngredients = ingredients.where((item) {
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
        ownedMainIds.toSet().length != ownedMainIds.length) {
      throw const FormatException('주요 재료 조건을 만족하지 않는 추천입니다.');
    }

    if (RegExp(r'(계란후라이|달걀후라이|계란프라이|달걀프라이|스크램블)')
        .hasMatch(normalizeName(name))) {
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
// 앱 데이터 저장소
// =============================================================================

class GroceryStore extends ChangeNotifier {
  static const storageKey = 'smart_grocery_complete_v3';

  final GroceryApiService ai = GroceryApiService();

  List<ShoppingGroup> groups = [];
  List<FoodItem> foods = [];
  List<String> allergies = [];
  List<Recipe> recipes = [];
  List recipeSources = [];

  bool loading = true;
  bool busy = false;
  bool ready = false;
  bool hasRecommended = false;

  String? loadError;

  ShoppingGroup? findGroup(String id) {
    for (final group in groups) {
      if (group.id == id) return group;
    }
    return null;
  }

  ShoppingGroup group(String id) {
    final result = findGroup(id);

    if (result == null) {
      throw Exception('리스트를 찾을 수 없습니다.');
    }
    return result;
  }

  FoodItem food(String id) {
    return foods.firstWhere((food) => food.id == id);
  }

  List<FoodItem> get visibleFoods {
    return foods.where((food) {
      final sourceId = food.sourceListId;

      if (sourceId == null) return true;

      final source = findGroup(sourceId);

      if (source == null || !source.fridgeEnabled) return false;

      return source.entries.any(
            (entry) =>
        entry.id == food.sourceEntryId && entry.checked && entry.registered,
      );
    }).toList();
  }

  void clearRecipes() {
    recipes = [];
    recipeSources = [];
    hasRecommended = false;
  }

  void refreshDay() {
    clearRecipes();
    notifyListeners();
  }

  Map<String, dynamic> _snapshot() {
    return {
      'schemaVersion': 3,
      'shoppingLists': groups.map((group) => group.toJson()).toList(),
      'fridge': foods.map((food) => food.toJson()).toList(),
      'allergies': List<String>.from(allergies),
    };
  }

  void _restore(Map<String, dynamic> data) {
    groups = (data['shoppingLists'] as List? ?? [])
        .map((entry) => ShoppingGroup.fromJson(jsonMap(entry)))
        .toList();

    foods = (data['fridge'] as List? ?? [])
        .map((entry) => FoodItem.fromJson(jsonMap(entry)))
        .toList();

    allergies = List<String>.from(data['allergies'] as List? ?? []);
  }

  Future<void> _write() async {
    final prefs = await SharedPreferences.getInstance();

    final saved = await prefs.setString(storageKey, jsonEncode(_snapshot()));

    if (!saved) {
      throw Exception('기기에 데이터를 저장하지 못했습니다.');
    }
  }

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(storageKey);

      if (raw != null) {
        _restore(jsonMap(jsonDecode(raw)));
      } else {
        await _migrate(prefs);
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
      notifyListeners();
    }
  }

  Future<void> _migrate(SharedPreferences prefs) async {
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

  Future<void> change(Future<void> Function() mutation) async {
    if (!ready) {
      throw Exception('저장소를 사용할 수 없습니다.');
    }

    if (busy) {
      throw Exception('처리 중입니다. 잠시 후 다시 시도하세요.');
    }

    final backup = _snapshot();

    busy = true;
    notifyListeners();

    try {
      await mutation();
      await _write();
      clearRecipes();
    } catch (_) {
      _restore(backup);
      rethrow;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> addGroup(String name, DateTime? plannedDate, String id) {
    return change(() async {
      groups.insert(
        0,
        ShoppingGroup(id: id, name: name, plannedDate: plannedDate),
      );
    });
  }

  Future<void> editGroup(String id, String name, DateTime? date) {
    return change(() async {
      final current = group(id);
      current.name = name;
      current.plannedDate = date;
    });
  }

  Future<void> duplicateGroup(String id) {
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

  Future<void> deleteGroup(String id) {
    return change(() async {
      foods.removeWhere((food) => food.sourceListId == id);
      groups.removeWhere((group) => group.id == id);
    });
  }

  Future<void> addEntry(String groupId, ShoppingEntry entry) {
    return change(() async {
      group(groupId).entries.add(entry);
    });
  }

  Future<void> deleteEntry(String groupId, String entryId) {
    return change(() async {
      foods.removeWhere(
            (food) => food.sourceListId == groupId && food.sourceEntryId == entryId,
      );

      group(groupId).entries.removeWhere((entry) => entry.id == entryId);
    });
  }

  Future<void> checkEntry(String groupId, String entryId, bool checked) {
    return change(() async {
      final entry = group(groupId).entries
          .firstWhere((entry) => entry.id == entryId);

      entry.checked = checked;

      if (checked) {
        entry.purchasedAt ??= DateTime.now();
      } else {
        entry.registered = false;
      }
    });
  }

  Future<void> registerGroup(String groupId) {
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

  Future<void> disableGroup(String groupId) {
    return change(() async {
      group(groupId).fridgeEnabled = false;
    });
  }

  Future<void> saveBasics(List<String> names) {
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

  Future<void> saveAllergies(List<String> values) {
    return change(() async {
      allergies = List<String>.from(values);
    });
  }

  Future<void> setStorage(String id, String storage) {
    return change(() async {
      final current = food(id);
      current.storage = storage;
      current.tip = '';

      if (!current.manualExpiry) {
        current.expiryDate = null;
      }
    });
  }

  Future<void> setExpiry(String id, DateTime date) {
    return change(() async {
      final current = food(id);
      current.expiryDate = date;
      current.manualExpiry = true;
    });
  }

  Future<void> deleteFood(String id) {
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

  Future<void> estimate(String id) {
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

  Future<void> recommend() async {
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
          // 검증 조건을 충족하지 않는 추천만 제외합니다.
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
  // 영수증 Vision 스캔 결과 원스톱 반영 (대조 -> 체크 -> 소비기한 -> 냉장고)
  // ---------------------------------------------------------------------------
  Future<int> applyScannedReceipt({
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
  // 요리 완료 시 자동 재고 차감 & 부족 재료 장바구니 역전송 (순환 루프)
  // ---------------------------------------------------------------------------
  Future completeRecipeCooking(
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
          if (target.basic) continue;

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

          foods.removeAt(index);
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
