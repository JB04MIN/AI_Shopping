part of 'smart_grocery_app.dart'; // smart_grocery_app.dart의 파트 파일 지정

// =============================================================================
// 리스트 생성 / 수정
// =============================================================================

class GroupFormResult { // 그룹 폼 작성 결과를 전달하는 데이터 클래스
  final String name; // 리스트 이름
  final DateTime? date; // 예정 날짜 (선택 사항)

  const GroupFormResult({required this.name, required this.date}); // 생성자
}

class GroupFormPage extends StatefulWidget { // 리스트 생성 및 수정 페이지 위젯
  final String? initialName; // 기존 리스트 이름 (수정 시 사용)
  final DateTime? initialDate; // 기존 예정 날짜 (수정 시 사용)

  const GroupFormPage({super.key, this.initialName, this.initialDate}); // 생성자

  @override
  State<GroupFormPage> createState() => _GroupFormPageState(); // 위젯의 상태(State) 객체 생성
}

class _GroupFormPageState extends State<GroupFormPage> { // 리스트 폼 페이지의 상태 관리 클래스
  late final TextEditingController nameController; // 리스트 이름 입력 필드 컨트롤러
  DateTime? selectedDate; // 선택된 예정 날짜 변수

  bool get editing => widget.initialName != null; // 기존 이름 유무로 수정 모드 여부 판단

  @override
  void initState() { // 위젯 초기화 시 실행되는 메서드
    super.initState(); // 상위 클래스 초기화
    nameController = TextEditingController(text: widget.initialName ?? ''); // 컨트롤러 초기값 지정
    selectedDate = widget.initialDate; // 초기 선택 날짜 설정
  }

  @override
  void dispose() { // 위젯 해제 시 실행되는 메서드
    nameController.dispose(); // 컨트롤러 메모리 해제
    super.dispose(); // 상위 클래스 소멸 처리
  }

  Future<void> selectDate() async { // 예정 날짜 피커 다이얼로그 호출 함수
    FocusScope.of(context).unfocus(); // 현재 열려있는 키보드 닫기

    final result = await pickAppDate( // 앱 전용 날짜 선택 피커 띄우기
      context, // 빌드 컨텍스트
      initial: selectedDate, // 초기 표시 날짜
      helpText: '장보기 예정 날짜', // 상단 타이틀 텍스트
    );

    if (!mounted || result == null) return; // 화면이 닫혔거나 날짜 선택 취소 시 종료

    setState(() => selectedDate = result); // 선택한 날짜로 상태 업데이트
  }

  void submit() { // 작성 완료 후 반환 처리 함수
    final name = nameController.text.trim(); // 공백 제거된 입력 텍스트
    if (name.isEmpty) return; // 빈 값인 경우 반환 안 함

    Navigator.pop(context, GroupFormResult(name: name, date: selectedDate)); // 결과 객체를 넘기며 화면 닫기
  }

  @override
  Widget build(BuildContext context) { // 화면 UI 구성 메서드
    final valid = nameController.text.trim().isNotEmpty; // 유효성 검사 (이름 입력 여부)

    return Scaffold( // 메인 스캐폴드 구조
      appBar: AppBar( // 상단 앱바
        centerTitle: true, // 타이틀 중앙 정렬
        title: Text( // 상단 타이틀 텍스트 위젯
          editing ? '리스트 수정' : '새 리스트 만들기', // 모드별 타이틀 분기
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w500), // 폰트 스타일
        ),
      ),
      body: SafeArea( // 모바일 화면 안전 영역 감싸기
        child: Column( // 세로 레이아웃
          children: [ // 하위 항목들
            Expanded( // 남은 화면 영역을 모두 차지
              child: ListView( // 스크롤 가능한 리스트뷰
                padding: const EdgeInsets.all(22), // 여백 설정
                children: [ // 리스트 항목 뷰 목록
                  const SizedBox(height: 22), // 상단 공간 여백
                  const Text( // 라벨 텍스트
                    '리스트 이름', // 입력 항목 제목
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600), // 텍스트 스타일
                  ),
                  const SizedBox(height: 14), // 요소 간격
                  TextField( // 리스트 이름 입력 텍스트 필드
                    controller: nameController, // 컨트롤러 바인딩
                    autofocus: true, // 진입 시 포커스 자동 지정
                    maxLength: 40, // 최대 글자 수 40자 제한
                    decoration: const InputDecoration( // 입력 창 데코레이션
                      hintText: '이번주 장보기', // 힌트 문구
                      counterText: '', // 글자 카운터 숨김
                    ),
                    style: const TextStyle(fontSize: 18), // 입력 텍스트 스타일
                    onChanged: (_) => setState(() {}), // 입력 변경 시 버튼 활성화 상태 갱신
                  ),
                  const SizedBox(height: 30), // 요소 간격
                  const Text( // 라벨 텍스트
                    '예정 날짜', // 항목 제목
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600), // 스타일
                  ),
                  const SizedBox(height: 14), // 요소 간격
                  InkWell( // 터치 이벤트 지원 영역
                    onTap: selectDate, // 터치 시 날짜 선택 기능 실행
                    borderRadius: BorderRadius.circular(18), // 터치 효과 곡률 설정
                    child: Container( // 날짜 선택 바 상자 컨테이너
                      padding: const EdgeInsets.all(18), // 박스 패딩
                      decoration: BoxDecoration( // 박스 스타일 설정
                        borderRadius: BorderRadius.circular(18), // 테두리 곡률 18
                        border: Border.all(color: const Color(0xFFABB6C7)), // 테두리 선 색상
                      ),
                      child: Row( // 가로 레이아웃
                        children: [ // 내부 요소들
                          const Icon( // 달력 아이콘 위젯
                            Icons.calendar_month_outlined, // 달력 모양 아이콘
                            color: appGreen, // 아이콘 색상
                          ),
                          const SizedBox(width: 14), // 아이콘과 텍스트 사이 간격
                          Expanded( // 남은 가로 영역 채우기
                            child: Text( // 날짜 표시 텍스트
                              selectedDate == null // 선택된 날짜 존재 여부
                                  ? '날짜 선택 (선택)' // 날짜가 없을 때 힌트
                                  : formatDate(selectedDate!), // 포맷 완료된 날짜 문자열
                              style: const TextStyle( // 텍스트 스타일
                                fontSize: 17, // 글자 크기
                                color: appTextSecondary, // 색상 지정
                              ),
                            ),
                          ),
                          if (selectedDate != null) // 선택된 날짜가 있을 때만 삭제 버튼 표시
                            IconButton( // 날짜 지정 해제 버튼
                              tooltip: '예정일 해제', // 툴팁 메시지
                              onPressed: () { // 버튼 클릭 이벤트 핸들러
                                setState(() => selectedDate = null); // 날짜 초기화
                              },
                              icon: const Icon(Icons.close, size: 20), // 닫기 X 아이콘
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding( // 하단 버튼 위치 지정 여백
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 22), // 패딩 값
              child: SizedBox( // 폭 100% 지정을 위한 박스
                width: double.infinity, // 전체 너비 확장
                child: FilledButton( // 배경색이 채워진 버튼
                  onPressed: valid ? submit : null, // 유효하면 제출 함수 실행
                  child: Text(editing ? '저장하기' : '만들기'), // 모드별 버튼 문자열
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

class ShoppingDetailPage extends StatelessWidget { // 장보기 상세 페이지 위젯
  final GroceryStore store; // 앱 상의 글로벌 장보기 데이터 스토어
  final String groupId; // 조회/편집 중인 장보기 그룹의 ID

  const ShoppingDetailPage({ // 생성자
    super.key, // 슈퍼키
    required this.store, // 필수 스토어 객체
    required this.groupId, // 필수 그룹 ID
  });

  Future<void> scanReceiptAndRegister(BuildContext context) async { // 영수증 스캔 및 모달 처리 함수
    final current = store.findGroup(groupId); // ID로 장보기 그룹 조회
    if (current == null) return; // 조회 실패 시 실행 취소

    final source = await showModalBottomSheet<ImageSource>( // 바텀 시트로 이미지 출처 선택
      context: context, // 빌드 컨텍스트
      backgroundColor: Colors.white, // 배경색 지정
      shape: const RoundedRectangleBorder( // 모서리 둥글게 지정
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)), // 상단 둥근 모서리
      ),
      builder: (sheetContext) { // 시트 레이아웃 빌더
        return SafeArea( // 안심 영역 적용
          child: Padding( // 안쪽 여백 지정
            padding: const EdgeInsets.all(20), // 여백값 20
            child: Column( // 세로 레이아웃
              mainAxisSize: MainAxisSize.min, // 최소 높이 설정
              children: [ // 하위 뷰 목록
                const Text( // 영수증 스캔 안내 타이틀
                  '영수증 AI 자동 스캔', // 타이틀 문자열
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700), // 폰트 스타일
                ),
                const SizedBox(height: 8), // 간격
                const Text( // 영수증 스캔 설명 문자열
                  '영수증을 찍으면 품목 대조, 구매 체크, 소비기한 산출,\n냉장고 등록까지 한 번에 처리해요.', // 안내 문구
                  textAlign: TextAlign.center, // 가운데 정렬
                  style: TextStyle(color: appTextSecondary, height: 1.5), // 스타일
                ),
                const SizedBox(height: 18), // 간격
                ListTile( // 카메라 촬영 선택 옵션 리스트 타일
                  leading: const CircleAvatar( // 원형 아바타 아이콘
                    backgroundColor: appMintLight, // 아바타 배경색
                    child: Icon(Icons.camera_alt_outlined, color: appGreen), // 카메라 아이콘
                  ),
                  title: const Text('카메라로 영수증 촬영'), // 옵션 제목
                  onTap: () => Navigator.pop(sheetContext, ImageSource.camera), // 카메라 선택 시 결과 반환
                ),
                ListTile( // 갤러리 선택 옵션 리스트 타일
                  leading: const CircleAvatar( // 원형 아바타 아이콘
                    backgroundColor: appMintLight, // 배경색
                    child: Icon(Icons.photo_library_outlined, color: appGreen), // 갤러리 아이콘
                  ),
                  title: const Text('갤러리에서 영수증 선택'), // 옵션 제목
                  onTap: () => Navigator.pop(sheetContext, ImageSource.gallery), // 갤러리 선택 시 결과 반환
                ),
              ],
            ),
          ),
        );
      },
    );

    if (source == null || !context.mounted) return; // 출처가 없거나 화면이 마운트되지 않았으면 종료

    final picker = ImagePicker(); // 이미지 피커 객체 생성
    final picked = await picker.pickImage( // 선택된 출처로 이미지 피킹
      source: source, // 카메라 또는 갤러리
      maxWidth: 1600, // 최대 너비 지정
      imageQuality: 85, // 압축 품질 설정
    );
    if (picked == null || !context.mounted) return; // 획득 실패 시 종료

    showMessage(context, 'AI가 영수증을 분석하고 장보기 목록과 대조 중이에요...'); // 프로그래스 알림 메시지 팝업

    try { // 영수증 분석 시도 block
      final bytes = await picked.readAsBytes(); // 이미지 바이트 array 읽기
      final mimeType = picked.path.toLowerCase().endsWith('.png') // 확장자로 mimeType 판단
          ? 'image/png' // PNG 포맷
          : 'image/jpeg'; // JPEG 포맷

      final planned = current.entries // 현재 장보기 그룹의 아이템들을 AI용 전달 구조로 맵핑
          .map((e) => {'id': e.id, 'name': e.name, 'quantity': e.quantity}) // 맵 변환
          .toList(); // 리스트화

      final scanned = await store.ai.scanReceipt( // AI 영수증 스캔 API 호출
        imageBytes: bytes, // 이미지 데이터
        mimeType: mimeType, // 이미지 포맷
        today: formatDate(DateTime.now()).replaceAll('.', '-'), // 오늘 날짜 문자열
        plannedEntries: planned, // 예정된 장보기 목록 데이터
      );

      final rawItems = (scanned['items'] as List) // 스캔된 식재료 아이템 추출
          .map((e) => Map<String, dynamic>.from(e as Map)) // Map 객체 캐스팅
          .toList(); // 리스트로 반환

      if (rawItems.isEmpty) { // 인식된 품목이 없는 경우
        if (context.mounted) showMessage(context, '영수증에서 식재료를 찾지 못했습니다.'); // 메시지 표시
        return; // 진행 중단
      }

      DateTime purchasedAt = DateTime.now(); // 기본 구매 시간 지정
      final rawDate = scanned['purchasedAt']?.toString(); // 영수증상의 구매 일자 문자열
      if (rawDate != null && rawDate.isNotEmpty) { // 날짜 정보가 있으면
        purchasedAt = DateTime.tryParse(rawDate) ?? DateTime.now(); // 날짜 변환 시도
      }

      if (!context.mounted) return; // 컨텍스트 검사

      final confirmed = await showDialog<bool>( // 스캔 결과 확인 다이얼로그 띄우기
        context: context, // 빌드 컨텍스트
        builder: (dialogContext) { // 다이얼로그 빌더
          return AlertDialog( // 결과 알림 다이얼로그
            title: Text('영수증 인식 완료 (${rawItems.length}종)'), // 스캔 완료 품목 수 타이틀
            content: SizedBox( // 다이얼로그 컨텐츠 영역
              width: double.maxFinite, // 너비 가득
              child: ListView.separated( // 영수증 스캔 결과 목록 뷰
                shrinkWrap: true, // 축소 래핑
                itemCount: rawItems.length, // 아이템 개수
                separatorBuilder: (_, _) => const Divider(height: 12), // 아이템 간 구분선
                itemBuilder: (_, idx) { // 각 아이템 빌더
                  final item = rawItems[idx]; // 해당 항목 아이템 데이터
                  final isMatched = item['matchedEntryId'] != null; // 기존 목록 매칭 여부
                  return Column( // 항목 레이아웃
                    crossAxisAlignment: CrossAxisAlignment.start, // 왼쪽 정렬
                    children: [ // 항목 내부 구성요소
                      Row( // 품목 이름 및 뱃지 행
                        children: [
                          Expanded( // 품목명 텍스트 영역
                            child: Text( // 품목 이름과 보관방법 표시
                              '${item['name']} (${item['storage']})', // 이름(보관방법)
                              style: const TextStyle( // 스타일
                                fontWeight: FontWeight.w700, // 굵은 글씨
                              ),
                            ),
                          ),
                          Container( // 매칭 상태 라벨 뱃지 컨테이너
                            padding: const EdgeInsets.symmetric( // 내부 패딩
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration( // 뱃지 테두리 및 배경 디자인
                              color: isMatched ? appMintLight : appSoftGrey, // 매칭 여부에 따라 바탕색 적용
                              borderRadius: BorderRadius.circular(8), // 곡률 8
                            ),
                            child: Text( // 뱃지 라벨 문자열
                              isMatched ? '리스트 일치' : '신규 품목', // 매칭 시 '리스트 일치'
                              style: TextStyle( // 뱃지 스타일
                                fontSize: 11, // 글자 크기
                                color: isMatched ? appGreen : appTextSecondary, // 상태별 색상
                                fontWeight: FontWeight.w600, // 글자 굵기
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4), // 간격
                      Text( // 예상 보관일 및 사용 팁 텍스트
                        '예상 보관: ${item['days'] ?? "미정"}일 · ${item['tip'] ?? ""}', // 보관 팁 텍스트
                        style: const TextStyle( // 스타일
                          fontSize: 12, // 글자 크기
                          color: appTextSecondary, // 색상 지정
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            actions: [ // 하단 다이얼로그 액션 버튼들
              TextButton( // 취소 버튼
                onPressed: () => Navigator.pop(dialogContext, false), // false 반환 후 창 닫기
                child: const Text('취소'), // 취소 텍스트
              ),
              FilledButton( // 확정 버튼
                onPressed: () => Navigator.pop(dialogContext, true), // true 반환 후 창 닫기
                child: const Text('일괄 체크 & 냉장고 등록'), // 확정 텍스트
              ),
            ],
          );
        },
      );

      if (confirmed != true || !context.mounted) return; // 확인 안함 선택 시 함수 종료

      final count = await store.applyScannedReceipt( // 스캔 결과를 장보기 및 냉장고 스토어에 적용
        groupId: groupId, // 대상 그룹 ID
        purchasedAt: purchasedAt, // 구매 일시
        scannedItems: rawItems, // 스캔된 품목 데이터
      );

      if (context.mounted) { // 완료 시 메시지 안내
        showMessage(context, '영수증 품목 $count개를 구매 체크하고 냉장고에 등록했어요!'); // 안내 팝업
      }
    } catch (error) { // 오류 예외 처리
      if (context.mounted) { // 화면 활성 상태 확인
        showMessage(context, errorMessage(error)); // 예외 메시지 팝업
      }
    }
  }

  Future<void> editList(BuildContext context) async { // 리스트 정보(이름, 날짜) 수정 함수
    final current = store.findGroup(groupId); // 현재 그룹 조회
    if (current == null) return; // 없으면 취소

    final result = await Navigator.of(context).push<GroupFormResult>( // 그룹 수정 페이지 이동
      MaterialPageRoute( // 라우트 생성
        builder: (_) => GroupFormPage( // GroupFormPage 위젯 띄우기
          initialName: current.name, // 기존 이름 전달
          initialDate: current.plannedDate, // 기존 날짜 전달
        ),
      ),
    );

    if (!context.mounted || result == null) return; // 반환 결과가 없으면 처리 안 함

    await runAction( // 스토어 수정 액션 수행
      context, // 컨텍스트
      () => store.editGroup(groupId, result.name, result.date), // 그룹 편집 메서드
    );
  }

  Future<void> deleteList(BuildContext context) async { // 리스트 삭제 함수
    final current = store.findGroup(groupId); // 현재 그룹 가져오기
    if (current == null) return; // 존재하지 않을 시 종료

    final confirmed = await confirmDelete( // 삭제 확인 창 호출
      context, // 컨텍스트
      title: '리스트 삭제', // 창 제목
      description: // 삭제 경고 메시지 내용
      '“${current.name}” 리스트를 삭제할까요?\n\n'
          '내부 품목과 이 리스트에서 등록한 냉장고 재료도 삭제됩니다.\n'
          '기본재료와 다른 리스트의 재료는 유지됩니다.',
    );

    if (!context.mounted || !confirmed) return; // 취소 클릭 시 종료

    final success = await runAction(context, () => store.deleteGroup(groupId)); // 그룹 삭제 실행

    if (context.mounted && success) { // 삭제 성공 시
      Navigator.pop(context); // 이전 화면으로 되돌아가기
    }
  }

  Future<void> addEntry(BuildContext context) async { // 수동 아이템 추가 바텀 시트 열기
    final entry = await showModalBottomSheet<ShoppingEntry>( // 품목 입력 모달 시트 호출
      context: context, // 컨텍스트
      isScrollControlled: true, // 키보드 반응형 스크롤 조절 활성화
      backgroundColor: appBackground, // 배경색 적용
      shape: const RoundedRectangleBorder( // 모서리 둥글게 지정
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)), // 상단 둥근 모서리 적용
      ),
      builder: (_) => const EntrySheet(), // 품목 입력 폼 시트 위젯 반환
    );

    if (!context.mounted || entry == null) return; // 입력값이 없으면 취소

    await runAction(context, () => store.addEntry(groupId, entry)); // 품목 추가 액션 호출
  }

  Future<void> removeEntry(BuildContext context, ShoppingEntry entry) async { // 특정 품목 삭제 처리 함수
    final confirmed = await confirmDelete( // 품목 삭제 confirm 알림 다이얼로그
      context, // 컨텍스트
      title: '품목 삭제', // 제목
      description: // 삭제 설명 문구
      '“${entry.name}” 품목을 삭제할까요?\n\n'
          '이 품목으로 등록한 냉장고 항목도 삭제됩니다.',
    );

    if (!context.mounted || !confirmed) return; // 취소한 경우 함수 종료

    await runAction(context, () => store.deleteEntry(groupId, entry.id)); // 해당 품목 삭제 액션 수행
  }

  Widget progressHeader(ShoppingGroup group) { // 장보기 진행률을 보여주는 상단 헤더 위젯
    final total = group.entries.length; // 총 품목 개수 계산
    final checked = group.checkedCount; // 구매 완료된 품목 개수 계산

    return Container( // 헤더 전체를 둘러싸는 컨테이너
      padding: const EdgeInsets.all(22), // 안쪽 여백 설정
      decoration: const BoxDecoration( // 테두리 구분선 설정
        border: Border(bottom: BorderSide(color: Color(0xFFEDF0F2))), // 하단 경계선
      ),
      child: Row( // 가로 방향 배열
        children: [ // 하위 항목 뷰 리스트
          SizedBox( // 원형 진행 바 상자
            width: 46, // 너비 46픽셀
            height: 46, // 높이 46픽셀
            child: Stack( // 원형 인디케이터 위에 숫자를 겹치기 위한 스택
              alignment: Alignment.center, // 요소들을 중앙에 배치
              children: [ // 스택 내부 위젯들
                SizedBox( // 인디케이터 상자
                  width: 46,
                  height: 46,
                  child: CircularProgressIndicator( // 원형 프로그래스 바 위젯
                    value: total == 0 ? 0.0 : checked / total, // 총 품목 대비 완료 비율 계산
                    strokeWidth: 4, // 선 굵기 4
                    backgroundColor: appSoftGrey, // 배경 트랙 색상
                    color: appGreen, // 활성 진행률 트랙 색상
                  ),
                ),
                Text( // 진행 완료 개수 텍스트
                  '$checked', // 완료된 수량 표시
                  style: const TextStyle(fontWeight: FontWeight.w700), // 굵은 글씨 스타일
                ),
              ],
            ),
          ),
          const SizedBox(width: 18), // 인디케이터와 텍스트 사이 간격
          Expanded( // باقی 가로 공간 확장
            child: Column( // 세로 방향 배열
              crossAxisAlignment: CrossAxisAlignment.start, // 왼쪽 정렬
              children: [ // 진행 상태 텍스트들
                Text( // 진행 상태 메시지
                  total > 0 && checked == total ? '장보기 완료' : '장보기 진행중', // 조건부 문구 반환
                  style: const TextStyle( // 폰트 스타일 설정
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6), // 텍스트 간격
                Text( // 구매 완료 비율 상세 표시
                  '$checked / $total 품목 구매 완료', // 체크 현황 텍스트
                  style: const TextStyle(color: appTextSecondary, fontSize: 14), // 스타일 지정
                ),
                if (group.plannedDate != null) ...[ // 장보기 예정 날짜가 지정된 경우
                  const SizedBox(height: 5), // 간격
                  Text( // 예정일 텍스트 표시
                    '예정일 ${formatDate(group.plannedDate!)}', // 날짜 포맷 적용 텍스트
                    style: const TextStyle( // 스타일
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

  Widget entryTile( // 장보기 품목 하나의 타일 뷰 위젯
      BuildContext context, // 빌드 컨텍스트
      ShoppingGroup group, // 포함된 그룹 데이터
      ShoppingEntry entry, // 해당 품목 데이터
      ) {
    final String status; // 구매 및 냉장고 반영 상태 표시 문자열

    if (!entry.checked) { // 미구매 상태인 경우
      status = '구매 전';
    } else if (!group.fridgeEnabled) { // 리스트 전체의 냉장고 등록 설정이 꺼진 경우
      status = '구매 완료 · 냉장고 미등록';
    } else if (!entry.registered) { // 구매는 했으나 냉장고에 미반영된 대기 상태
      status = '구매 완료 · 냉장고 반영 대기';
    } else { // 최종 냉장고에 등록까지 완료된 상태
      status = '구매 완료 · 냉장고 등록됨';
    }

    return Padding( // 각 타일 아래 간격을 주기 위한 패딩
      padding: const EdgeInsets.only(bottom: 12), // 아래 패딩 12픽셀
      child: surface( // 커스텀 카드리프 패널 적용
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8), // 패딩 설정
        child: ListTile( // 머티리얼 리스트 타일 위젯
          leading: Checkbox( // 구매 체크 여부를 토글하는 체크박스
            value: entry.checked, // 체크된 값 연결
            activeColor: appGreen, // 체크 시 선택되는 액티브 색상
            onChanged: store.busy // 작업 중일 땐 체크 변경 금지
                ? null
                : (checked) => runAction( // 체크 변경 시 비동기 처리 수행
              context,
                  () => store.checkEntry(groupId, entry.id, checked ?? false), // 품목 체크 업데이트
            ),
          ),
          title: Text( // 품목 이름 텍스트
            entry.name, // 입력된 품목 명칭
            style: TextStyle( // 스타일 설정
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: entry.checked ? appTextSecondary : appTextPrimary, // 구매 완료 시 흐린 색상
              decoration: entry.checked ? TextDecoration.lineThrough : null, // 구매 완료 시 취소선 표시
            ),
          ),
          subtitle: Column( // 카테고리/수량 및 상태 표시 열
            crossAxisAlignment: CrossAxisAlignment.start, // 왼쪽 정렬
            children: [
              const SizedBox(height: 5), // 간격
              Text( // 카테고리 명 및 수량 문자열
                '${entry.category}' // 품목 카테고리
                    '${entry.quantity.isEmpty ? "" : " · ${entry.quantity}"}', // 수량이 존재하는 경우 구분 기호 추가
              ),
              if (entry.memo.isNotEmpty) Text(entry.memo), // 입력된 메모가 있을 때만 텍스트 표시
              const SizedBox(height: 5), // 간격
              Text( // 품목 처리 상태 문구 표시
                status, // 위에서 계산한 status 문자열
                style: TextStyle( // 텍스트 스타일
                  fontSize: 12, // 크기 12
                  color: // 상태별 텍스트 컬러 다원화
                  entry.checked && entry.registered && group.fridgeEnabled
                      ? appGreen
                      : appTextSecondary,
                ),
              ),
            ],
          ),
          trailing: IconButton( // 우측 삭제 아이콘 버튼
            tooltip: '품목 삭제', // 툴팁
            onPressed: store.busy ? null : () => removeEntry(context, entry), // 삭제 액션 핸들러 호출
            icon: const Icon(Icons.close, size: 20, color: appTextSecondary), // X 아이콘
          ),
        ),
      ),
    );
  }

  Widget registrationPanel(BuildContext context, ShoppingGroup group) { // 하단 냉장고 일괄 반영 제어 패널
    return Container( // 패널 외곽 상자
      width: double.infinity, // 전체 폭을 100% 사용
      padding: const EdgeInsets.all(14), // 내부 여백 14
      decoration: BoxDecoration( // 배경 및 모서리 설정
        color: group.fridgeEnabled ? appMintLight : appSoftGrey, // 활성화 여부에 따라 연민트/회색 배경
        borderRadius: BorderRadius.circular(18), // 둥근 모서리 곡률 18
      ),
      child: Column( // 세로 방향배치
        crossAxisAlignment: CrossAxisAlignment.start, // 왼쪽 정렬
        children: [
          Row( // 연동 정보 및 변경 버튼 행
            children: [
              Icon( // 냉장고 아이콘
                group.fridgeEnabled ? Icons.kitchen : Icons.kitchen_outlined, // 활성 유무 아이콘
                color: group.fridgeEnabled ? appGreen : appTextSecondary, // 색상 설정
                size: 21, // 크기 21
              ),
              const SizedBox(width: 8), // 아이콘과 문구 사이 여백
              Expanded( // 타이틀 텍스트 가로 너비 채우기
                child: Text( // 냉장고 등록 활성화 상태 표시
                  group.fridgeEnabled ? '냉장고 등록 활성' : '냉장고 미등록', // 상태 문구
                  style: const TextStyle( // 폰트 스타일
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (group.fridgeEnabled) // 냉장고 연동 옵션이 ON 상태인 경우
                TextButton( // 미등록으로 변경할 수 있는 버튼
                  onPressed: store.busy // 바쁜 상태일 땐 클릭 불가
                      ? null
                      : () => runAction( // 연동 해제 동작 수행
                    context,
                        () => store.disableGroup(groupId), // 냉장고 그룹 비활성화 API
                    successMessage: '이 리스트를 냉장고와 AI 추천에서 제외했어요.', // 안내 문구
                  ),
                  child: const Text('미등록으로 변경', style: TextStyle(fontSize: 12)), // 버튼 문구
                ),
            ],
          ),
          const SizedBox(height: 5), // 요소 간격
          Text( // 상태 안내 서브 설명 문구
            group.fridgeEnabled
                ? '추가 체크 품목 ${group.pendingCount}개가 반영 대기 중이에요.' // 대기 중인 항목 개수 알려줌
                : '체크만으로는 냉장고에 들어가지 않아요.', // 연동 off 시 안내 문구
            style: const TextStyle( // 스타일
              fontSize: 12,
              height: 1.5,
              color: appTextSecondary,
            ),
          ),
          const SizedBox(height: 10), // 버튼과의 간격
          SizedBox( // 폭 확장을 위한 상자
            width: double.infinity, // 버튼 가로 가득 채우기
            child: FilledButton.icon( // 아이콘 포함 채움 형태 버튼
              onPressed: store.busy || group.checkedCount == 0 // 바쁘거나 체크된 항목이 0개면 비활성화
                  ? null
                  : () => runAction( // 냉장고 반영 액션 수행
                context,
                    () => store.registerGroup(groupId), // 체크된 항목 냉장고 등록
                successMessage: '체크한 품목을 냉장고에 반영했어요.', // 성공 완료 팝업 메시지
              ),
              icon: const Icon(Icons.check_circle_outline, size: 20), // 체크 아이콘
              label: Text( // 버튼 내부 텍스트 라벨
                group.fridgeEnabled
                    ? '체크 품목 반영'
                    : '냉장고에 등록 (${group.checkedCount})', // 체크된 수량 문구 렌더링
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) { // 화면 메인 빌드 메서드
    return AnimatedBuilder( // 스토어 데이터 변동을 수신하여 위젯 리빌드하는 래퍼
      animation: store, // 리스너 대상 ChangeNotifier 스토어
      builder: (context, _) { // 빌더 콜백
        final group = store.findGroup(groupId); // 스토어에서 해당 그룹 조회

        if (group == null) { // 그룹 데이터를 찾지 못했을 때
          return const Scaffold(backgroundColor: appBackground); // 기본 배경 화면 리턴
        }

        return PopScope( // 뒤로가기 제어 및 팝 제약 위젯
          canPop: !store.busy, // 스토어가 동작 중(busy)일 땐 뒤로가기 차단
          child: Scaffold( // 화면 뼈대 Scaffold
            appBar: AppBar( // 상단 앱바
              centerTitle: true, // 타이틀 중앙 정렬
              title: Text( // 장보기 리스트 이름 타이틀
                group.name, // 선택된 리스트명
                maxLines: 1, // 1줄 한정
                overflow: TextOverflow.ellipsis, // 넘치는 텍스트는 ... 처리
                style: const TextStyle( // 타이틀 스타일
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                ),
              ),
              actions: [ // 상단 우측 메뉴 버튼
                PopupMenuButton<String>( // 팝업 옵션 메뉴 버튼
                  enabled: !store.busy, // 바쁜 경우 비활성화
                  tooltip: '리스트 메뉴', // 툴팁
                  icon: const Icon(Icons.more_vert), // 수직 점3개 아이콘
                  onSelected: (value) async { // 팝업 메뉴 아이템 선택 이벤트
                    switch (value) {
                      case 'edit': // 수정 메뉴 선택
                        await editList(context); // 수정 처리 실행
                        break;
                      case 'duplicate': // 복제 메뉴 선택
                        await runAction( // 복제 동작 수행
                          context,
                              () => store.duplicateGroup(groupId), // 복제 호출
                          successMessage: '리스트를 복제했어요.', // 완료 메시지
                        );
                        break;
                      case 'delete': // 삭제 메뉴 선택
                        await deleteList(context); // 삭제 처리 실행
                        break;
                    }
                  },
                  itemBuilder: (_) => const [ // 팝업 항목 구성 리스트
                    PopupMenuItem<String>(value: 'edit', child: Text('리스트 수정')), // 수정 메뉴
                    PopupMenuItem<String>( // 복제 메뉴
                      value: 'duplicate',
                      child: Text('리스트 복제'),
                    ),
                    PopupMenuItem<String>( // 삭제 메뉴
                      value: 'delete',
                      child: Text(
                        '리스트 삭제',
                        style: TextStyle(color: Colors.redAccent), // 삭제 메뉴 빨간색 강조
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 8), // 여백
              ],
            ),
            body: Column( // 화면 본문 레이아웃
              children: [
                if (store.busy) // 작업 수행 중인 경우
                  const LinearProgressIndicator(minHeight: 2, color: appGreen), // 프로그래스 바 표시
                progressHeader(group), // 상단 진행률 프로그래스 헤더
                Expanded( // 본문 스크롤 및 비어있음 안내 영역
                  child: group.entries.isEmpty // 품목 목록이 비어 있는 경우
                      ? const Center( // 화면 중앙 정렬
                    child: SingleChildScrollView( // 스크롤 가능 래핑
                      padding: EdgeInsets.all(24), // 여백
                      child: Column( // 빈 화면 안내 문구 컨테이너
                        mainAxisSize: MainAxisSize.min, // 최소 높이
                        children: [
                          Icon( // 쇼핑 카트 모양 아이콘
                            Icons.shopping_cart_outlined,
                            size: 72,
                            color: Color(0xFF99A9BE),
                          ),
                          SizedBox(height: 28), // 간격
                          Text( // 품목 없음 기본 안내 타이틀
                            '아직 추가된 품목이 없어요',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(height: 14), // 간격
                          Text( // 품목 추가 유도 문구
                            '아래 버튼을 눌러 품목을 추가하세요',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: appTextSecondary),
                          ),
                        ],
                      ),
                    ),
                  )
                      : ListView( // 품목이 존재하는 경우 스크롤 리스트
                    padding: const EdgeInsets.all(20), // 전체 패딩 20
                    children: [
                      const Padding( // 안내글 패딩
                        padding: EdgeInsets.only(bottom: 14), // 하단 패딩 14
                        child: Text( // 사용 가이드 텍스트
                          '구매한 물건을 체크하세요.\n'
                              '냉장고 등록은 아래에서 별도로 할 수 있어요.',
                          style: TextStyle(
                            fontSize: 12,
                            color: appTextSecondary,
                            height: 1.5,
                          ),
                        ),
                      ),
                      ...group.entries.map( // 품목 리스트를 entryTile 목록으로 매핑
                            (entry) => entryTile(context, group, entry), // 타일 위젯 생성 함수 매핑
                      ),
                    ],
                  ),
                ),
              ],
            ),
            bottomNavigationBar: SafeArea( // 화면 아래 하단 바 영역
              top: false, // 위쪽 안심 영역 무시
              child: Padding( // 안쪽 여백
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 16), // 여백 값 설정
                child: Column( // 하단 패널 및 추가 버튼 세로 배치
                  mainAxisSize: MainAxisSize.min, // 최소 높이
                  children: [
                    registrationPanel(context, group), // 냉장고 등록 처리 패널 위젯
                    const SizedBox(height: 10), // 요소 간격
                    Row( // 직접 추가 / 영수증 스캔 가로 버튼 그룹
                      children: [
                        Expanded( // 가로 폭 50% 분할
                          child: OutlinedButton.icon( // 직접 추가 아웃라인 버튼
                            onPressed: store.busy // 처리 중이면 비활성화
                                ? null
                                : () => addEntry(context), // 직접 추가 시트 표시
                            icon: const Icon(Icons.add), // 플러스 아이콘
                            label: const Text('직접 추가'), // 버튼 문구
                          ),
                        ),
                        const SizedBox(width: 10), // 버튼 사이 간격
                        Expanded( // 가로 폭 50% 분할
                          child: FilledButton.icon( // 영수증 스캔 채움 버튼
                            onPressed: store.busy // 처리 중이면 비활성화
                                ? null
                                : () => scanReceiptAndRegister(context), // 영수증 스캔 호출
                            style: FilledButton.styleFrom( // 버튼 모양/색상 커스텀
                              backgroundColor: const Color(0xFF202939), // 다크 컨트라스트 배경색
                            ),
                            icon: const Icon(Icons.receipt_long_outlined), // 영수증 아이콘
                            label: const Text('영수증 스캔'), // 버튼 라벨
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

class EntrySheet extends StatefulWidget { // 수동 품목 추가를 위한 바텀 시트 위젯
  const EntrySheet({super.key}); // 생성자

  @override
  State<EntrySheet> createState() => _EntrySheetState(); // 상태 생성
}

class _EntrySheetState extends State<EntrySheet> { // 품목 추가 시트의 내부 상태 클래스
  final nameController = TextEditingController(); // 품목 이름 컨트롤러
  final quantityController = TextEditingController(); // 수량/단위 컨트롤러
  final memoController = TextEditingController(); // 메모 입력 컨트롤러

  String category = '기타'; // 기본 카테고리값

  static const categories = [ // 드롭다운에 표시할 식재료 카테고리 배열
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
  void dispose() { // 위젯 제거 시 리소스 해제
    nameController.dispose(); // 컨트롤러 해제
    quantityController.dispose(); // 컨트롤러 해제
    memoController.dispose(); // 컨트롤러 해제
    super.dispose(); // 상위 메서드 실행
  }

  void submit() { // 입력 결과 제출 및 모달 닫기
    final name = nameController.text.trim(); // 공백 제거된 품목명
    if (name.isEmpty) return; // 이름이 없으면 진행하지 않음

    Navigator.pop( // 작성된 아이템 객체를 리턴하며 바텀시트 종료
      context,
      ShoppingEntry( // 새 쇼핑 엔트리 생성
        id: newId(), // 유일한 랜덤 ID 생성
        name: name, // 품목명
        quantity: quantityController.text.trim(), // 수량 문자열
        category: category, // 카테고리
        memo: memoController.text.trim(), // 메모 문자열
      ),
    );
  }

  @override
  Widget build(BuildContext context) { // UI 빌드 메서드
    final valid = nameController.text.trim().isNotEmpty; // 필수항목(이름) 입력 검사

    return SafeArea( // 소프트키보드 및 가상 바 영역 대응
      top: false, // 상단 안심 영역 제외
      child: SingleChildScrollView( // 키보드 등장 시 스크롤 되도록 설정
        padding: EdgeInsets.fromLTRB( // 모달 내부 여백 설정
          22,
          14,
          22,
          MediaQuery.of(context).viewInsets.bottom + 22, // 키보드가 올라올 때 여백 확보
        ),
        child: Column( // 모달 내부 뷰 요소 세로 배열
          mainAxisSize: MainAxisSize.min, // 최소 높이 래핑
          crossAxisAlignment: CrossAxisAlignment.start, // 왼쪽 정렬
          children: [
            Center( // 모달 상단 드래그 핸더 중앙 배치
              child: Container( // 드래그 핸들 핀 박스
                width: 42,
                height: 5,
                decoration: BoxDecoration( // 핸들 라운드 스타일
                  color: const Color(0xFFDDE1E6),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 24), // 간격
            const Text( // 모달 타이틀
              '아이템 추가',
              style: TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.w800,
                color: appTextPrimary,
              ),
            ),
            const SizedBox(height: 24), // 간격
            TextField( // 품목명 입력 텍스트 필드
              controller: nameController, // 컨트롤러 연결
              autofocus: true, // 시트 렌더링 후 자동 키보드 포커싱
              maxLength: 50, // 최대 글자 수 50자
              decoration: const InputDecoration( // 입력 필드 데코레이션
                hintText: '품목명',
                counterText: '',
                prefixIcon: Icon(Icons.shopping_cart_outlined),
              ),
              onChanged: (_) => setState(() {}), // 입력 시마다 저장 버튼 유효성 실시간 업데이트
            ),
            const SizedBox(height: 16), // 간격
            Row( // 수량 및 분류 입력 가로 열
              children: [
                Expanded( // 수량 입력란 확장
                  child: TextField( // 수량 텍스트 필드
                    controller: quantityController, // 컨트롤러 지정
                    maxLength: 30, // 30자 제한
                    decoration: const InputDecoration( // 힌트 데코레이션
                      hintText: '수량 (선택)',
                      counterText: '',
                    ),
                  ),
                ),
                const SizedBox(width: 12), // 가로 간격
                Expanded( // 카테고리 드롭다운 확장
                  child: DropdownButtonFormField<String>( // 카테고리 폼 드롭다운
                    initialValue: category, // 초기 지정값
                    isExpanded: true, // 폭 전체 사용
                    decoration: const InputDecoration(labelText: '분류'), // 라벨 문구
                    items: categories.map((value) { // 리스트 변환 맵
                      return DropdownMenuItem<String>( // 각 카테고리 항목 메뉴
                        value: value,
                        child: Text(value),
                      );
                    }).toList(),
                    onChanged: (value) { // 드롭다운 항목 변경 시 핸들러
                      if (value != null) {
                        setState(() => category = value); // 선택값 업데이트
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16), // 간격
            TextField( // 메모 입력 텍스트 필드
              controller: memoController, // 컨트롤러 지정
              maxLength: 150, // 최대 글자 수 150자
              minLines: 1, // 최소 1줄
              maxLines: 3, // 최대 3줄 확장
              decoration: const InputDecoration( // 입력 필드 데코레이션
                hintText: '메모 (선택)',
                counterText: '',
                prefixIcon: Icon(Icons.notes_outlined),
              ),
            ),
            const SizedBox(height: 22), // 버튼과의 간격
            SizedBox( // 너비 100% 지정을 위한 Box
              width: double.infinity, // 전체 폭 가득 채움
              child: FilledButton.icon( // 추가하기 실행 버튼
                onPressed: valid ? submit : null, // 품목명 입력 시에만 활성화
                icon: const Icon(Icons.add), // 플러스 아이콘
                label: const Text('추가하기'), // 버튼 문구
              ),
            ),
          ],
        ),
      ),
    );
  }
}
