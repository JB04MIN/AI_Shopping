part of 'smart_grocery_app.dart';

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
