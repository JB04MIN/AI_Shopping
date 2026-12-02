part of 'smart_grocery_app.dart';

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
