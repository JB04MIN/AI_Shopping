part of 'smart_grocery_app.dart';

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
