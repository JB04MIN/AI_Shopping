part of 'smart_grocery_app.dart'; // smart_grocery_app.dart의 파트 파일 지정

// =============================================================================
// 빈 화면
// =============================================================================

class EmptyState extends StatelessWidget { // 데이터가 없을 때 띄우는 공통 빈 화면 위젯
  final IconData icon; // 표시할 대표 아이콘
  final String title; // 메인 타이틀 문구
  final String description; // 상세 설명 문구
  final String? buttonLabel; // 하단 버튼 문구 (선택 사항)
  final VoidCallback? onPressed; // 버튼 클릭 이벤트 핸들러
  final Widget? footer; // 추가 하단 뷰 요소 (선택 사항)

  const EmptyState({ // 생성자
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.buttonLabel,
    this.onPressed,
    this.footer,
  });

  @override
  Widget build(BuildContext context) { // 화면 빌드 메서드
    return LayoutBuilder( // 화면 제약 조건을 받는 레이아웃 빌더
      builder: (context, constraints) { // 제약 조건 기반 반응형 빌더
        return SingleChildScrollView( // 스크롤 가능 래퍼
          padding: const EdgeInsets.all(28), // 여백 설정 28
          child: ConstrainedBox( // 최소 높이를 보장하는 박스
            constraints: BoxConstraints( // 높이 제약조건
              minHeight: constraints.maxHeight > 56 // 최대 높이가 56 이상이면 계산된 최소 높이 지정
                  ? constraints.maxHeight - 56
                  : 0,
            ),
            child: Column( // 세로 중앙 정렬 레이아웃
              mainAxisAlignment: MainAxisAlignment.center, // 세로 기준 중앙 정렬
              children: [ // 하위 구성 위젯 리스트
                Container( // 아이콘 수식 배경 원형 컨테이너
                  width: 136, // 너비 136
                  height: 136, // 높이 136
                  decoration: const BoxDecoration( // 원형 데코레이션
                    color: appMintLight, // 연민트 배경색
                    shape: BoxShape.circle, // 동그라미 형태
                  ),
                  child: Icon(icon, size: 64, color: const Color(0xFF73C9A7)), // 메인 아이콘 표시
                ),
                const SizedBox(height: 32), // 간격 32
                Text( // 타이틀 텍스트
                  title, // 제목 문자열
                  textAlign: TextAlign.center, // 가운데 정렬
                  style: const TextStyle( // 폰트 스타일
                    fontSize: 23,
                    fontWeight: FontWeight.w700,
                    color: appTextPrimary,
                    letterSpacing: -0.6,
                  ),
                ),
                const SizedBox(height: 16), // 간격 16
                Text( // 상세 설명 텍스트
                  description, // 설명 문자열
                  textAlign: TextAlign.center, // 가운데 정렬
                  style: const TextStyle( // 폰트 스타일
                    fontSize: 15,
                    color: appTextSecondary,
                    height: 1.7,
                  ),
                ),
                const SizedBox(height: 36), // 간격 36
                ?footer, // 푸터 위젯이 존재할 때 표시
                if (buttonLabel case final label?) // 버튼 라벨이 존재하는 경우
                  SizedBox( // 너비 확장 상자
                    width: double.infinity, // 전체 너비 채우기
                    child: FilledButton.icon( // 채움 형태의 버튼
                      onPressed: onPressed, // 콜백 연결
                      icon: const Icon(Icons.add), // 플러스 아이콘
                      label: Text(label), // 버튼 텍스트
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
// 기본재료 / 알레르기 공통 선택 페이지
// =============================================================================

class SelectionPage extends StatefulWidget { // 공통 선택(기본재료/알레르기) 페이지 위젯
  final String title; // 앱바 제목
  final String heading; // 상단 헤더 문구
  final String description; // 사용 설명 문구
  final List<String> options; // 선택 가능한 칩 옵션 리스트
  final List<String> initial; // 초기 선택 항목 리스트
  final String hint; // 직접 입력 필드 힌트
  final String saveLabel; // 저장 버튼 문구
  final String notice; // 하단 유의사항 문구

  const SelectionPage({ // 생성자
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
  State<SelectionPage> createState() => _SelectionPageState(); // 상태 객체 생성
}

class _SelectionPageState extends State<SelectionPage> { // 공통 선택 페이지의 상태 관리 클래스
  final controller = TextEditingController(); // 커스텀 항목 입력 필드 컨트롤러
  late final List<String> selected; // 현재 선택된 항목 리스트

  @override
  void initState() { // 위젯 초기화 시 실행
    super.initState(); // 상위 초기화

    final seen = <String>{}; // 중복 검사용 정규화 세트

    selected = widget.initial // 초기 선택값 항목 정제 및 중복 제거
        .map((value) => value.trim()) // 공백 제거
        .where((value) => value.isNotEmpty && seen.add(normalizeName(value))) // 비어있지 않고 중복이 아니면 추출
        .toList(); // 리스트 변환
  }

  @override
  void dispose() { // 위젯 소멸 시 실행
    controller.dispose(); // 컨트롤러 메모리 해제
    super.dispose(); // 상위 디스포즈 실행
  }

  bool contains(String value) { // 리스트 포함 여부 검사 함수
    return selected.any((item) => normalizeName(item) == normalizeName(value)); // 정규화 비교
  }

  void toggle(String value, bool checked) { // 항목 선택/해제 토글 함수
    setState(() { // 화면 상태 갱신
      if (checked) { // 선택된 경우
        if (!contains(value)) selected.add(value); // 목록에 없으면 추가
      } else { // 해제된 경우
        selected.removeWhere( // 정규화 이름 비교 후 제거
              (item) => normalizeName(item) == normalizeName(value),
        );
      }
    });
  }

  void addCustom() { // 커스텀 입력 항목 추가 함수
    final value = controller.text.trim(); // 입력창 텍스트 정제

    if (value.isEmpty) return; // 비어있으면 종료

    if (!contains(value)) { // 기존 선택목록에 없으면
      setState(() => selected.add(value)); // 목록에 추가 및 갱신
    }

    controller.clear(); // 입력 창 비우기
  }

  void save() { // 저장 후 화면 닫기 처리 함수
    addCustom(); // 미반영 입력 텍스트 자동 추가
    Navigator.pop(context, List<String>.from(selected)); // 선택된 목록을 복사해 전달하고 닫기
  }

  @override
  Widget build(BuildContext context) { // 화면 UI 구성
    return Scaffold( // 메인 뼈대 Scaffold
      appBar: AppBar(title: Text(widget.title)), // 타이틀 앱바
      body: ListView( // 스크롤 리스트 뷰
        padding: const EdgeInsets.all(22), // 패딩 22
        children: [ // 하위 위젯 목록
          Container( // 상단 헤더 서식 상자
            padding: const EdgeInsets.all(22), // 안쪽 여백
            decoration: BoxDecoration( // 카드 데코레이션
              color: appMintLight, // 연민트 배경색
              borderRadius: BorderRadius.circular(24), // 모서리 곡률 24
            ),
            child: Column( // 헤더 내용 세로 배열
              crossAxisAlignment: CrossAxisAlignment.start, // 왼쪽 정렬
              children: [
                const Icon(Icons.checklist_outlined, color: appGreen, size: 36), // 체크리스트 아이콘
                const SizedBox(height: 16), // 간격 16
                Text( // 헤더 제목 텍스트
                  widget.heading,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    height: 1.4,
                    color: appTextPrimary,
                  ),
                ),
                const SizedBox(height: 12), // 간격 12
                Text( // 헤더 상세 설명
                  widget.description,
                  style: const TextStyle(color: appTextSecondary, height: 1.6),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24), // 간격 24
          Wrap( // 선택 가능 기본 옵션 칩 배열 라인
            spacing: 8, // 가로 간격 8
            runSpacing: 8, // 세로 줄간격 8
            children: widget.options.map((value) { // 옵션 배열을 FilterChip으로 매핑
              return FilterChip( // 토글 필터 칩 위젯
                label: Text(value), // 칩 라벨 텍스트
                selected: contains(value), // 현재 선택 상태 여부
                selectedColor: appMintLight, // 선택 시 배경색
                checkmarkColor: appGreen, // 체크마크 색상
                onSelected: (checked) => toggle(value, checked), // 선택 이벤트 토글
              );
            }).toList(),
          ),
          const SizedBox(height: 24), // 간격 24
          TextField( // 신규 항목 직접 입력 텍스트 필드
            controller: controller, // 입력 컨트롤러
            maxLength: 40, // 최대 40자 제한
            textInputAction: TextInputAction.done, // 완료 키 설정
            decoration: InputDecoration( // 텍스트 필드 스타일
              hintText: widget.hint, // 입력 힌트 문구
              counterText: '', // 글자 수 숨김
              suffixIcon: IconButton( // 우측 추가 버튼
                tooltip: '항목 추가', // 툴팁
                onPressed: addCustom, // 클릭 시 커스텀 항목 추가
                icon: const Icon(Icons.add_circle, color: appGreen), // 플러스 아이콘
              ),
            ),
            onSubmitted: (_) => addCustom(), // 키보드 엔터 입력 시 추가
          ),
          const SizedBox(height: 24), // 간격 24
          Text( // 선택한 항목 수량 표시 텍스트
            '선택한 항목 ${selected.length}개',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12), // 간격 12
          if (selected.isEmpty) // 선택 항목이 없는 경우
            const Text( // 빈 선택 안내 문구
              '선택한 항목이 없어요.',
              style: TextStyle(color: appTextSecondary),
            ),
          Wrap( // 최종 선택된 항목 삭제용 칩 목록
            spacing: 8, // 가로 간격
            runSpacing: 8, // 줄간격
            children: selected.map((value) { // 선택 리스트를 InputChip으로 매핑
              return InputChip( // 삭제 가능 칩 위젯
                label: Text(value), // 항목 라벨
                backgroundColor: appMintLight, // 배경색
                onDeleted: () => toggle(value, false), // 삭제 버튼 누를 시 선택 해제
              );
            }).toList(),
          ),
          const SizedBox(height: 26), // 간격 26
          Text( // 하단 유의사항 문구 표시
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
      bottomNavigationBar: SafeArea( // 하단 안심 영역 내 저장 버튼
        top: false, // 위쪽 안심 영역 무시
        child: Padding( // 안쪽 여백
          padding: const EdgeInsets.fromLTRB(22, 12, 22, 20), // 패딩 설정
          child: FilledButton(onPressed: save, child: Text(widget.saveLabel)), // 저장 버튼
        ),
      ),
    );
  }
}

// =============================================================================
// 안전 안내 / 레시피 UI
// =============================================================================

class BulletList extends StatelessWidget { // 불릿 기호(•) 목록 구성 위젯
  final List<String> items; // 문장 리스트 데이터

  const BulletList({super.key, required this.items}); // 생성자

  @override
  Widget build(BuildContext context) { // UI 빌드 메서드
    return Column( // 세로 목록 레이아웃
      crossAxisAlignment: CrossAxisAlignment.start, // 왼쪽 정렬
      children: items.map((item) { // 각 문장을 불릿 행으로 매핑
        return Padding( // 항목 간 간격 패딩
          padding: const EdgeInsets.only(bottom: 7), // 하단 여백 7
          child: Row( // 불릿 기호와 텍스트를 나란히 배치하는 행
            crossAxisAlignment: CrossAxisAlignment.start, // 상단 맞춤 정렬
            children: [
              const Text('•  ', style: TextStyle(color: appTextSecondary)), // 불릿 점 기호
              Expanded( // 텍스트 영역 가로 넓히기
                child: Text( // 실제 문장 내용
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

class SafetyNotice extends StatelessWidget { // 섭취 안전 주의사항 카카오 Expansion 카드 위젯
  final bool recipe; // 레시피 전용 주의사항 포함 여부

  const SafetyNotice({super.key, this.recipe = false}); // 생성자

  @override
  Widget build(BuildContext context) { // UI 빌드 메서드
    return Card( // 평면 카드 뷰 위젯
      elevation: 0, // 그림자 제거
      color: const Color(0xFFFFF4DE), // 연한 주황빛 배경색
      child: ExpansionTile( // 아코디언 스타일 접기/펴기 타일
        leading: const Icon(Icons.info_outline, color: Colors.brown), // 안내 아이콘
        title: const Text( // 카드 메인 타이틀
          '섭취 전 확인',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        subtitle: const Text( // 서브 타이틀 문구
          '제품 표시 우선 · AI 날짜는 참고용',
          style: TextStyle(fontSize: 12),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14), // 접혀진 드롭다운 내부 여백
        children: [ // 펼쳤을 때 표시될 내용 목록
          BulletList( // 안전 수칙 불릿 목록
            items: [
              '제품 소비기한과 보관 지침을 먼저 확인하세요.',
              'AI 예상일은 실제 소비기한이나 섭취 안전성을 보장하지 않아요.',
              '구매 전 보관 이력·개봉 여부·보관 온도에 따라 달라져요.',
              '겉모습과 냄새만으로 안전하다고 판단할 수 없어요.',
              '부패가 의심되면 사용하지 마세요. 가열로 안전해지지 않을 수 있어요.',
              if (recipe) '알레르기 성분과 조리 과정의 교차접촉 가능성을 확인하세요.', // 레시피용 조건부 주의사항
            ],
          ),
        ],
      ),
    );
  }
}

class RecipePhotoView extends StatelessWidget { // 레시피 이미지 뷰어 및 정보 표시 위젯
  final Future<RecipePhoto?> photo; // 레시피 사진 비동기 객체

  const RecipePhotoView({super.key, required this.photo}); // 생성자

  Future<void> showFailure( // 이미지 로드 실패 사유 표시 다이얼로그 함수
      BuildContext context, {
        required String title,
        required String detail,
      }) async {
    await showDialog<void>( // 다이얼로그 호출
      context: context,
      builder: (dialogContext) {
        return AlertDialog( // 알림 다이얼로그
          title: Text(title), // 오류 제목
          content: SingleChildScrollView( // 상세 에러 텍스트 스크롤 영역
            child: SelectableText( // 선택/복사 가능 텍스트
              detail,
              style: const TextStyle(fontSize: 13, height: 1.6),
            ),
          ),
          actions: [ // 하단 버튼 모음
            TextButton( // 오류 원인 클립보드 복사 버튼
              onPressed: () async {
                await Clipboard.setData( // 클립보드에 데이터 저장
                  ClipboardData(text: '$title\n\n$detail'),
                );

                if (dialogContext.mounted) {
                  showMessage(dialogContext, '실패 원인을 복사했어요.'); // 토스트 안내 팝업
                }
              },
              child: const Text('내용 복사'),
            ),
            FilledButton( // 닫기 버튼
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('닫기'),
            ),
          ],
        );
      },
    );
  }

  Widget placeholder(BuildContext context, String text, {String? detail}) { // 플레이스홀더 및 상태 박스 뷰
    return Container( // 플레이스홀더 렌더링 박스
      width: double.infinity,
      height: double.infinity,
      color: appMintLight, // 기본 배경색 지정
      padding: const EdgeInsets.all(6), // 안쪽 여백
      child: Column( // 중앙 세로 정렬
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon( // 상태별 아이콘 표시 (정상/오류)
            detail == null
                ? Icons.restaurant_outlined
                : Icons.broken_image_outlined,
            color: appTextSecondary,
            size: 26,
          ),
          const SizedBox(height: 5), // 간격
          Text( // 상태 문구
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11, color: appTextSecondary),
          ),
          if (detail != null) // 에러 상세 내용이 있는 경우
            TextButton( // 실패 사유 확인 버튼
              onPressed: () =>
                  showFailure(context, title: text, detail: detail), // 실패 창 호출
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

  Future<void> showSource(BuildContext context, RecipePhoto result) async { // 이미지 출처/저작권 다이얼로그
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog( // 저작권 및 이미지 출처 다이얼로그
          title: const Text('사진 출처와 이용 조건'),
          content: SingleChildScrollView( // 정보 텍스트 스크롤 영역
            child: SelectableText( // 선택 복사 가능한 출처 정보 텍스트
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
          actions: [ // 다이얼로그 액션 버튼들
            TextButton( // 출처 주소 복사 버튼
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: result.source));

                if (dialogContext.mounted) {
                  showMessage(dialogContext, '출처 주소를 복사했어요.');
                }
              },
              child: const Text('주소 복사'),
            ),
            FilledButton( // 닫기 버튼
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('닫기'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) { // 사진 뷰 빌드 메서드
    return FutureBuilder<RecipePhoto?>( // 사진 비동기 로딩을 다루는 퓨처 빌더
      future: photo, // 로딩할 퓨처 객체
      builder: (context, snapshot) { // 빌더 콜백
        final completed = snapshot.connectionState == ConnectionState.done; // 로딩 완료 여부 판단
        final result = completed && !snapshot.hasError ? snapshot.data : null; // 로드된 레시피 데이터

        final Widget imageContent; // 로딩/결과 상태에 따른 최종 렌더링 위젯

        if (!completed) { // 완료 전 로딩 중 상태
          imageContent = placeholder(context, '사진 검색 중');
        } else if (snapshot.hasError) { // 검색 실패 오류 발생 상태
          imageContent = placeholder(
            context,
            '사진 검색 실패',
            detail: snapshot.error.toString(),
          );
        } else if (result == null) { // 데이터 검색 결과 없음
          imageContent = placeholder(
            context,
            '사진 없음',
            detail:
            '사진 검색이 끝났지만 사진 정보가 없습니다.\n\n'
                '새 사진 서비스 코드가 적용되었는지 확인하고 '
                '앱을 완전히 재시작해 주세요.',
          );
        } else { // 사진 정보 로드 성공 시 네트워크 이미지 렌더링
          imageContent = Image.network( // 네트워크 이미지 뷰
            result.url, // 이미지 URL
            fit: BoxFit.cover, // 이미지 종횡비 채우기
            semanticLabel: '요리 완성 예시 사진', // 접근성 라벨
            loadingBuilder: (context, child, loadingProgress) { // 이미지 다운로드 진행률 처리
              if (loadingProgress == null) { // 로딩 완료 시 이미지 렌더링
                return child;
              }

              return placeholder(context, '사진 불러오는 중'); // 다운로드 중 플레이스홀더
            },
            errorBuilder: (context, error, stackTrace) { // 이미지 디코딩/네트워크 오류 처리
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

              debugPrint('[RecipePhoto] 이미지 표시 실패\n$detail'); // 콘솔 에러 디버깅 로깅

              return placeholder(context, '사진 로딩 실패', detail: detail); // 실패 플레이스홀더 반환
            },
          );
        }

        return SizedBox( // 이미지 전체 구성 상자
          width: 108, // 너비 108픽셀
          child: Column( // 사진 및 하단 출처 버튼 세로 구성
            mainAxisSize: MainAxisSize.min, // 최소 크기
            children: [
              SizedBox( // 이미지 둥근 모서리 박스
                height: 100, // 높이 100픽셀
                width: 108, // 너비 108픽셀
                child: ClipRRect( // 라운드 깎기 래퍼
                  borderRadius: BorderRadius.circular(12), // 모서리 곡률 12
                  child: imageContent, // 위에서 완성한 이미지 위젯
                ),
              ),
              if (result != null) // 이미지 정보가 존재하는 경우
                TextButton( // 출처 안내 버튼
                  onPressed: () => showSource(context, result), // 출처 창 열기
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

class RecipeCard extends StatelessWidget { // 레시피 전체 내용 표시 카드 위젯
  final GroceryStore store; // 글로벌 장보기 데이터 스토어
  final Recipe recipe; // 레시피 상세 데이터 모델
  final Future<RecipePhoto?> photo; // 레시피 대표 사진 객체
  final Map<String, String> foodNames; // 식품 ID-이름 맵핑 데이터

  const RecipeCard({ // 생성자
    super.key,
    required this.store,
    required this.recipe,
    required this.photo,
    required this.foodNames,
  });

  Widget ingredientSection( // 재료 섹션(보유 재료/추가 필요 재료) 빌더 함수
      String title,
      List<RecipeIngredient> ingredients, {
        required bool owned,
      }) {
    if (ingredients.isEmpty) return const SizedBox.shrink(); // 재료가 없으면 빈 영역 반환

    final color = owned ? appGreen : Colors.deepOrange; // 보유 여부별 색상 설정 (초록/주황)

    return Padding( // 재료 섹션 패딩
      padding: const EdgeInsets.only(top: 16), // 상단 패딩 16
      child: Column( // 세로 방향 배치
        crossAxisAlignment: CrossAxisAlignment.start, // 왼쪽 정렬
        children: [
          Text( // 섹션 소제목 텍스트
            title,
            style: TextStyle(color: color, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8), // 간격 8
          ...ingredients.map((ingredient) { // 재료 리스트 매핑
            final name = ingredient.foodId == null // 식품 ID 유무에 따른 식재료 명칭 판단
                ? ingredient.name
                : foodNames[ingredient.foodId] ?? ingredient.name;

            return Padding( // 각 재료 항목 행 패딩
              padding: const EdgeInsets.symmetric(vertical: 5), // 위아래 여백 5
              child: Row( // 아이콘, 이름, 계량 단위 가로 행
                crossAxisAlignment: CrossAxisAlignment.start, // 상단 맞춤
                children: [
                  Icon( // 보유 여부 판단 아이콘 (체크 / 플러스)
                    owned
                        ? Icons.check_circle_outline
                        : Icons.add_circle_outline,
                    size: 17,
                    color: color,
                  ),
                  const SizedBox(width: 8), // 아이콘 텍스트 간격
                  Expanded(child: Text(name)), // 재료 명칭 확장 표시
                  const SizedBox(width: 8), // 간격
                  Text( // 필요 계량 수량 표기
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
  Widget build(BuildContext context) { // 카드 UI 빌드
    final encodedQuery = Uri.encodeComponent(recipe.youtubeSearchQuery); // 유튜브 검색용 인코딩 쿼리
    final youtubeUri = Uri.parse( // 유튜브 검색 URL 생성
      'https://www.youtube.com/results?search_query=$encodedQuery',
    );
    final googleUri = Uri.parse( // 구글 검색 URL 생성
      'https://www.google.com/search?q=$encodedQuery',
    );

    return Padding( // 카드 하단 간격 지정 패딩
      padding: const EdgeInsets.only(bottom: 18), // 하단 여백 18
      child: surface( // 커스텀 배경 패널 적용
        child: Column( // 전체 레이아웃 세로 구성
          crossAxisAlignment: CrossAxisAlignment.start, // 왼쪽 정렬
          children: [
            Row( // 레시피 제목, 조리시간 및 대표 이미지 행
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded( // 제목 및 정보 영역 가로 확장
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text( // 레시피 이름
                        recipe.name,
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8), // 간격
                      Text( // 인분 및 소요시간 문구
                        '${recipe.servings}인분 · 약 ${recipe.minutes}분',
                        style: const TextStyle(color: appTextSecondary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12), // 텍스트 이미지 간격
                RecipePhotoView(photo: photo), // 이미지 뷰 위젯
              ],
            ),
            const SizedBox(height: 12), // 간격 12
            Text( // 레시피 추천 이유 문구
              recipe.reason,
              style: const TextStyle(color: appGreen, height: 1.5),
            ),
            if (recipe.chefTip.isNotEmpty) ...[ // 셰프 팁 텍스트가 존재하는 경우
              const SizedBox(height: 14), // 간격 14
              Container( // 셰프 팁 박스 컨테이너
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF8E7), // 연노랑 배경색
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row( // 아이콘 및 팁 텍스트 행
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon( // 팁 전구 아이콘
                      Icons.tips_and_updates_outlined,
                      size: 18,
                      color: Colors.deepOrange,
                    ),
                    const SizedBox(width: 8), // 간격
                    Expanded( // 팁 내용 텍스트 확장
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
            const Divider(height: 24), // 구분선
            ingredientSection('보유 재료', recipe.ownedIngredients, owned: true), // 보유 재료 리스트 구성
            ingredientSection( // 추가 필요 재료 리스트 구성
              '추가 준비 재료',
              recipe.extraIngredients,
              owned: false,
            ),
            const SizedBox(height: 16), // 간격 16
            Text( // 계량 및 조리 유의 사항 안내 텍스트
              '위 재료량은 ${recipe.servings}인분 전체 기준의 예시예요.\n'
                  '실제 보유량과 제품 포장지의 조리법을 확인하세요.\n'
                  '계량 기준: 1큰술 15mL · 1작은술 5mL',
              style: const TextStyle(
                fontSize: 12,
                color: appTextSecondary,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 10), // 간격 10
            ExpansionTile( // 상세 조리 순서 아코디언 드롭다운
              tilePadding: EdgeInsets.zero,
              title: const Text(
                '상세 조리 방법',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              children: recipe.steps.asMap().entries.map((entry) { // 조리 단계 매핑
                return Padding( // 각 스텝 간격
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Row( // 스텝 번호 아바타 및 조리 내용 행
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar( // 단계 번호 동그라미 아바타
                        radius: 12,
                        backgroundColor: appMintLight,
                        child: Text(
                          '${entry.key + 1}', // 1부터 시작하는 순서
                          style: const TextStyle(fontSize: 12, color: appGreen),
                        ),
                      ),
                      const SizedBox(width: 10), // 간격 10
                      Expanded( // 단계 조리 설명 문구 확장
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
            const SizedBox(height: 10), // 간격 10
            Row( // 외부 웹 검색 버튼 가로 행 (유튜브 / 구글)
              children: [
                Expanded( // 유튜브 검색 연결 버튼
                  child: OutlinedButton.icon(
                    onPressed: () => openExternalSearch(context, youtubeUri), // 외부 브라우저 오픈
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.redAccent,
                      side: const BorderSide(color: Color(0xFFFFCDD2)),
                    ),
                    icon: const Icon(Icons.play_circle_outline, size: 19),
                    label: const Text('유튜브 영상'),
                  ),
                ),
                const SizedBox(width: 10), // 버튼 간격
                Expanded( // 구글 레시피 검색 연결 버튼
                  child: OutlinedButton.icon(
                    onPressed: () => openExternalSearch(context, googleUri), // 구글 검색 호출
                    icon: const Icon(Icons.search, size: 19),
                    label: const Text('구글 레시피'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10), // 간격 10
            SizedBox( // 핸즈프리 AI 요리 시작 메인 버튼 박스
              width: double.infinity,
              child: FilledButton.icon( // 채움 버튼
                onPressed: store.busy // 스토어가 작업 중인 경우 클릭 차단
                    ? null
                    : () {
                  Navigator.of(context).push( // 핸즈프리 조리 모드 페이지로 이동
                    MaterialPageRoute(
                      builder: (_) => HandsFreeCookingPage(
                        store: store,
                        recipe: recipe,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.mic_none_outlined), // 마이크 아이콘
                label: const Text('핸즈프리 AI 요리 시작'), // 버튼 문구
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

class HandsFreeCookingPage extends StatefulWidget { // 음성인식 AI 조리 지원 페이지 위젯
  final GroceryStore store; // 앱 글로벌 데이터 스토어
  final Recipe recipe; // 조리 중인 레시피 데이터

  const HandsFreeCookingPage({ // 생성자
    super.key,
    required this.store,
    required this.recipe,
  });

  @override
  State<HandsFreeCookingPage> createState() => _HandsFreeCookingPageState(); // 상태 관리 객체 생성
}

class _HandsFreeCookingPageState extends State<HandsFreeCookingPage> { // AI 요리 비서 상태 클래스
  final FlutterTts _tts = FlutterTts(); // 음성 합성(TTS) 엔진 객체
  final SpeechToText _stt = SpeechToText(); // 음성 인식(STT) 엔진 객체

  int _stepIndex = 0; // 현재 조리 단계 인덱스 (0부터 시작)
  bool _isListening = false; // 현재 음성 듣는 중 상태 플래그
  bool _isProcessing = false; // AI 명령 처리 중 플래그
  String _recognizedText = ''; // STT로 인식된 사용자 실시간 음성 텍스트
  String _aiStatusMessage = // 화면 하단 AI 상태 안내 메시지
      '마이크를 누르고 "다음 단계", "타이머 3분 맞춰줘", "소금 얼마나 넣어?"라고 말해보세요.';

  Timer? _countdownTimer; // 요리 타이머 카운트다운 객체
  int _remainingSeconds = 0; // 남은 타이머 시간 (초 단위)
  String _timerLabel = ''; // 타이머 이름 라벨

  @override
  void initState() { // 위젯 초기화 시점
    super.initState(); // 상위 초기화
    _initVoiceAndSpeakFirst(); // 음성 초기화 및 1단계 음성 읽기 시작
  }

  @override
  void dispose() { // 위젯 해제 시점
    _countdownTimer?.cancel(); // 실행 중인 타이머 취소
    _tts.stop(); // TTS 음성 재생 중단
    _stt.stop(); // STT 음성 수집 중단
    super.dispose(); // 상위 소멸자 실행
  }

  Future<void> _initVoiceAndSpeakFirst() async { // 음성 인프라 설정 및 첫 단계 낭독
    await _tts.setLanguage('ko-KR'); // TTS 언어 한국어 설정
    await _tts.setSpeechRate(0.5); // 읽기 속도 0.5배속 설정
    await _speakCurrentStep(); // 현재 단계 음성 출력
  }

  Future<void> _speak(String text) async { // 지정 텍스트 음성 출력 함수
    await _tts.stop(); // 기존 음성 취소
    await _tts.speak(text); // 전달된 텍스트 낭독
  }

  Future<void> _speakCurrentStep() async { // 현재 단계 가이드 음성 재생 함수
    final stepText = widget.recipe.steps[_stepIndex]; // 현재 단계 조리법 문자열
    await _speak('${_stepIndex + 1}단계입니다. $stepText'); // "X단계입니다. ..." 낭독
  }

  void _startTimer(int seconds, String label) { // 지정 초 단위 타이머 시작 함수
    _countdownTimer?.cancel(); // 기존 타이머가 존재하면 취소
    setState(() { // 타이머 상태 갱신
      _remainingSeconds = seconds; // 초 설정
      _timerLabel = label.isEmpty ? '요리 타이머' : label; // 타이머 라벨 설정
    });

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) { // 1초 주기로 반복
      if (!mounted) { // 위젯이 닫혔다면
        timer.cancel(); // 타이머 취소
        return;
      }
      if (_remainingSeconds <= 1) { // 1초 이하 잔여 시 완료 처리
        timer.cancel(); // 반복 타이머 멈춤
        setState(() => _remainingSeconds = 0); // 0초로 설정
        _speak('$_timerLabel 타이머가 완료되었습니다!'); // 완료 알림 음성 출력
      } else {
        setState(() => _remainingSeconds--); // 1초씩 차감
      }
    });
  }

  Future<void> _toggleListening() async { // 음성 인식 (듣기 시작/종료) 토글 함수
    if (_isProcessing) return; // AI 처리 중일 땐 무시

    if (_isListening) { // 이미 수집 중인 경우
      await _stt.stop(); // 마이크 멈춤
      setState(() => _isListening = false); // 상태 변경
      if (_recognizedText.trim().isNotEmpty) { // 인식된 문장이 존재하면
        await _handleVoiceCommand(_recognizedText.trim()); // 명령 처리 호출
      }
      return;
    }

    await _tts.stop(); // TTS 낭독 중단
    final available = await _stt.initialize(); // STT 음성 인식 모듈 초기화
    if (!available) { // 지원 불가 기기 처리
      if (mounted) showMessage(context, '음성 인식을 사용할 수 없는 기기입니다.');
      return;
    }

    setState(() { // 음성 수집 시작 상태 설정
      _isListening = true;
      _recognizedText = '';
      _aiStatusMessage = '듣고 있어요... 말씀해 주세요.';
    });

    await _stt.listen( // 마이크 음성 감지 시작
      listenOptions: SpeechListenOptions(localeId: 'ko_KR'), // 한국어 로케일 지정
      onResult: (result) { // 실시간 수집 결과 콜백
        setState(() => _recognizedText = result.recognizedWords); // 실시간 자막 업데이트
        if (result.finalResult && _recognizedText.trim().isNotEmpty) { // 최종 인식 완료 시
          setState(() => _isListening = false); // 듣기 모드 해제
          _handleVoiceCommand(_recognizedText.trim()); // 명령 처리
        }
      },
    );
  }

  Future<void> _handleVoiceCommand(String utterance) async { // AI 음성 명령 Gemini FC 연동 함수
    setState(() { // AI 명령 분석 모드 전환
      _isProcessing = true;
      _aiStatusMessage = 'AI 비서가 명령을 분석 중이에요: "$utterance"';
    });

    try { // AI 호출 시도 block
      final recipeContext = { // 레시피 컨텍스트 정보 구조화
        'name': widget.recipe.name,
        'servings': widget.recipe.servings,
        'ingredients': widget.recipe.ingredients
            .map((e) => {'name': e.name, 'amount': e.amountLabel})
            .toList(),
        'steps': widget.recipe.steps,
      };

      final call = await widget.store.ai.cookAssistant( // AI 요리 도우미 Function Call API 호출
        userUtterance: utterance, // 입력 음성 텍스트
        recipeContext: recipeContext, // 레시피 전반 맥락
        currentStepIndex: _stepIndex, // 현재 조리 단계
      );

      final fnName = call['functionName'] as String; // 반환된 수행 함수명
      final args = call['args'] as Map<String, dynamic>; // 함수 인자 Map

      if (!mounted) return; // 화면 활성화 여부 확인

      switch (fnName) { // 결과 함수명에 따른 분기 처리
        case 'next_step': // 다음 단계 이동 명령
          if (_stepIndex < widget.recipe.steps.length - 1) { // 마지막 전 단계인 경우
            setState(() {
              _stepIndex++; // 단계 인덱스 1 증가
              _aiStatusMessage = '${_stepIndex + 1}단계로 이동했어요.';
            });
            await _speakCurrentStep(); // 다음 단계 낭독
          } else { // 이미 마지막 단계인 경우
            setState(() => _aiStatusMessage = '마지막 단계입니다. 요리를 완료할까요?');
            await _speak('마지막 단계입니다. 요리를 마치셨다면 요리 완료 버튼을 눌러주세요.');
          }
          break;

        case 'prev_step': // 이전 단계 이동 명령
          if (_stepIndex > 0) { // 1단계 이상인 경우
            setState(() {
              _stepIndex--; // 단계 인덱스 1 감소
              _aiStatusMessage = '${_stepIndex + 1}단계로 돌아왔어요.';
            });
            await _speakCurrentStep(); // 이전 단계 낭독
          } else { // 1단계 상태인 경우
            setState(() => _aiStatusMessage = '첫 번째 단계입니다.');
            await _speakCurrentStep();
          }
          break;

        case 'repeat_step': // 현재 단계 다시 읽기 명령
          setState(() => _aiStatusMessage = '현재 단계를 다시 안내합니다.');
          await _speakCurrentStep(); // 낭독 함수 재호출
          break;

        case 'set_timer': // 타이머 맞춤 명령
          final seconds = (args['seconds'] as num?)?.toInt() ?? 60; // 지정 초 수령
          final label = (args['label'] ?? '요리 타이머').toString(); // 타이머 명칭
          _startTimer(seconds, label); // 타이머 작동 시작
          final min = seconds ~/ 60; // 분 계산
          final sec = seconds % 60; // 초 계산
          final timeDesc = min > 0 ? '$min분 ${sec > 0 ? "$sec초" : ""}' : '$sec초';
          setState(() => _aiStatusMessage = '$label ($timeDesc) 타이머를 시작했어요.');
          await _speak('$label $timeDesc 타이머를 시작합니다.'); // 시작 음성 안내
          break;

        case 'answer_question': // 레시피 관련 질의응답 처리
          final answer =
          (args['spokenAnswer'] ?? '재료 목록을 확인해 주세요.').toString(); // 음성 응답 문자열
          setState(() => _aiStatusMessage = answer); // 텍스트 갱신
          await _speak(answer); // 답변 음성 출력
          break;

        case 'finish_cooking': // 요리 완료 처리 명령
          await _speak('수고하셨어요! 냉장고 재고 정리를 도와드릴게요.'); // 수고 안내 음성
          if (mounted) await _finishAndSyncInventory(); // 요리 종료 및 재고 정리 창 열기
          break;
      }
    } catch (error) { // 오류 예외 발생 시
      if (mounted) {
        setState(() => _aiStatusMessage = errorMessage(error)); // 에러 문구 렌더링
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false); // 처리 완료 상태 초기화
    }
  }

  Future<void> _finishAndSyncInventory() async { // 요리 완료 다이얼로그 및 냉장고/장바구니 정리 함수
    var removeUsed = true; // 보유 주재료 자동 차감 옵션 (기본 true)
    var addMissing = widget.recipe.extraIngredients.isNotEmpty; // 부족 재료 장바구니 추가 옵션

    final confirmed = await showDialog<bool>( // 확인 알림 다이얼로그 호출
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder( // 다이얼로그 내부 체크박스 상태 변경을 위한 스태이트풀 빌더
          builder: (context, setDialogState) {
            return AlertDialog( // 요리 완료 알림 창
              title: const Text('요리 완료! 재고 자동 정리'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    '요리에 사용한 냉장고 재료를 자동으로 차감하고,\n부족했던 재료는 다음 장보기 리스트에 담아둘까요?',
                    style: TextStyle(fontSize: 13, height: 1.5),
                  ),
                  const SizedBox(height: 12),
                  CheckboxListTile( // 냉장고 사용 재료 차감 토글 체크박스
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
                  if (widget.recipe.extraIngredients.isNotEmpty) // 부족한 추가 필요 재료가 존재하는 경우
                    CheckboxListTile( // 부족 재료 장바구니 생성 토글 체크박스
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
              actions: [ // 다이얼로그 하단 조작 버튼
                TextButton( // 건너뛰기 버튼
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('건너뛰기'),
                ),
                FilledButton( // 자동 반영 실행 버튼
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: const Text('자동 반영하기'),
                ),
              ],
            );
          },
        );
      },
    );

    if (confirmed == true && mounted) { // 사용자가 동의(자동 반영)한 경우
      final result = await widget.store.completeRecipeCooking( // 스토어 재고 반영 호출
        widget.recipe,
        removeUsedMainFoods: removeUsed,
        addMissingToShopping: addMissing,
      );
      if (mounted) { // 완료 메시지 알림
        showMessage(
          context,
          '냉장고 ${result['removed']}개 차감, 장보기 ${result['added']}개 자동 추가 완료!',
        );
      }
    }

    if (mounted) Navigator.pop(context); // 요리 페이지 종료 후 닫기
  }

  @override
  Widget build(BuildContext context) { // 조리 지원 페이지 UI 빌드
    final totalSteps = widget.recipe.steps.length; // 전체 단계 개수
    final currentStep = widget.recipe.steps[_stepIndex]; // 현재 단계 조리 텍스트

    return Scaffold( // 메인 Scaffold
      appBar: AppBar( // 상단 앱바
        title: Text(widget.recipe.name), // 레시피 이름 제목
        actions: [ // 상단 우측 완료 버튼
          TextButton(
            onPressed: _finishAndSyncInventory, // 클릭 시 완료 및 재고 반영 다이얼로그 호출
            child: const Text(
              '요리 완료',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      body: Padding( // 전체 패딩 22
        padding: const EdgeInsets.all(22),
        child: Column( // 조리 진행 상황 세로 레이아웃
          children: [
            // 진행률 표시
            LinearProgressIndicator( // 상단 단계 진행률 프로그래스 바
              value: (_stepIndex + 1) / totalSteps, // 진행 비율
              minHeight: 6,
              borderRadius: BorderRadius.circular(8),
              color: appGreen,
              backgroundColor: appMintLight,
            ),
            const SizedBox(height: 16), // 간격 16
            Row( // 현재 진행 단계 및 타이머 칩 표시 행
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text( // STEP X / Y 텍스트
                  'STEP ${_stepIndex + 1} / $totalSteps',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: appGreen,
                  ),
                ),
                if (_remainingSeconds > 0) // 타이머 동작 중일 때 칩 표시
                  Chip(
                    avatar: const Icon( // 타이머 시계 아이콘
                      Icons.timer_outlined,
                      size: 18,
                      color: Colors.deepOrange,
                    ),
                    label: Text( // 타이머 잔여 시간 분:초 포맷 텍스트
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
            const SizedBox(height: 18), // 간격 18
            // 현재 조리 단계 카드
            Expanded( // 메인 조리 설명 카드 영역 가로/세로 확장
              child: surface(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: SingleChildScrollView(
                    child: Text( // 조리법 설명 메인 텍스트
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
            const SizedBox(height: 16), // 간격 16
            // AI 비서 상태 & 음성 인식 피드백 영역
            Container( // 하단 AI 피드백 박스 컨테이너
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: appMintLight,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                children: [
                  if (_recognizedText.isNotEmpty) // 사용자 음성 자막이 있는 경우
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text( // 음성 인식 자막 표시
                        '🗣️ "$_recognizedText"',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: appTextPrimary,
                        ),
                      ),
                    ),
                  Text( // AI 비서 안내 문구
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
            const SizedBox(height: 18), // 간격 18
            // 하단 컨트롤 (이전 / 마이크 음성 명령 / 다음)
            Row( // 컨트롤 버튼 가로 배치 행
              children: [
                IconButton.filledTonal( // 이전 단계 버튼
                  onPressed: _stepIndex > 0 // 1단계보다 크면 활성화
                      ? () {
                    setState(() => _stepIndex--); // 이전 단계로 변경
                    _speakCurrentStep(); // 단계 낭독
                  }
                      : null,
                  icon: const Icon(Icons.arrow_back), // 왼쪽 화살표 아이콘
                  iconSize: 28,
                ),
                const SizedBox(width: 14), // 간격 14
                Expanded( // 마이크 음성 비서 버튼 확장
                  child: FilledButton.icon( // 마이크 토글 버튼
                    onPressed: _isProcessing ? null : _toggleListening, // 듣기 토글 함수
                    style: FilledButton.styleFrom(
                      backgroundColor:
                      _isListening ? Colors.redAccent : appGreen, // 듣는 중일 때 빨간색 전환
                      minimumSize: const Size(0, 62),
                    ),
                    icon: Icon(_isListening ? Icons.stop : Icons.mic, size: 28), // 상태별 마이크/정지 아이콘
                    label: Text( // 상태별 라벨 텍스트
                      _isProcessing
                          ? 'AI 명령 처리 중...'
                          : _isListening
                          ? '듣는 중 (누르면 전송)'
                          : '음성으로 AI 비서 부르기',
                      style: const TextStyle(fontSize: 16),
                    ),
                  ),
                ),
                const SizedBox(width: 14), // 간격 14
                IconButton.filledTonal( // 다음 단계 / 완결 버튼
                  onPressed: _stepIndex < totalSteps - 1 // 마지막 단계 전이면
                      ? () {
                    setState(() => _stepIndex++); // 다음 단계로 변경
                    _speakCurrentStep(); // 단계 낭독
                  }
                      : _finishAndSyncInventory, // 마지막 단계면 완결 호출
                  icon: Icon( // 상태 아이콘 (오른쪽 화살표 / 체크 아이콘)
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
