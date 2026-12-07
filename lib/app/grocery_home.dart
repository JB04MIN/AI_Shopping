// smart_grocery_app.dart와 같은 라이브러리에 포함
part of 'smart_grocery_app.dart'; // smart_grocery_app.dart의 파트 파일 지정을 의미

// =============================================================================
// 앱
// =============================================================================

// StatelessWidget: 위젯 자체에서 변경 가능한 State를 따로 관리하지 않음
class SmartGroceryApp extends StatelessWidget { // 앱 루트 위젯 클래스 정의
  const SmartGroceryApp({super.key}); // 생성자

  @override
  Widget build(BuildContext context) { // 최상위 MaterialApp 빌드 메서드
    return MaterialApp( // 머티리얼 앱 루트 반환
      title: '장보기', // 앱 제목 설정
      debugShowCheckedModeBanner: false, // DEBUG 배너 숨김
      theme: buildAppTheme(), // app_theme.dart에서 만든 공통 테마
      home: const HomePage(), // 첫 화면
    );
  }
}

// =============================================================================
// 홈
// =============================================================================

// StatefulWidget: 변경되는 화면 상태를 별도의 State 객체에서 관리
class HomePage extends StatefulWidget { // 홈 화면 위젯 정의
  const HomePage({super.key}); // 생성자

  @override
  State<HomePage> createState() => _HomePageState(); // 홈 화면 State 생성
}

// with: WidgetsBindingObserver 기능을 추가하는 mixin 문법
// 앱의 foreground·background 등 생명주기 변화를 관찰할 수 있다.
class _HomePageState extends State<HomePage> with WidgetsBindingObserver { // 홈 화면 상태 관리를 위한 State 클래스
  final GroceryStore store = GroceryStore(); // 장보기·냉장고 등의 상태 객체
  final RecipePhotoService photos = RecipePhotoService(); // 사진 검색 객체

  int tab = 0; // 선택된 탭: 0 장보기, 1 냉장고, 2 요리 추천
  bool showBasics = false; // 기본재료 목록을 펼쳐 표시할지 여부
  DateTime lastDay = calendarDay(DateTime.now()); // 마지막으로 확인한 날짜

  // getter: pageTitle()이 아닌 pageTitle처럼 값을 읽는다.
  String get pageTitle { // 현재 탭 인덱스에 따른 상단 앱바 타이틀 반환 getter
    switch (tab) {
      case 0:
        return '장바구니'; // 0번 탭: 장바구니
      case 1:
        return '내 냉장고'; // 1번 탭: 내 냉장고
      case 2:
        return 'AI 냉털'; // 2번 탭: AI 냉털
      default:
        return '장보기'; // 기본값: 장보기
    }
  }

  @override
  void initState() { // 위젯 초기화 시 호출
    super.initState(); // 상위 initState 실행
    // 이 State를 앱 생명주기 관찰자로 등록
    WidgetsBinding.instance.addObserver(this);
    store.load(); // 저장 데이터 로딩 시작. 여기서는 await하지 않음
  }

  @override
  void dispose() { // 위젯 해제 시 호출
    WidgetsBinding.instance.removeObserver(this); // 생명주기 관찰 해제
    store.dispose(); // 이 State가 생성한 ChangeNotifier 정리
    super.dispose(); // 상위 dispose 실행
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) { // 앱 생명주기 상태 변경 이벤트 핸들러
    // resumed: 앱이 다시 활성 상태가 됨
    if (state != AppLifecycleState.resumed) return; // 활성 상태가 아니면 무시

    final today = calendarDay(DateTime.now()); // 오늘 날짜 획득

    if (today != lastDay) { // 날짜가 변경되었을 때
      lastDay = today; // 확인한 날짜 갱신
      store.refreshDay(); // 추천 초기화 후 리스너에게 변경 알림
    }
  }

  Future<void> createList() async { // 새 장보기 리스트 생성 다이얼로그 및 처리
    // push<T>: 새 화면을 열고, pop으로 돌려준 T 타입 결과를 기다림
    final result = await Navigator.of(context).push<GroupFormResult>( // 리스트 생성 Form 라우트 이동
      MaterialPageRoute(builder: (_) => const GroupFormPage()), // GroupFormPage 페이지 반환
    );

    // await 중 화면이 종료됐거나 사용자가 결과 없이 돌아온 경우 중단
    if (!mounted || result == null) return; // 미마운트 및 null 체크

    final id = newId(); // 새 장보기 목록 ID

    final saved = await runAction( // 그룹 추가 비동기 동작 실행
      context,
          () => store.addGroup(result.name, result.date, id), // store에 새 장보기 그룹 추가
    );

    if (!mounted || !saved) return; // 미마운트 또는 저장 실패 시 종료

    openList(id); // 생성 완료 후 상세 화면으로 이동
  }

  void openList(String id) { // 특정 그룹 ID의 장보기 상세 화면 오픈
    Navigator.of(context).push<void>( // 상세 페이지 화면 전환
      MaterialPageRoute(
        // 같은 store 객체와 목록 ID를 상세 화면에 전달
        builder: (_) => ShoppingDetailPage(store: store, groupId: id),
      ),
    );
  }

  Future<void> openBasics() async { // 기본재료 등록 페이지 호출 함수
    // where: 기본재료만 선택 / map: 이름으로 변환 / toList: 목록 생성
    final selected = store.foods
        .where((food) => food.basic)
        .map((food) => food.name)
        .toList();

    final result = await Navigator.of(context).push<List<String>>( // 기본재료 선택 페이지 전환 및 결과 대기
      MaterialPageRoute(
        builder: (_) => SelectionPage( // SelectionPage 위젯 반환
          title: '기본재료 등록', // 페이지 제목
          heading: '집에 있는 기본재료를 선택해 주세요', // 상단 헤더 문구
          description:
          '선택한 재료는 보유 재료로 등록되고\n'
              'AI 요리 추천에도 함께 활용돼요.', // 설명 문구
          options: const [ // 기본재료 옵션 배열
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
          initial: selected, // 선택 화면에 전달할 기존 선택값
          hint: '직접 추가 · 예: 액젓, 쯔유', // 직접 입력 필드 힌트
          saveLabel: '보유 재료 저장', // 저장 버튼 라벨
          notice:
          '실제로 보유한 재료만 등록하세요.\n'
              '보유 등록이 충분한 수량이나 섭취 안전성을 의미하지는 않아요.\n'
              '보관 위치는 등록 후 변경할 수 있어요.\n'
              '개봉 후 냉장 등 제품별 보관 지침을 우선하세요.', // 유의사항 문구
        ),
      ),
    );

    if (!mounted || result == null) return; // 화면 종료 시 반환 안 함

    await runAction( // 기본재료 저장 동작 수행
      context,
          () => store.saveBasics(result), // 스토어 저장 API 실행
      successMessage: '기본재료를 저장했어요.', // 성공 완료 토스트 문구
    );
  }

  Future<void> openAllergies() async { // 알레르기 설정 페이지 호출 함수
    // 선택 화면이 닫힐 때 선택된 문자열 목록 또는 null을 받음
    final result = await Navigator.of(context).push<List<String>>( // 알레르기 선택 페이지 라우트 이동
      MaterialPageRoute(
        builder: (_) => SelectionPage( // SelectionPage 호출
          title: '알레르기 정보', // 타이틀
          heading: '피해야 하는 식재료를 알려주세요', // 헤더
          description: '등록한 알레르기 정보를 요리 추천에 반영해요.', // 설명
          options: const [ // 식약처 지정 주요 알레르기 수록 옵션 리스트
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
          initial: store.allergies, // 기존 등록된 알레르기 리스트 전달
          hint: '직접 추가 · 예: 키위, 참깨', // 힌트 텍스트
          saveLabel: '저장하기', // 저장 라벨
          notice:
          'AI가 모든 알레르기 성분을 찾아내지는 못해요.\n'
              '제품 성분표와 제조·조리 과정의 교차접촉 가능성을 확인하세요.\n'
              '등록 정보는 기기에 저장되고 요리 추천 시 AI API로 전송돼요.', // 주의사항 문구
        ),
      ),
    );

    if (!mounted || result == null) return; // 결과 취소 시 종료

    await runAction( // 알레르기 저장 비동기 실행
      context,
          () => store.saveAllergies(result), // 스토어 저장
      successMessage: '알레르기 정보를 저장했어요.', // 성공 메시지
    );
  }

  Widget shoppingView() { // 0번 탭: 장보기 목록 화면 뷰 빌더
    if (store.groups.isEmpty) { // 장보기 리스트가 비어있는 경우
      return EmptyState( // 빈 화면 위젯 표시
        icon: Icons.shopping_cart_outlined,
        title: '아직 장보기 리스트가 없어요',
        description: '새 리스트를 만들어 장보기를 시작하세요',
        buttonLabel: '새 리스트',
        onPressed: store.busy ? null : createList, // null이면 버튼 비활성화
      );
    }

    return ListView( // 장보기 리스트 스크롤 뷰
      padding: const EdgeInsets.fromLTRB(22, 16, 22, 110), // 패딩 설정
      children: [
        const Text( // 섹션 제목
          '나의 장보기 리스트',
          style: TextStyle(
            fontSize: 23,
            fontWeight: FontWeight.w700,
            color: appTextPrimary,
          ),
        ),
        const SizedBox(height: 20), // 여백 20
        // ...은 map으로 만든 여러 위젯을 children 목록에 펼쳐 넣는다.
        ...store.groups.map((group) { // 장보기 그룹 리스트 펼치기 맵
          return Padding( // 각 카드 간격 패딩
            padding: const EdgeInsets.only(bottom: 14),
            child: surface( // 커스텀 카드리프 서페이스 적용
              padding: EdgeInsets.zero,
              child: ListTile( // 머티리얼 리스트 타일
                contentPadding: const EdgeInsets.all(18), // 내부 패딩 18
                onTap: store.busy ? null : () => openList(group.id), // 클릭 시 상세 화면 오픈
                leading: Container( // 쇼핑백 아바타 아이콘 래퍼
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
                title: Text( // 리스트 명칭
                  group.name,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Padding( // 서브타이틀 패딩
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    // !는 null이 아님을 단언. 앞에서 null 여부를 검사함
                    '${group.plannedDate == null ? "예정일 미설정" : "예정일 ${formatDate(group.plannedDate!)}"}\n'
                        '${group.checkedCount} / ${group.entries.length} 품목 구매 완료\n'
                        '${group.fridgeEnabled ? "냉장고 등록 활성" : "냉장고 미등록"}',
                    style: const TextStyle(
                      color: appTextSecondary,
                      height: 1.6,
                    ),
                  ),
                ),
                trailing: const Icon(Icons.chevron_right), // 오른쪽 화살표 아이콘
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget fridgeActions() { // 냉장고 탭 최상단 조작 버튼 2개 위젯
    return Column( // 버튼 2개 세로 배치
      children: [
        SizedBox(
          width: double.infinity, // 부모가 허용하는 가로 공간을 사용
          child: FilledButton.icon( // 장보기 목록 이동 버튼
            onPressed: store.busy
                ? null
                : () {
              setState(() => tab = 0); // 지역 상태 변경 후 재빌드 요청
            },
            icon: const Icon(Icons.shopping_cart_outlined),
            label: const Text('장보기 목록으로'),
          ),
        ),
        const SizedBox(height: 12), // 간격 12
        SizedBox( // 폭 가득 채움 상자
          width: double.infinity,
          child: OutlinedButton.icon( // 기본재료 등록 아웃라인 버튼
            onPressed: store.busy ? null : openBasics, // 클릭 시 기본재료 다이얼로그 호출
            icon: const Icon(Icons.inventory_2_outlined),
            label: const Text('기본재료 등록'),
          ),
        ),
      ],
    );
  }

  Future<void> editExpiry(FoodItem food) async { // 소비기한 직접 수정 함수
    final date = await pickAppDate( // 날짜 피커 호출
      context,
      initial: food.expiryDate, // 기존 소비기한
      helpText: '제품에 표시된 소비기한', // 피커 안내 타이틀
    );

    if (!mounted || date == null) return; // 화면 닫힘/취소 시 중단

    await runAction(context, () => store.setExpiry(food.id, date)); // 스토어 날짜 수정 반영
  }

  Future<void> deleteFood(FoodItem food) async { // 식재료 삭제 처리 함수
    final confirmed = await confirmDelete( // 삭제 확인 창 띄우기
      context,
      title: '냉장고 식재료 삭제',
      description:
      '“${food.name}” 항목을 냉장고에서 삭제할까요?\n\n'
          '연결된 장보기 품목은 리스트에 남습니다.',
    );

    if (!mounted || !confirmed) return; // 취소 클릭 시 진행 취소

    await runAction(context, () => store.deleteFood(food.id)); // 해당 항목 삭제 실행
  }

  Widget foodCard(FoodItem food) { // 냉장고 개별 식재료 카드 위젯
    return Padding( // 카드 간격 패딩
      padding: const EdgeInsets.only(bottom: 16),
      child: surface( // 커스텀 서페이스 배경
        child: Column( // 카드의 요소들 세로 배치
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row( // 이름, 기본재료 뱃지, 삭제 버튼 행
              children: [
                // Expanded: Row에서 남은 가로 공간을 차지
                Expanded(
                  child: Text( // 식재료 이름
                    food.name,
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                      color: appTextPrimary,
                    ),
                  ),
                ),
                // 컬렉션 if: 조건이 참일 때만 위젯을 목록에 포함
                if (food.basic)
                  const Chip( // 기본재료 표시 뱃지
                    label: Text('기본재료', style: TextStyle(fontSize: 11)),
                    backgroundColor: appMintLight,
                    side: BorderSide.none,
                  ),
                IconButton( // 삭제 아이콘 버튼
                  tooltip: '식재료 삭제',
                  onPressed: store.busy ? null : () => deleteFood(food), // 식재료 삭제 함수 연결
                  icon: const Icon(
                    Icons.delete_outline,
                    color: appTextSecondary,
                  ),
                ),
              ],
            ),
            Text( // 구매일 및 보유 상태 안내 문구
              food.purchasedAt == null
                  ? '보유 중 · 구매일 미등록'
                  : '구매일 ${formatDate(food.purchasedAt!)}',
              style: const TextStyle(fontSize: 12, color: appTextSecondary),
            ),
            const SizedBox(height: 14), // 간격 14
            Text( // D-Day 뱃지 텍스트
              '${food.dDayLabel}'
                  '${food.expiryDate == null ? "" : " · ${formatDate(food.expiryDate!)}"}',
              style: TextStyle(
                // 날짜가 없을 때는 1로 취급해 빨간색을 적용하지 않음
                color: (food.daysLeft ?? 1) < 0 ? Colors.redAccent : appGreen,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6), // 간격 6
            Text( // 출처 설명 문구 (AI 예상일/직접 입력/미설정)
              food.expiryDate == null
                  ? '제품 표시 날짜와 보관 방법을 확인하세요.'
                  : food.manualExpiry
                  ? '직접 입력한 제품 표시 날짜'
                  : 'AI 예상일 · 실제 소비기한이 아닙니다',
              style: const TextStyle(fontSize: 12, color: appTextSecondary),
            ),
            const SizedBox(height: 12), // 간격 12
            // Wrap: 공간이 부족하면 자식 위젯을 다음 줄에 배치
            Wrap( // 보관 장소 토글 칩 리스트 (냉장/냉동/실온)
              spacing: 8,
              children: ['냉장', '냉동', '실온'].map((storage) {
                return ChoiceChip( // 단일 선택 칩 위젯
                  label: Text(storage),
                  selected: food.storage == storage, // 현재 보관 상태 비교
                  selectedColor: appMintLight,
                  onSelected: store.busy
                      ? null
                      : (_) {
                    if (food.storage == storage) return; // 기존과 같으면 동작 안 함

                    runAction( // 보관 상태 변경 반영
                      context,
                          () => store.setStorage(food.id, storage),
                    );
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 12), // 간격 12
            Wrap( // 날짜 입력 및 AI 보관 팁 버튼 가로 라인
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon( // 날짜 직접 수정 버튼
                  onPressed: store.busy ? null : () => editExpiry(food),
                  icon: const Icon(Icons.calendar_month_outlined, size: 18),
                  label: const Text('날짜 입력'),
                ),
                if (food.purchasedAt != null) // 구매일 등록 완료된 항목인 경우
                  OutlinedButton.icon( // AI 보관 팁 재계산 버튼
                    onPressed: store.busy
                        ? null
                        : () => runAction(
                      context,
                          () => store.estimate(food.id), // AI 예상 보관팁 계산 액션 실행
                      successMessage: '보관 정보를 업데이트했어요.',
                    ),
                    icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                    label: const Text('AI 보관 팁'),
                  ),
              ],
            ),
            // 팁이 있을 때 간격과 목록 위젯을 함께 추가
            if (food.tip.trim().isNotEmpty) ...[
              const SizedBox(height: 14),
              BulletList(items: splitTip(food.tip)), // 불릿 포인트 목록 위젯
            ],
          ],
        ),
      ),
    );
  }

  Widget fridgeView() { // 1번 탭: 내 냉장고 목록 화면 뷰 빌더
    final allItems = store.visibleFoods; // 현재 냉장고에 표시할 재료

    if (allItems.isEmpty) { // 냉장고 식재료가 비어 있는 경우
      return EmptyState( // EmptyState 위젯 반환
        icon: Icons.kitchen_outlined,
        title: '냉장고가 아직 비어 있어요',
        description:
        '리스트에서 구매한 품목을 체크한 뒤\n'
            '냉장고에 등록을 눌러 주세요.\n\n'
            '이미 가지고 있는 양념은\n'
            '기본재료 등록에서 추가할 수 있어요.',
        footer: fridgeActions(), // 상단 액션 버튼 2개 포함
      );
    }

    // ..sort: toList()로 만든 목록을 정렬하는 캐스케이드 연산자
    // daysLeft가 null인 재료는 큰 값으로 취급해 뒤에 배치
    final regularItems = allItems.where((food) => !food.basic).toList()
      ..sort((a, b) => (a.daysLeft ?? 99999).compareTo(b.daysLeft ?? 99999));

    final basicItems = allItems.where((food) => food.basic).toList() // 기본 재료 목록 정렬
      ..sort((a, b) {
        final byDays = (a.daysLeft ?? 99999).compareTo(b.daysLeft ?? 99999);
        return byDays != 0 ? byDays : a.name.compareTo(b.name);
      });

    return ListView( // 냉장고 식재료 목록 스크롤 뷰
      padding: const EdgeInsets.all(22),
      children: [
        fridgeActions(), // 상단 액션 버튼 그룹
        const SizedBox(height: 20), // 간격 20
        const SafetyNotice(), // 안전 유의 카드 위젯
        const SizedBox(height: 18), // 간격 18
        if (regularItems.isEmpty) ...[ // 장보기 등록 식재료가 없을 때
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
          ...regularItems.map(foodCard), // 일반 식재료 카드로 펼치기
        if (basicItems.isNotEmpty) ...[ // 기본재료 목록이 존재하는 경우
          if (regularItems.isNotEmpty) const SizedBox(height: 6),
          surface( // 기본재료 접기/펼치기 아코디언 헤더 패널
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Row(
              children: [
                Container( // 상자 아이콘 백그라운드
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
                Expanded( // 개수 및 안내 타이틀
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text( // 기본재료 개수 표기
                        '기본재료 (${basicItems.length}개)',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: appTextPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text( // 상태 안내 텍스트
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
                TextButton.icon( // 펼치기/접기 버튼
                  onPressed: () {
                    // !는 bool 값을 반대로 바꿈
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
          if (showBasics) ...[ // 펼치기 토글이 참인 경우만 렌더링
            const SizedBox(height: 12),
            ...basicItems.map(foodCard), // 기본재료 식재료 카드 목록
          ],
        ],
      ],
    );
  }

  Widget recipesView() { // 2번 탭: AI 레시피 추천 화면 뷰 빌더
    // Map의 collection-for: 식재료 ID를 키, 이름을 값으로 저장
    final names = {for (final food in store.visibleFoods) food.id: food.name};

    return ListView( // 추천 레시피 스크롤 뷰
      padding: const EdgeInsets.all(22),
      children: [
        const Text( // 대제목
          '오늘은 뭐 먹을까요?',
          style: TextStyle(
            fontSize: 25,
            fontWeight: FontWeight.w700,
            color: appTextPrimary,
          ),
        ),
        const SizedBox(height: 10),
        const Text( // 설명 서브타이틀
          '구글 실시간 인기 황금레시피 검색과 냉장고 재료를 결합해요.',
          style: TextStyle(color: appTextSecondary, height: 1.5),
        ),
        const SizedBox(height: 20),
        surface( // 알레르기 안내 패널
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text( // 등록 알레르기 목록 표기
                store.allergies.isEmpty
                    ? '등록한 알레르기 없음'
                    : '알레르기: ${store.allergies.join(", ")}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 10),
              const Text( // 주의사항
                'AI가 모든 알레르기 성분을 판별하지는 못해요. \n'
                    '제품 성분표와 교차접촉 가능성을 확인하세요.',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.6,
                  color: appTextSecondary,
                ),
              ),
              TextButton( // 알레르기 설정 페이지 이동 버튼
                onPressed: store.busy ? null : openAllergies,
                child: const Text('알레르기 설정'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        FilledButton.icon( // 황금레시피 추천받기 실행 메인 버튼
          onPressed: store.busy
              ? null
              : () => runAction(context, store.recommend), // 추천 API 호출
          icon: const Icon(Icons.auto_awesome_outlined),
          label: Text(store.hasRecommended ? '다시 추천받기' : '황금레시피 추천받기'),
        ),
        const SizedBox(height: 20),
        if (!store.hasRecommended) // 아직 추천받지 않은 초기 상태
          surface( // 안내 카드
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
        if (store.hasRecommended && store.recipes.isEmpty) // 추천을 진행했으나 조건에 맞는 결과가 0개인 경우
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              '조건에 맞는 추천을 받지 못했어요.\n'
                  '재료를 확인한 뒤 다시 시도해 주세요.',
              textAlign: TextAlign.center,
              style: TextStyle(height: 1.6),
            ),
          ),
        // photos.find는 사진 하나 또는 오류로 완료되는 Future를 전달
        ...store.recipes.map( // 추천된 레시피 목록을 RecipeCard로 펼치기
              (recipe) => RecipeCard(
            store: store,
            recipe: recipe,
            photo: photos.find(recipe.imageQuery),
            foodNames: names,
          ),
        ),
        if (store.recipeSources.isNotEmpty) ...[ // 출처 링크 목록이 존재하는 경우
          const SizedBox(height: 6),
          surface( // 참고한 웹 레시피 출처 패널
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
                  // take(5): 출처 중 앞의 최대 5개만 사용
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
                          overflow: TextOverflow.ellipsis, // 길면 말줄임표
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      backgroundColor: appMintLight,
                      side: BorderSide.none,
                      onPressed: url.isEmpty
                          ? null
                          : () {
                        final uri = Uri.tryParse(url); // 해석 실패 시 null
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
        const SafetyNotice(recipe: true), // 안전 주의 위젯
      ],
    );
  }

  @override
  Widget build(BuildContext context) { // 홈 화면 메인 빌드 메서드
    // GroceryStore는 ChangeNotifier이므로 AnimatedBuilder가 알림을 듣고
    // builder를 다시 호출한다. 이 코드에서는 Provider.watch를 사용하지 않는다.
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        // 준비 완료, 작업 중 아님, 로딩 중 아님을 모두 만족해야 true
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
                // 로딩 중 / 로딩 실패 / 선택 탭에 따라 표시 위젯 결정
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
            selectedIndex: tab, // 현재 선택된 목적지의 인덱스
            onDestinationSelected: (index) {
              setState(() => tab = index); // 탭 변경은 이 State의 지역 상태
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
