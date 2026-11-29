import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/grocery_api_service.dart';
import '../services/recipe_photo_service.dart';
import 'app_theme.dart';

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

// =============================================================================
// 앱
// =============================================================================

class SmartGroceryApp extends StatelessWidget {
  const SmartGroceryApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '장볼래',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: const HomePage(),
    );
  }
}

// =============================================================================
// 홈
// =============================================================================

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  final GroceryStore store = GroceryStore();
  final RecipePhotoService photos = RecipePhotoService();

  int tab = 0;
  bool showBasics = false;
  DateTime lastDay = calendarDay(DateTime.now());

  String get pageTitle {
    switch (tab) {
      case 0:
        return '장바구니';
      case 1:
        return '내 냉장고';
      case 2:
        return 'AI 냉털';
      default:
        return '장볼래';
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    store.load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    store.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;

    final today = calendarDay(DateTime.now());

    if (today != lastDay) {
      lastDay = today;
      store.refreshDay();
    }
  }

  Future<void> createList() async {
    final result = await Navigator.of(context).push<GroupFormResult>(
      MaterialPageRoute(builder: (_) => const GroupFormPage()),
    );

    if (!mounted || result == null) return;

    final id = newId();

    final saved = await runAction(
      context,
          () => store.addGroup(result.name, result.date, id),
    );

    if (!mounted || !saved) return;

    openList(id);
  }

  void openList(String id) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ShoppingDetailPage(store: store, groupId: id),
      ),
    );
  }

  Future<void> openBasics() async {
    final selected = store.foods
        .where((food) => food.basic)
        .map((food) => food.name)
        .toList();

    final result = await Navigator.of(context).push<List<String>>(
      MaterialPageRoute(
        builder: (_) => SelectionPage(
          title: '기본재료 등록',
          heading: '집에 있는 기본재료를 선택해 주세요',
          description:
          '선택한 재료는 보유 재료로 등록되고\n'
              'AI 요리 추천에도 함께 활용돼요.',
          options: const [
            '간장',
            '소금',
            '설탕',
            '후추',
            '식용유',
            '올리브유',
            '참기름',
            '들기름',
            '식초',
            '고춧가루',
            '고추장',
            '된장',
            '굴소스',
            '케첩',
            '마요네즈',
            '맛술',
            '올리고당',
            '다진 마늘',
            '통깨',
            '전분',
            '밀가루',
            '버터',
          ],
          initial: selected,
          hint: '직접 추가 · 예: 액젓, 쯔유',
          saveLabel: '보유 재료 저장',
          notice:
          '실제로 보유한 재료만 등록하세요.\n'
              '보유 등록이 충분한 수량이나 섭취 안전성을 의미하지는 않아요.\n'
              '보관 위치는 등록 후 변경할 수 있어요.\n'
              '개봉 후 냉장 등 제품별 보관 지침을 우선하세요.',
        ),
      ),
    );

    if (!mounted || result == null) return;

    await runAction(
      context,
          () => store.saveBasics(result),
      successMessage: '기본재료를 저장했어요.',
    );
  }

  Future<void> openAllergies() async {
    final result = await Navigator.of(context).push<List<String>>(
      MaterialPageRoute(
        builder: (_) => SelectionPage(
          title: '알레르기 정보',
          heading: '피해야 하는 식재료를 알려주세요',
          description: '등록한 알레르기 정보를 요리 추천에 반영해요.',
          options: const [
            '난류',
            '우유',
            '메밀',
            '땅콩',
            '대두',
            '밀',
            '고등어',
            '게',
            '새우',
            '돼지고기',
            '복숭아',
            '토마토',
            '아황산류',
            '호두',
            '닭고기',
            '쇠고기',
            '오징어',
            '조개류',
            '잣',
          ],
          initial: store.allergies,
          hint: '직접 추가 · 예: 키위, 참깨',
          saveLabel: '저장하기',
          notice:
          'AI가 모든 알레르기 성분을 찾아내지는 못해요.\n'
              '제품 성분표와 제조·조리 과정의 교차접촉 가능성을 확인하세요.\n'
              '등록 정보는 기기에 저장되고 요리 추천 시 AI API로 전송돼요.',
        ),
      ),
    );

    if (!mounted || result == null) return;

    await runAction(
      context,
          () => store.saveAllergies(result),
      successMessage: '알레르기 정보를 저장했어요.',
    );
  }

  Widget shoppingView() {
    if (store.groups.isEmpty) {
      return EmptyState(
        icon: Icons.shopping_cart_outlined,
        title: '아직 장보기 리스트가 없어요',
        description: '새 리스트를 만들어 장보기를 시작하세요',
        buttonLabel: '새 리스트',
        onPressed: store.busy ? null : createList,
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 16, 22, 110),
      children: [
        const Text(
          '나의 장보기 리스트',
          style: TextStyle(
            fontSize: 23,
            fontWeight: FontWeight.w700,
            color: appTextPrimary,
          ),
        ),
        const SizedBox(height: 20),
        ...store.groups.map((group) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: surface(
              padding: EdgeInsets.zero,
              child: ListTile(
                contentPadding: const EdgeInsets.all(18),
                onTap: store.busy ? null : () => openList(group.id),
                leading: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: appMintLight,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: const Icon(
                    Icons.shopping_bag_outlined,
                    color: appGreen,
                  ),
                ),
                title: Text(
                  group.name,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    '${group.plannedDate == null ? "예정일 미설정" : "예정일 ${formatDate(group.plannedDate!)}"}\n'
                        '${group.checkedCount} / ${group.entries.length} 품목 구매 완료\n'
                        '${group.fridgeEnabled ? "냉장고 등록 활성" : "냉장고 미등록"}',
                    style: const TextStyle(
                      color: appTextSecondary,
                      height: 1.6,
                    ),
                  ),
                ),
                trailing: const Icon(Icons.chevron_right),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget fridgeActions() {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: store.busy
                ? null
                : () {
              setState(() => tab = 0);
            },
            icon: const Icon(Icons.shopping_cart_outlined),
            label: const Text('장보기 목록으로'),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: store.busy ? null : openBasics,
            icon: const Icon(Icons.inventory_2_outlined),
            label: const Text('기본재료 등록'),
          ),
        ),
      ],
    );
  }

  Future<void> editExpiry(FoodItem food) async {
    final date = await pickAppDate(
      context,
      initial: food.expiryDate,
      helpText: '제품에 표시된 소비기한',
    );

    if (!mounted || date == null) return;

    await runAction(context, () => store.setExpiry(food.id, date));
  }

  Future<void> deleteFood(FoodItem food) async {
    final confirmed = await confirmDelete(
      context,
      title: '냉장고 식재료 삭제',
      description:
      '“${food.name}” 항목을 냉장고에서 삭제할까요?\n\n'
          '연결된 장보기 품목은 리스트에 남습니다.',
    );

    if (!mounted || !confirmed) return;

    await runAction(context, () => store.deleteFood(food.id));
  }

  Widget foodCard(FoodItem food) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: surface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    food.name,
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                      color: appTextPrimary,
                    ),
                  ),
                ),
                if (food.basic)
                  const Chip(
                    label: Text('기본재료', style: TextStyle(fontSize: 11)),
                    backgroundColor: appMintLight,
                    side: BorderSide.none,
                  ),
                IconButton(
                  tooltip: '식재료 삭제',
                  onPressed: store.busy ? null : () => deleteFood(food),
                  icon: const Icon(
                    Icons.delete_outline,
                    color: appTextSecondary,
                  ),
                ),
              ],
            ),
            Text(
              food.purchasedAt == null
                  ? '보유 중 · 구매일 미등록'
                  : '구매일 ${formatDate(food.purchasedAt!)}',
              style: const TextStyle(fontSize: 12, color: appTextSecondary),
            ),
            const SizedBox(height: 14),
            Text(
              '${food.dDayLabel}'
                  '${food.expiryDate == null ? "" : " · ${formatDate(food.expiryDate!)}"}',
              style: TextStyle(
                color: (food.daysLeft ?? 1) < 0 ? Colors.redAccent : appGreen,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              food.expiryDate == null
                  ? '제품 표시 날짜와 보관 방법을 확인하세요.'
                  : food.manualExpiry
                  ? '직접 입력한 제품 표시 날짜'
                  : 'AI 예상일 · 실제 소비기한이 아닙니다',
              style: const TextStyle(fontSize: 12, color: appTextSecondary),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: ['냉장', '냉동', '실온'].map((storage) {
                return ChoiceChip(
                  label: Text(storage),
                  selected: food.storage == storage,
                  selectedColor: appMintLight,
                  onSelected: store.busy
                      ? null
                      : (_) {
                    if (food.storage == storage) return;

                    runAction(
                      context,
                          () => store.setStorage(food.id, storage),
                    );
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: store.busy ? null : () => editExpiry(food),
                  icon: const Icon(Icons.calendar_month_outlined, size: 18),
                  label: const Text('날짜 입력'),
                ),
                if (food.purchasedAt != null)
                  OutlinedButton.icon(
                    onPressed: store.busy
                        ? null
                        : () => runAction(
                      context,
                          () => store.estimate(food.id),
                      successMessage: '보관 정보를 업데이트했어요.',
                    ),
                    icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                    label: const Text('AI 보관 팁'),
                  ),
              ],
            ),
            if (food.tip.trim().isNotEmpty) ...[
              const SizedBox(height: 14),
              BulletList(items: splitTip(food.tip)),
            ],
          ],
        ),
      ),
    );
  }

  Widget fridgeView() {
    final allItems = store.visibleFoods;

    if (allItems.isEmpty) {
      return EmptyState(
        icon: Icons.kitchen_outlined,
        title: '냉장고가 아직 비어 있어요',
        description:
        '리스트에서 구매한 품목을 체크한 뒤\n'
            '냉장고에 등록을 눌러 주세요.\n\n'
            '이미 가지고 있는 양념은\n'
            '기본재료 등록에서 추가할 수 있어요.',
        footer: fridgeActions(),
      );
    }

    final regularItems = allItems.where((food) => !food.basic).toList()
      ..sort((a, b) => (a.daysLeft ?? 99999).compareTo(b.daysLeft ?? 99999));

    final basicItems = allItems.where((food) => food.basic).toList()
      ..sort((a, b) {
        final byDays = (a.daysLeft ?? 99999).compareTo(b.daysLeft ?? 99999);
        return byDays != 0 ? byDays : a.name.compareTo(b.name);
      });

    return ListView(
      padding: const EdgeInsets.all(22),
      children: [
        fridgeActions(),
        const SizedBox(height: 20),
        const SafetyNotice(),
        const SizedBox(height: 18),
        if (regularItems.isEmpty) ...[
          surface(
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: Text(
                  '장보기에서 등록한 냉장고 식재료가 아직 없어요.',
                  style: TextStyle(color: appTextSecondary, fontSize: 14),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
        ] else
          ...regularItems.map(foodCard),
        if (basicItems.isNotEmpty) ...[
          if (regularItems.isNotEmpty) const SizedBox(height: 6),
          surface(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: appMintLight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.inventory_2_outlined,
                    color: appGreen,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '기본재료 (${basicItems.length}개)',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: appTextPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        showBasics
                            ? '기본재료 목록을 접어둘 수 있어요'
                            : '펼치기를 눌러 기본재료를 확인하세요',
                        style: const TextStyle(
                          fontSize: 12,
                          color: appTextSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: () {
                    setState(() => showBasics = !showBasics);
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: appGreen,
                    backgroundColor: appMintLight,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: Icon(
                    showBasics
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    size: 20,
                  ),
                  label: Text(
                    showBasics ? '접기' : '펼치기',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          if (showBasics) ...[
            const SizedBox(height: 12),
            ...basicItems.map(foodCard),
          ],
        ],
      ],
    );
  }

  Widget recipesView() {
    final names = {for (final food in store.visibleFoods) food.id: food.name};

    return ListView(
      padding: const EdgeInsets.all(22),
      children: [
        const Text(
          '오늘은 뭐 먹을까요?',
          style: TextStyle(
            fontSize: 25,
            fontWeight: FontWeight.w700,
            color: appTextPrimary,
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          '구글 실시간 인기 황금레시피 검색과 냉장고 재료를 결합해요.',
          style: TextStyle(color: appTextSecondary, height: 1.5),
        ),
        const SizedBox(height: 20),
        surface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                store.allergies.isEmpty
                    ? '등록한 알레르기 없음'
                    : '알레르기: ${store.allergies.join(", ")}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 10),
              const Text(
                'AI가 모든 알레르기 성분을 판별하지는 못해요. \n'
                    '제품 성분표와 교차접촉 가능성을 확인하세요.',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.6,
                  color: appTextSecondary,
                ),
              ),
              TextButton(
                onPressed: store.busy ? null : openAllergies,
                child: const Text('알레르기 설정'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: store.busy
              ? null
              : () => runAction(context, store.recommend),
          icon: const Icon(Icons.auto_awesome_outlined),
          label: Text(store.hasRecommended ? '다시 추천받기' : '황금레시피 추천받기'),
        ),
        const SizedBox(height: 20),
        if (!store.hasRecommended)
          surface(
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 22),
              child: Column(
                children: [
                  Icon(
                    Icons.restaurant_menu_outlined,
                    size: 52,
                    color: appGreen,
                  ),
                  SizedBox(height: 16),
                  Text(
                    '냉장고 속 재료로 만드는 인기 황금레시피',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  SizedBox(height: 10),
                  Text(
                    '웹 레시피 검색을 바탕으로 셰프 비법, 상세 조리법,\n'
                        '유튜브·구글 레시피 바로가기까지 함께 제공해요.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: appTextSecondary, height: 1.6),
                  ),
                ],
              ),
            ),
          ),
        if (store.hasRecommended && store.recipes.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              '조건에 맞는 추천을 받지 못했어요.\n'
                  '재료를 확인한 뒤 다시 시도해 주세요.',
              textAlign: TextAlign.center,
              style: TextStyle(height: 1.6),
            ),
          ),
        ...store.recipes.map(
              (recipe) => RecipeCard(
            store: store,
            recipe: recipe,
            photo: photos.find(recipe.imageQuery),
            foodNames: names,
          ),
        ),
        if (store.recipeSources.isNotEmpty) ...[
          const SizedBox(height: 6),
          surface(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.travel_explore, size: 18, color: appGreen),
                    SizedBox(width: 6),
                    Text(
                      'AI가 참고한 웹 레시피 출처',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: appTextPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: store.recipeSources.take(5).map((source) {
                    final title = source['title'] ?? '웹 레시피';
                    final url = source['url'] ?? '';
                    return ActionChip(
                      avatar: const Icon(
                        Icons.open_in_new,
                        size: 14,
                        color: appGreen,
                      ),
                      label: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 200),
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      backgroundColor: appMintLight,
                      side: BorderSide.none,
                      onPressed: url.isEmpty
                          ? null
                          : () {
                        final uri = Uri.tryParse(url);
                        if (uri != null) {
                          openExternalSearch(context, uri);
                        }
                      },
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        const SafetyNotice(recipe: true),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final enabled = store.ready && !store.busy && !store.loading;

        return Scaffold(
          appBar: AppBar(
            toolbarHeight: 84,
            titleSpacing: 22,
            title: Text(
              pageTitle,
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                color: appTextPrimary,
                letterSpacing: -0.7,
              ),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 20),
                child: IconButton(
                  tooltip: '알레르기 설정',
                  onPressed: enabled ? openAllergies : null,
                  style: IconButton.styleFrom(
                    backgroundColor: appSoftGrey,
                    foregroundColor: appTextSecondary,
                    minimumSize: const Size(48, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: const Icon(Icons.settings_outlined, size: 27),
                ),
              ),
            ],
          ),
          body: Column(
            children: [
              if (store.busy)
                const LinearProgressIndicator(
                  minHeight: 2,
                  color: appGreen,
                  backgroundColor: appMintLight,
                ),
              Expanded(
                child: store.loading
                    ? const Center(child: CircularProgressIndicator())
                    : !store.ready
                    ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Text(
                      store.loadError ?? '불러오기 실패',
                      textAlign: TextAlign.center,
                      style: const TextStyle(height: 1.7),
                    ),
                  ),
                )
                    : tab == 0
                    ? shoppingView()
                    : tab == 1
                    ? fridgeView()
                    : recipesView(),
              ),
            ],
          ),
          floatingActionButton:
          tab == 0 && store.groups.isNotEmpty && store.ready
              ? FloatingActionButton.extended(
            onPressed: enabled ? createList : null,
            backgroundColor: appGreen,
            foregroundColor: Colors.white,
            icon: const Icon(Icons.add),
            label: const Text('새 리스트'),
          )
              : null,
          bottomNavigationBar: NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: (index) {
              setState(() => tab = index);
            },
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.shopping_cart_outlined),
                selectedIcon: Icon(Icons.shopping_cart, color: appGreen),
                label: '장보기',
              ),
              NavigationDestination(
                icon: Icon(Icons.kitchen_outlined),
                selectedIcon: Icon(Icons.kitchen, color: appGreen),
                label: '냉장고',
              ),
              NavigationDestination(
                icon: Icon(Icons.restaurant_menu_outlined),
                selectedIcon: Icon(Icons.restaurant_menu, color: appGreen),
                label: '요리 추천',
              ),
            ],
          ),
        );
      },
    );
  }
}

// =============================================================================
// 빈 화면
// =============================================================================

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final String? buttonLabel;
  final VoidCallback? onPressed;
  final Widget? footer;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.buttonLabel,
    this.onPressed,
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: constraints.maxHeight > 56
                  ? constraints.maxHeight - 56
                  : 0,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 136,
                  height: 136,
                  decoration: const BoxDecoration(
                    color: appMintLight,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 64, color: const Color(0xFF73C9A7)),
                ),
                const SizedBox(height: 32),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w700,
                    color: appTextPrimary,
                    letterSpacing: -0.6,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  description,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
                    color: appTextSecondary,
                    height: 1.7,
                  ),
                ),
                const SizedBox(height: 36),
                ?footer,
                if (buttonLabel case final label?)
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: onPressed,
                      icon: const Icon(Icons.add),
                      label: Text(label),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// =============================================================================
// 리스트 생성 / 수정
// =============================================================================

class GroupFormResult {
  final String name;
  final DateTime? date;

  const GroupFormResult({required this.name, required this.date});
}

class GroupFormPage extends StatefulWidget {
  final String? initialName;
  final DateTime? initialDate;

  const GroupFormPage({super.key, this.initialName, this.initialDate});

  @override
  State<GroupFormPage> createState() => _GroupFormPageState();
}

class _GroupFormPageState extends State<GroupFormPage> {
  late final TextEditingController nameController;
  DateTime? selectedDate;

  bool get editing => widget.initialName != null;

  @override
  void initState() {
    super.initState();
    nameController = TextEditingController(text: widget.initialName ?? '');
    selectedDate = widget.initialDate;
  }

  @override
  void dispose() {
    nameController.dispose();
    super.dispose();
  }

  Future<void> selectDate() async {
    FocusScope.of(context).unfocus();

    final result = await pickAppDate(
      context,
      initial: selectedDate,
      helpText: '장보기 예정 날짜',
    );

    if (!mounted || result == null) return;

    setState(() => selectedDate = result);
  }

  void submit() {
    final name = nameController.text.trim();
    if (name.isEmpty) return;

    Navigator.pop(context, GroupFormResult(name: name, date: selectedDate));
  }

  @override
  Widget build(BuildContext context) {
    final valid = nameController.text.trim().isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: Text(
          editing ? '리스트 수정' : '새 리스트 만들기',
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w500),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(22),
                children: [
                  const SizedBox(height: 22),
                  const Text(
                    '리스트 이름',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: nameController,
                    autofocus: true,
                    maxLength: 40,
                    decoration: const InputDecoration(
                      hintText: '이번주 장보기',
                      counterText: '',
                    ),
                    style: const TextStyle(fontSize: 18),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 30),
                  const Text(
                    '예정 날짜',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 14),
                  InkWell(
                    onTap: selectDate,
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: const Color(0xFFABB6C7)),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.calendar_month_outlined,
                            color: appGreen,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              selectedDate == null
                                  ? '날짜 선택 (선택)'
                                  : formatDate(selectedDate!),
                              style: const TextStyle(
                                fontSize: 17,
                                color: appTextSecondary,
                              ),
                            ),
                          ),
                          if (selectedDate != null)
                            IconButton(
                              tooltip: '예정일 해제',
                              onPressed: () {
                                setState(() => selectedDate = null);
                              },
                              icon: const Icon(Icons.close, size: 20),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 22),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: valid ? submit : null,
                  child: Text(editing ? '저장하기' : '만들기'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// 리스트 상세
// =============================================================================

class ShoppingDetailPage extends StatelessWidget {
  final GroceryStore store;
  final String groupId;

  const ShoppingDetailPage({
    super.key,
    required this.store,
    required this.groupId,
  });

  Future<void> scanReceiptAndRegister(BuildContext context) async {
    final current = store.findGroup(groupId);
    if (current == null) return;

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  '영수증 AI 자동 스캔',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                const Text(
                  '영수증을 찍으면 품목 대조, 구매 체크, 소비기한 산출,\n냉장고 등록까지 한 번에 처리해요.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: appTextSecondary, height: 1.5),
                ),
                const SizedBox(height: 18),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: appMintLight,
                    child: Icon(Icons.camera_alt_outlined, color: appGreen),
                  ),
                  title: const Text('카메라로 영수증 촬영'),
                  onTap: () => Navigator.pop(sheetContext, ImageSource.camera),
                ),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: appMintLight,
                    child: Icon(Icons.photo_library_outlined, color: appGreen),
                  ),
                  title: const Text('갤러리에서 영수증 선택'),
                  onTap: () => Navigator.pop(sheetContext, ImageSource.gallery),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (source == null || !context.mounted) return;

    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: source,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (picked == null || !context.mounted) return;

    showMessage(context, 'AI가 영수증을 분석하고 장보기 목록과 대조 중이에요...');

    try {
      final bytes = await picked.readAsBytes();
      final mimeType = picked.path.toLowerCase().endsWith('.png')
          ? 'image/png'
          : 'image/jpeg';

      final planned = current.entries
          .map((e) => {'id': e.id, 'name': e.name, 'quantity': e.quantity})
          .toList();

      final scanned = await store.ai.scanReceipt(
        imageBytes: bytes,
        mimeType: mimeType,
        today: formatDate(DateTime.now()).replaceAll('.', '-'),
        plannedEntries: planned,
      );

      final rawItems = (scanned['items'] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();

      if (rawItems.isEmpty) {
        if (context.mounted) showMessage(context, '영수증에서 식재료를 찾지 못했습니다.');
        return;
      }

      DateTime purchasedAt = DateTime.now();
      final rawDate = scanned['purchasedAt']?.toString();
      if (rawDate != null && rawDate.isNotEmpty) {
        purchasedAt = DateTime.tryParse(rawDate) ?? DateTime.now();
      }

      if (!context.mounted) return;

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: Text('영수증 인식 완료 (${rawItems.length}종)'),
            content: SizedBox(
              width: double.maxFinite,
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: rawItems.length,
                separatorBuilder: (_, _) => const Divider(height: 12),
                itemBuilder: (_, idx) {
                  final item = rawItems[idx];
                  final isMatched = item['matchedEntryId'] != null;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${item['name']} (${item['storage']})',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: isMatched ? appMintLight : appSoftGrey,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              isMatched ? '리스트 일치' : '신규 품목',
                              style: TextStyle(
                                fontSize: 11,
                                color: isMatched ? appGreen : appTextSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '예상 보관: ${item['days'] ?? "미정"}일 · ${item['tip'] ?? ""}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: appTextSecondary,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('취소'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('일괄 체크 & 냉장고 등록'),
              ),
            ],
          );
        },
      );

      if (confirmed != true || !context.mounted) return;

      final count = await store.applyScannedReceipt(
        groupId: groupId,
        purchasedAt: purchasedAt,
        scannedItems: rawItems,
      );

      if (context.mounted) {
        showMessage(context, '영수증 품목 $count개를 구매 체크하고 냉장고에 등록했어요!');
      }
    } catch (error) {
      if (context.mounted) {
        showMessage(context, errorMessage(error));
      }
    }
  }

  Future<void> editList(BuildContext context) async {
    final current = store.findGroup(groupId);
    if (current == null) return;

    final result = await Navigator.of(context).push<GroupFormResult>(
      MaterialPageRoute(
        builder: (_) => GroupFormPage(
          initialName: current.name,
          initialDate: current.plannedDate,
        ),
      ),
    );

    if (!context.mounted || result == null) return;

    await runAction(
      context,
          () => store.editGroup(groupId, result.name, result.date),
    );
  }

  Future<void> deleteList(BuildContext context) async {
    final current = store.findGroup(groupId);
    if (current == null) return;

    final confirmed = await confirmDelete(
      context,
      title: '리스트 삭제',
      description:
      '“${current.name}” 리스트를 삭제할까요?\n\n'
          '내부 품목과 이 리스트에서 등록한 냉장고 재료도 삭제됩니다.\n'
          '기본재료와 다른 리스트의 재료는 유지됩니다.',
    );

    if (!context.mounted || !confirmed) return;

    final success = await runAction(context, () => store.deleteGroup(groupId));

    if (context.mounted && success) {
      Navigator.pop(context);
    }
  }

  Future<void> addEntry(BuildContext context) async {
    final entry = await showModalBottomSheet<ShoppingEntry>(
      context: context,
      isScrollControlled: true,
      backgroundColor: appBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => const EntrySheet(),
    );

    if (!context.mounted || entry == null) return;

    await runAction(context, () => store.addEntry(groupId, entry));
  }

  Future<void> removeEntry(BuildContext context, ShoppingEntry entry) async {
    final confirmed = await confirmDelete(
      context,
      title: '품목 삭제',
      description:
      '“${entry.name}” 품목을 삭제할까요?\n\n'
          '이 품목으로 등록한 냉장고 항목도 삭제됩니다.',
    );

    if (!context.mounted || !confirmed) return;

    await runAction(context, () => store.deleteEntry(groupId, entry.id));
  }

  Widget progressHeader(ShoppingGroup group) {
    final total = group.entries.length;
    final checked = group.checkedCount;

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFEDF0F2))),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 46,
            height: 46,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 46,
                  height: 46,
                  child: CircularProgressIndicator(
                    value: total == 0 ? 0.0 : checked / total,
                    strokeWidth: 4,
                    backgroundColor: appSoftGrey,
                    color: appGreen,
                  ),
                ),
                Text(
                  '$checked',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  total > 0 && checked == total ? '장보기 완료' : '장보기 진행중',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$checked / $total 품목 구매 완료',
                  style: const TextStyle(color: appTextSecondary, fontSize: 14),
                ),
                if (group.plannedDate != null) ...[
                  const SizedBox(height: 5),
                  Text(
                    '예정일 ${formatDate(group.plannedDate!)}',
                    style: const TextStyle(
                      color: appTextSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget entryTile(
      BuildContext context,
      ShoppingGroup group,
      ShoppingEntry entry,
      ) {
    final String status;

    if (!entry.checked) {
      status = '구매 전';
    } else if (!group.fridgeEnabled) {
      status = '구매 완료 · 냉장고 미등록';
    } else if (!entry.registered) {
      status = '구매 완료 · 냉장고 반영 대기';
    } else {
      status = '구매 완료 · 냉장고 등록됨';
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: surface(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        child: ListTile(
          leading: Checkbox(
            value: entry.checked,
            activeColor: appGreen,
            onChanged: store.busy
                ? null
                : (checked) => runAction(
              context,
                  () => store.checkEntry(groupId, entry.id, checked ?? false),
            ),
          ),
          title: Text(
            entry.name,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: entry.checked ? appTextSecondary : appTextPrimary,
              decoration: entry.checked ? TextDecoration.lineThrough : null,
            ),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 5),
              Text(
                '${entry.category}'
                    '${entry.quantity.isEmpty ? "" : " · ${entry.quantity}"}',
              ),
              if (entry.memo.isNotEmpty) Text(entry.memo),
              const SizedBox(height: 5),
              Text(
                status,
                style: TextStyle(
                  fontSize: 12,
                  color:
                  entry.checked && entry.registered && group.fridgeEnabled
                      ? appGreen
                      : appTextSecondary,
                ),
              ),
            ],
          ),
          trailing: IconButton(
            tooltip: '품목 삭제',
            onPressed: store.busy ? null : () => removeEntry(context, entry),
            icon: const Icon(Icons.close, size: 20, color: appTextSecondary),
          ),
        ),
      ),
    );
  }

  Widget registrationPanel(BuildContext context, ShoppingGroup group) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: group.fridgeEnabled ? appMintLight : appSoftGrey,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                group.fridgeEnabled ? Icons.kitchen : Icons.kitchen_outlined,
                color: group.fridgeEnabled ? appGreen : appTextSecondary,
                size: 21,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  group.fridgeEnabled ? '냉장고 등록 활성' : '냉장고 미등록',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (group.fridgeEnabled)
                TextButton(
                  onPressed: store.busy
                      ? null
                      : () => runAction(
                    context,
                        () => store.disableGroup(groupId),
                    successMessage: '이 리스트를 냉장고와 AI 추천에서 제외했어요.',
                  ),
                  child: const Text('미등록으로 변경', style: TextStyle(fontSize: 12)),
                ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            group.fridgeEnabled
                ? '추가 체크 품목 ${group.pendingCount}개가 반영 대기 중이에요.'
                : '체크만으로는 냉장고에 들어가지 않아요.',
            style: const TextStyle(
              fontSize: 12,
              height: 1.5,
              color: appTextSecondary,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: store.busy || group.checkedCount == 0
                  ? null
                  : () => runAction(
                context,
                    () => store.registerGroup(groupId),
                successMessage: '체크한 품목을 냉장고에 반영했어요.',
              ),
              icon: const Icon(Icons.check_circle_outline, size: 20),
              label: Text(
                group.fridgeEnabled
                    ? '체크 품목 반영'
                    : '냉장고에 등록 (${group.checkedCount})',
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final group = store.findGroup(groupId);

        if (group == null) {
          return const Scaffold(backgroundColor: appBackground);
        }

        return PopScope(
          canPop: !store.busy,
          child: Scaffold(
            appBar: AppBar(
              centerTitle: true,
              title: Text(
                group.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                ),
              ),
              actions: [
                PopupMenuButton<String>(
                  enabled: !store.busy,
                  tooltip: '리스트 메뉴',
                  icon: const Icon(Icons.more_vert),
                  onSelected: (value) async {
                    switch (value) {
                      case 'edit':
                        await editList(context);
                        break;
                      case 'duplicate':
                        await runAction(
                          context,
                              () => store.duplicateGroup(groupId),
                          successMessage: '리스트를 복제했어요.',
                        );
                        break;
                      case 'delete':
                        await deleteList(context);
                        break;
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem<String>(value: 'edit', child: Text('리스트 수정')),
                    PopupMenuItem<String>(
                      value: 'duplicate',
                      child: Text('리스트 복제'),
                    ),
                    PopupMenuItem<String>(
                      value: 'delete',
                      child: Text(
                        '리스트 삭제',
                        style: TextStyle(color: Colors.redAccent),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 8),
              ],
            ),
            body: Column(
              children: [
                if (store.busy)
                  const LinearProgressIndicator(minHeight: 2, color: appGreen),
                progressHeader(group),
                Expanded(
                  child: group.entries.isEmpty
                      ? const Center(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.shopping_cart_outlined,
                            size: 72,
                            color: Color(0xFF99A9BE),
                          ),
                          SizedBox(height: 28),
                          Text(
                            '아직 추가된 품목이 없어요',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(height: 14),
                          Text(
                            '아래 버튼을 눌러 품목을 추가하세요',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: appTextSecondary),
                          ),
                        ],
                      ),
                    ),
                  )
                      : ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(bottom: 14),
                        child: Text(
                          '구매한 물건을 체크하세요.\n'
                              '냉장고 등록은 아래에서 별도로 할 수 있어요.',
                          style: TextStyle(
                            fontSize: 12,
                            color: appTextSecondary,
                            height: 1.5,
                          ),
                        ),
                      ),
                      ...group.entries.map(
                            (entry) => entryTile(context, group, entry),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            bottomNavigationBar: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    registrationPanel(context, group),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: store.busy
                                ? null
                                : () => addEntry(context),
                            icon: const Icon(Icons.add),
                            label: const Text('직접 추가'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: store.busy
                                ? null
                                : () => scanReceiptAndRegister(context),
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF202939),
                            ),
                            icon: const Icon(Icons.receipt_long_outlined),
                            label: const Text('영수증 스캔'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// =============================================================================
// 품목 추가 시트
// =============================================================================

class EntrySheet extends StatefulWidget {
  const EntrySheet({super.key});

  @override
  State<EntrySheet> createState() => _EntrySheetState();
}

class _EntrySheetState extends State<EntrySheet> {
  final nameController = TextEditingController();
  final quantityController = TextEditingController();
  final memoController = TextEditingController();

  String category = '기타';

  static const categories = [
    '채소',
    '과일',
    '육류',
    '수산물',
    '유제품',
    '가공식품',
    '양념',
    '기타',
  ];

  @override
  void dispose() {
    nameController.dispose();
    quantityController.dispose();
    memoController.dispose();
    super.dispose();
  }

  void submit() {
    final name = nameController.text.trim();
    if (name.isEmpty) return;

    Navigator.pop(
      context,
      ShoppingEntry(
        id: newId(),
        name: name,
        quantity: quantityController.text.trim(),
        category: category,
        memo: memoController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final valid = nameController.text.trim().isNotEmpty;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          22,
          14,
          22,
          MediaQuery.of(context).viewInsets.bottom + 22,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 5,
                decoration: BoxDecoration(
                  color: const Color(0xFFDDE1E6),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              '아이템 추가',
              style: TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.w800,
                color: appTextPrimary,
              ),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: nameController,
              autofocus: true,
              maxLength: 50,
              decoration: const InputDecoration(
                hintText: '품목명',
                counterText: '',
                prefixIcon: Icon(Icons.shopping_cart_outlined),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: quantityController,
                    maxLength: 30,
                    decoration: const InputDecoration(
                      hintText: '수량 (선택)',
                      counterText: '',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: category,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: '분류'),
                    items: categories.map((value) {
                      return DropdownMenuItem<String>(
                        value: value,
                        child: Text(value),
                      );
                    }).toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => category = value);
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: memoController,
              maxLength: 150,
              minLines: 1,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: '메모 (선택)',
                counterText: '',
                prefixIcon: Icon(Icons.notes_outlined),
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: valid ? submit : null,
                icon: const Icon(Icons.add),
                label: const Text('추가하기'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// 기본재료 / 알레르기 공통 선택 페이지
// =============================================================================

class SelectionPage extends StatefulWidget {
  final String title;
  final String heading;
  final String description;
  final List<String> options;
  final List<String> initial;
  final String hint;
  final String saveLabel;
  final String notice;

  const SelectionPage({
    super.key,
    required this.title,
    required this.heading,
    required this.description,
    required this.options,
    required this.initial,
    required this.hint,
    required this.saveLabel,
    required this.notice,
  });

  @override
  State<SelectionPage> createState() => _SelectionPageState();
}

class _SelectionPageState extends State<SelectionPage> {
  final controller = TextEditingController();
  late final List<String> selected;

  @override
  void initState() {
    super.initState();

    final seen = <String>{};

    selected = widget.initial
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty && seen.add(normalizeName(value)))
        .toList();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  bool contains(String value) {
    return selected.any((item) => normalizeName(item) == normalizeName(value));
  }

  void toggle(String value, bool checked) {
    setState(() {
      if (checked) {
        if (!contains(value)) selected.add(value);
      } else {
        selected.removeWhere(
              (item) => normalizeName(item) == normalizeName(value),
        );
      }
    });
  }

  void addCustom() {
    final value = controller.text.trim();

    if (value.isEmpty) return;

    if (!contains(value)) {
      setState(() => selected.add(value));
    }

    controller.clear();
  }

  void save() {
    addCustom();
    Navigator.pop(context, List<String>.from(selected));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: ListView(
        padding: const EdgeInsets.all(22),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: appMintLight,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.checklist_outlined, color: appGreen, size: 36),
                const SizedBox(height: 16),
                Text(
                  widget.heading,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    height: 1.4,
                    color: appTextPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  widget.description,
                  style: const TextStyle(color: appTextSecondary, height: 1.6),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: widget.options.map((value) {
              return FilterChip(
                label: Text(value),
                selected: contains(value),
                selectedColor: appMintLight,
                checkmarkColor: appGreen,
                onSelected: (checked) => toggle(value, checked),
              );
            }).toList(),
          ),
          const SizedBox(height: 24),
          TextField(
            controller: controller,
            maxLength: 40,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              hintText: widget.hint,
              counterText: '',
              suffixIcon: IconButton(
                tooltip: '항목 추가',
                onPressed: addCustom,
                icon: const Icon(Icons.add_circle, color: appGreen),
              ),
            ),
            onSubmitted: (_) => addCustom(),
          ),
          const SizedBox(height: 24),
          Text(
            '선택한 항목 ${selected.length}개',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          if (selected.isEmpty)
            const Text(
              '선택한 항목이 없어요.',
              style: TextStyle(color: appTextSecondary),
            ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: selected.map((value) {
              return InputChip(
                label: Text(value),
                backgroundColor: appMintLight,
                onDeleted: () => toggle(value, false),
              );
            }).toList(),
          ),
          const SizedBox(height: 26),
          Text(
            '${widget.notice}\n\n'
                '저장하지 않고 뒤로 가면 변경사항은 반영되지 않아요.',
            style: const TextStyle(
              fontSize: 12,
              color: appTextSecondary,
              height: 1.8,
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 12, 22, 20),
          child: FilledButton(onPressed: save, child: Text(widget.saveLabel)),
        ),
      ),
    );
  }
}

// =============================================================================
// 안전 안내 / 레시피 UI
// =============================================================================

class BulletList extends StatelessWidget {
  final List<String> items;

  const BulletList({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: items.map((item) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 7),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('•  ', style: TextStyle(color: appTextSecondary)),
              Expanded(
                child: Text(
                  item,
                  style: const TextStyle(height: 1.5, color: appTextSecondary),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class SafetyNotice extends StatelessWidget {
  final bool recipe;

  const SafetyNotice({super.key, this.recipe = false});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: const Color(0xFFFFF4DE),
      child: ExpansionTile(
        leading: const Icon(Icons.info_outline, color: Colors.brown),
        title: const Text(
          '섭취 전 확인',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        subtitle: const Text(
          '제품 표시 우선 · AI 날짜는 참고용',
          style: TextStyle(fontSize: 12),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        children: [
          BulletList(
            items: [
              '제품 소비기한과 보관 지침을 먼저 확인하세요.',
              'AI 예상일은 실제 소비기한이나 섭취 안전성을 보장하지 않아요.',
              '구매 전 보관 이력·개봉 여부·보관 온도에 따라 달라져요.',
              '겉모습과 냄새만으로 안전하다고 판단할 수 없어요.',
              '부패가 의심되면 사용하지 마세요. 가열로 안전해지지 않을 수 있어요.',
              if (recipe) '알레르기 성분과 조리 과정의 교차접촉 가능성을 확인하세요.',
            ],
          ),
        ],
      ),
    );
  }
}

class RecipePhotoView extends StatelessWidget {
  final Future<RecipePhoto?> photo;

  const RecipePhotoView({super.key, required this.photo});

  Future<void> showFailure(
      BuildContext context, {
        required String title,
        required String detail,
      }) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(
            child: SelectableText(
              detail,
              style: const TextStyle(fontSize: 13, height: 1.6),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () async {
                await Clipboard.setData(
                  ClipboardData(text: '$title\n\n$detail'),
                );

                if (dialogContext.mounted) {
                  showMessage(dialogContext, '실패 원인을 복사했어요.');
                }
              },
              child: const Text('내용 복사'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('닫기'),
            ),
          ],
        );
      },
    );
  }

  Widget placeholder(BuildContext context, String text, {String? detail}) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      color: appMintLight,
      padding: const EdgeInsets.all(6),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            detail == null
                ? Icons.restaurant_outlined
                : Icons.broken_image_outlined,
            color: appTextSecondary,
            size: 26,
          ),
          const SizedBox(height: 5),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11, color: appTextSecondary),
          ),
          if (detail != null)
            TextButton(
              onPressed: () =>
                  showFailure(context, title: text, detail: detail),
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 28),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                foregroundColor: Colors.deepOrange,
              ),
              child: const Text('실패 이유', style: TextStyle(fontSize: 11)),
            ),
        ],
      ),
    );
  }

  Future<void> showSource(BuildContext context, RecipePhoto result) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('사진 출처와 이용 조건'),
          content: SingleChildScrollView(
            child: SelectableText(
              '저작자: ${result.author}\n\n'
                  '이용 조건: ${result.license}\n\n'
                  '원본 페이지:\n${result.source}\n\n'
                  '라이선스 안내:\n${result.licenseUrl}\n\n'
                  'Wikimedia Commons 검색 사진으로,\n'
                  '추천 레시피의 실제 완성 모습과 다를 수 있어요.\n\n'
                  '재사용 전 원본 페이지의 이용 조건을 확인하세요.',
              style: const TextStyle(height: 1.5),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: result.source));

                if (dialogContext.mounted) {
                  showMessage(dialogContext, '출처 주소를 복사했어요.');
                }
              },
              child: const Text('주소 복사'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('닫기'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<RecipePhoto?>(
      future: photo,
      builder: (context, snapshot) {
        final completed = snapshot.connectionState == ConnectionState.done;
        final result = completed && !snapshot.hasError ? snapshot.data : null;

        final Widget imageContent;

        if (!completed) {
          imageContent = placeholder(context, '사진 검색 중');
        } else if (snapshot.hasError) {
          imageContent = placeholder(
            context,
            '사진 검색 실패',
            detail: snapshot.error.toString(),
          );
        } else if (result == null) {
          imageContent = placeholder(
            context,
            '사진 없음',
            detail:
            '사진 검색이 끝났지만 사진 정보가 없습니다.\n\n'
                '새 사진 서비스 코드가 적용되었는지 확인하고 '
                '앱을 완전히 재시작해 주세요.',
          );
        } else {
          imageContent = Image.network(
            result.url,
            fit: BoxFit.cover,
            semanticLabel: '요리 완성 예시 사진',
            loadingBuilder: (context, child, loadingProgress) {
              if (loadingProgress == null) {
                return child;
              }

              return placeholder(context, '사진 불러오는 중');
            },
            errorBuilder: (context, error, stackTrace) {
              final detail =
                  '사진 검색은 성공했지만 '
                  '이미지 파일을 불러오지 못했습니다.\n\n'
                  '오류 종류: ${error.runtimeType}\n\n'
                  '오류 내용:\n$error\n\n'
                  '이미지 주소:\n${result.url}\n\n'
                  '원본 페이지:\n${result.source}\n\n'
                  '가능한 원인에는 이미지 서버의 접근 제한, '
                  '네트워크 오류, 웹의 CORS 제한, '
                  '이미지 디코딩 실패 등이 있습니다.\n'
                  '위 오류 내용으로 실제 원인을 확인해야 합니다.';

              debugPrint('[RecipePhoto] 이미지 표시 실패\n$detail');

              return placeholder(context, '사진 로딩 실패', detail: detail);
            },
          );
        }

        return SizedBox(
          width: 108,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 100,
                width: 108,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: imageContent,
                ),
              ),
              if (result != null)
                TextButton(
                  onPressed: () => showSource(context, result),
                  child: const Text(
                    '완성 예시 · 출처',
                    style: TextStyle(fontSize: 10),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class RecipeCard extends StatelessWidget {
  final GroceryStore store;
  final Recipe recipe;
  final Future<RecipePhoto?> photo;
  final Map<String, String> foodNames;

  const RecipeCard({
    super.key,
    required this.store,
    required this.recipe,
    required this.photo,
    required this.foodNames,
  });

  Widget ingredientSection(
      String title,
      List<RecipeIngredient> ingredients, {
        required bool owned,
      }) {
    if (ingredients.isEmpty) return const SizedBox.shrink();

    final color = owned ? appGreen : Colors.deepOrange;

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(color: color, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          ...ingredients.map((ingredient) {
            final name = ingredient.foodId == null
                ? ingredient.name
                : foodNames[ingredient.foodId] ?? ingredient.name;

            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    owned
                        ? Icons.check_circle_outline
                        : Icons.add_circle_outline,
                    size: 17,
                    color: color,
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(name)),
                  const SizedBox(width: 8),
                  Text(
                    ingredient.amountLabel,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final encodedQuery = Uri.encodeComponent(recipe.youtubeSearchQuery);
    final youtubeUri = Uri.parse(
      'https://www.youtube.com/results?search_query=$encodedQuery',
    );
    final googleUri = Uri.parse(
      'https://www.google.com/search?q=$encodedQuery',
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: surface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        recipe.name,
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${recipe.servings}인분 · 약 ${recipe.minutes}분',
                        style: const TextStyle(color: appTextSecondary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                RecipePhotoView(photo: photo),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              recipe.reason,
              style: const TextStyle(color: appGreen, height: 1.5),
            ),
            if (recipe.chefTip.isNotEmpty) ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF8E7),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.tips_and_updates_outlined,
                      size: 18,
                      color: Colors.deepOrange,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '셰프 비법: ${recipe.chefTip}',
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color: appTextPrimary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const Divider(height: 24),
            ingredientSection('보유 재료', recipe.ownedIngredients, owned: true),
            ingredientSection(
              '추가 준비 재료',
              recipe.extraIngredients,
              owned: false,
            ),
            const SizedBox(height: 16),
            Text(
              '위 재료량은 ${recipe.servings}인분 전체 기준의 예시예요.\n'
                  '실제 보유량과 제품 포장지의 조리법을 확인하세요.\n'
                  '계량 기준: 1큰술 15mL · 1작은술 5mL',
              style: const TextStyle(
                fontSize: 12,
                color: appTextSecondary,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 10),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text(
                '상세 조리 방법',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              children: recipe.steps.asMap().entries.map((entry) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        radius: 12,
                        backgroundColor: appMintLight,
                        child: Text(
                          '${entry.key + 1}',
                          style: const TextStyle(fontSize: 12, color: appGreen),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          entry.value,
                          style: const TextStyle(height: 1.6),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => openExternalSearch(context, youtubeUri),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.redAccent,
                      side: const BorderSide(color: Color(0xFFFFCDD2)),
                    ),
                    icon: const Icon(Icons.play_circle_outline, size: 19),
                    label: const Text('유튜브 영상'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => openExternalSearch(context, googleUri),
                    icon: const Icon(Icons.search, size: 19),
                    label: const Text('구글 레시피'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: store.busy
                    ? null
                    : () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => HandsFreeCookingPage(
                        store: store,
                        recipe: recipe,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.mic_none_outlined),
                label: const Text('핸즈프리 AI 요리 시작'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// [신규] 핸즈프리 AI 요리 비서 (TTS + STT + Gemini Function Calling + 자동 재고 차감)
// =============================================================================

class HandsFreeCookingPage extends StatefulWidget {
  final GroceryStore store;
  final Recipe recipe;

  const HandsFreeCookingPage({
    super.key,
    required this.store,
    required this.recipe,
  });

  @override
  State<HandsFreeCookingPage> createState() => _HandsFreeCookingPageState();
}

class _HandsFreeCookingPageState extends State<HandsFreeCookingPage> {
  final FlutterTts _tts = FlutterTts();
  final SpeechToText _stt = SpeechToText();

  int _stepIndex = 0;
  bool _isListening = false;
  bool _isProcessing = false;
  String _recognizedText = '';
  String _aiStatusMessage =
      '마이크를 누르고 "다음 단계", "타이머 3분 맞춰줘", "소금 얼마나 넣어?"라고 말해보세요.';

  Timer? _countdownTimer;
  int _remainingSeconds = 0;
  String _timerLabel = '';

  @override
  void initState() {
    super.initState();
    _initVoiceAndSpeakFirst();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _tts.stop();
    _stt.stop();
    super.dispose();
  }

  Future<void> _initVoiceAndSpeakFirst() async {
    await _tts.setLanguage('ko-KR');
    await _tts.setSpeechRate(0.5);
    await _speakCurrentStep();
  }

  Future<void> _speak(String text) async {
    await _tts.stop();
    await _tts.speak(text);
  }

  Future<void> _speakCurrentStep() async {
    final stepText = widget.recipe.steps[_stepIndex];
    await _speak('${_stepIndex + 1}단계입니다. $stepText');
  }

  void _startTimer(int seconds, String label) {
    _countdownTimer?.cancel();
    setState(() {
      _remainingSeconds = seconds;
      _timerLabel = label.isEmpty ? '요리 타이머' : label;
    });

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_remainingSeconds <= 1) {
        timer.cancel();
        setState(() => _remainingSeconds = 0);
        _speak('$_timerLabel 타이머가 완료되었습니다!');
      } else {
        setState(() => _remainingSeconds--);
      }
    });
  }

  Future<void> _toggleListening() async {
    if (_isProcessing) return;

    if (_isListening) {
      await _stt.stop();
      setState(() => _isListening = false);
      if (_recognizedText.trim().isNotEmpty) {
        await _handleVoiceCommand(_recognizedText.trim());
      }
      return;
    }

    await _tts.stop();
    final available = await _stt.initialize();
    if (!available) {
      if (mounted) showMessage(context, '음성 인식을 사용할 수 없는 기기입니다.');
      return;
    }

    setState(() {
      _isListening = true;
      _recognizedText = '';
      _aiStatusMessage = '듣고 있어요... 말씀해 주세요.';
    });

    await _stt.listen(
      listenOptions: SpeechListenOptions(localeId: 'ko_KR'),
      onResult: (result) {
        setState(() => _recognizedText = result.recognizedWords);
        if (result.finalResult && _recognizedText.trim().isNotEmpty) {
          setState(() => _isListening = false);
          _handleVoiceCommand(_recognizedText.trim());
        }
      },
    );
  }

  Future<void> _handleVoiceCommand(String utterance) async {
    setState(() {
      _isProcessing = true;
      _aiStatusMessage = 'AI 비서가 명령을 분석 중이에요: "$utterance"';
    });

    try {
      final recipeContext = {
        'name': widget.recipe.name,
        'servings': widget.recipe.servings,
        'ingredients': widget.recipe.ingredients
            .map((e) => {'name': e.name, 'amount': e.amountLabel})
            .toList(),
        'steps': widget.recipe.steps,
      };

      final call = await widget.store.ai.cookAssistant(
        userUtterance: utterance,
        recipeContext: recipeContext,
        currentStepIndex: _stepIndex,
      );

      final fnName = call['functionName'] as String;
      final args = call['args'] as Map<String, dynamic>;

      if (!mounted) return;

      switch (fnName) {
        case 'next_step':
          if (_stepIndex < widget.recipe.steps.length - 1) {
            setState(() {
              _stepIndex++;
              _aiStatusMessage = '${_stepIndex + 1}단계로 이동했어요.';
            });
            await _speakCurrentStep();
          } else {
            setState(() => _aiStatusMessage = '마지막 단계입니다. 요리를 완료할까요?');
            await _speak('마지막 단계입니다. 요리를 마치셨다면 요리 완료 버튼을 눌러주세요.');
          }
          break;

        case 'prev_step':
          if (_stepIndex > 0) {
            setState(() {
              _stepIndex--;
              _aiStatusMessage = '${_stepIndex + 1}단계로 돌아왔어요.';
            });
            await _speakCurrentStep();
          } else {
            setState(() => _aiStatusMessage = '첫 번째 단계입니다.');
            await _speakCurrentStep();
          }
          break;

        case 'repeat_step':
          setState(() => _aiStatusMessage = '현재 단계를 다시 안내합니다.');
          await _speakCurrentStep();
          break;

        case 'set_timer':
          final seconds = (args['seconds'] as num?)?.toInt() ?? 60;
          final label = (args['label'] ?? '요리 타이머').toString();
          _startTimer(seconds, label);
          final min = seconds ~/ 60;
          final sec = seconds % 60;
          final timeDesc = min > 0 ? '$min분 ${sec > 0 ? "$sec초" : ""}' : '$sec초';
          setState(() => _aiStatusMessage = '$label ($timeDesc) 타이머를 시작했어요.');
          await _speak('$label $timeDesc 타이머를 시작합니다.');
          break;

        case 'answer_question':
          final answer =
          (args['spokenAnswer'] ?? '재료 목록을 확인해 주세요.').toString();
          setState(() => _aiStatusMessage = answer);
          await _speak(answer);
          break;

        case 'finish_cooking':
          await _speak('수고하셨어요! 냉장고 재고 정리를 도와드릴게요.');
          if (mounted) await _finishAndSyncInventory();
          break;
      }
    } catch (error) {
      if (mounted) {
        setState(() => _aiStatusMessage = errorMessage(error));
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _finishAndSyncInventory() async {
    var removeUsed = true;
    var addMissing = widget.recipe.extraIngredients.isNotEmpty;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('요리 완료! 재고 자동 정리'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    '요리에 사용한 냉장고 재료를 자동으로 차감하고,\n부족했던 재료는 다음 장보기 리스트에 담아둘까요?',
                    style: TextStyle(fontSize: 13, height: 1.5),
                  ),
                  const SizedBox(height: 12),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: removeUsed,
                    activeColor: appGreen,
                    title: const Text(
                      '사용한 보유 주재료 냉장고에서 차감',
                      style: TextStyle(fontSize: 14),
                    ),
                    onChanged: (v) =>
                        setDialogState(() => removeUsed = v ?? true),
                  ),
                  if (widget.recipe.extraIngredients.isNotEmpty)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: addMissing,
                      activeColor: appGreen,
                      title: Text(
                        '추가 필요 재료 ${widget.recipe.extraIngredients.length}종 장바구니 생성',
                        style: const TextStyle(fontSize: 14),
                      ),
                      onChanged: (v) =>
                          setDialogState(() => addMissing = v ?? false),
                    ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('건너뛰기'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: const Text('자동 반영하기'),
                ),
              ],
            );
          },
        );
      },
    );

    if (confirmed == true && mounted) {
      final result = await widget.store.completeRecipeCooking(
        widget.recipe,
        removeUsedMainFoods: removeUsed,
        addMissingToShopping: addMissing,
      );
      if (mounted) {
        showMessage(
          context,
          '냉장고 ${result['removed']}개 차감, 장보기 ${result['added']}개 자동 추가 완료!',
        );
      }
    }

    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final totalSteps = widget.recipe.steps.length;
    final currentStep = widget.recipe.steps[_stepIndex];

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.recipe.name),
        actions: [
          TextButton(
            onPressed: _finishAndSyncInventory,
            child: const Text(
              '요리 완료',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          children: [
            // 진행률 표시
            LinearProgressIndicator(
              value: (_stepIndex + 1) / totalSteps,
              minHeight: 6,
              borderRadius: BorderRadius.circular(8),
              color: appGreen,
              backgroundColor: appMintLight,
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'STEP ${_stepIndex + 1} / $totalSteps',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: appGreen,
                  ),
                ),
                if (_remainingSeconds > 0)
                  Chip(
                    avatar: const Icon(
                      Icons.timer_outlined,
                      size: 18,
                      color: Colors.deepOrange,
                    ),
                    label: Text(
                      '$_timerLabel ${_remainingSeconds ~/ 60}:${(_remainingSeconds % 60).toString().padLeft(2, '0')}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Colors.deepOrange,
                      ),
                    ),
                    backgroundColor: const Color(0xFFFFF4DE),
                    side: BorderSide.none,
                  ),
              ],
            ),
            const SizedBox(height: 18),
            // 현재 조리 단계 카드
            Expanded(
              child: surface(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: SingleChildScrollView(
                    child: Text(
                      currentStep,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.w700,
                        height: 1.6,
                        color: appTextPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            // AI 비서 상태 & 음성 인식 피드백 영역
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: appMintLight,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                children: [
                  if (_recognizedText.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        '🗣️ "$_recognizedText"',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: appTextPrimary,
                        ),
                      ),
                    ),
                  Text(
                    _aiStatusMessage,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      color: appTextSecondary,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            // 하단 컨트롤 (이전 / 마이크 음성 명령 / 다음)
            Row(
              children: [
                IconButton.filledTonal(
                  onPressed: _stepIndex > 0
                      ? () {
                    setState(() => _stepIndex--);
                    _speakCurrentStep();
                  }
                      : null,
                  icon: const Icon(Icons.arrow_back),
                  iconSize: 28,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _isProcessing ? null : _toggleListening,
                    style: FilledButton.styleFrom(
                      backgroundColor:
                      _isListening ? Colors.redAccent : appGreen,
                      minimumSize: const Size(0, 62),
                    ),
                    icon: Icon(_isListening ? Icons.stop : Icons.mic, size: 28),
                    label: Text(
                      _isProcessing
                          ? 'AI 명령 처리 중...'
                          : _isListening
                          ? '듣는 중 (누르면 전송)'
                          : '음성으로 AI 비서 부르기',
                      style: const TextStyle(fontSize: 16),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                IconButton.filledTonal(
                  onPressed: _stepIndex < totalSteps - 1
                      ? () {
                    setState(() => _stepIndex++);
                    _speakCurrentStep();
                  }
                      : _finishAndSyncInventory,
                  icon: Icon(
                    _stepIndex < totalSteps - 1
                        ? Icons.arrow_forward
                        : Icons.check,
                  ),
                  iconSize: 28,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}