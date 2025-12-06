import 'package:flutter/material.dart';
import 'package:project_arduino2/screens/survey_step6_page.dart';

class SurveyStep5Page extends StatefulWidget {
  const SurveyStep5Page({super.key, required this.answers});
  final Map<String, dynamic> answers;

  @override
  State<SurveyStep5Page> createState() => _SurveyStep5PageState();
}

class _SurveyStep5PageState extends State<SurveyStep5Page> {
  // 상단 단일 선택
  static const _statusOptions = <String>['복용 약 없음', '복용 중'];
  int? _statusIndex;

  // 카테고리별 약물 예시
  static const Map<String, List<String>> _medCategories = {
    '호흡기계': ['흡입제(ICS/LABA)', '기관지확장제', '항히스타민'],
    '심혈관계': ['혈압약', '이뇨제', '항혈소판/항응고'],
    '대사질환': ['당뇨약(메트포르민 등)', '갑상선 약', '지질강하제'],
    '진통/소염': ['NSAIDs', '스테로이드(경구)'],
    '정신/신경': ['항우울제', '항불안제', '수면제'],
    '기타': ['기타(직접입력)'],
  };

  // 선택 상태: 카테고리별 다중 선택
  final Map<String, Set<String>> _selectedByCategory = {
    for (final cat in _medCategories.keys) cat: <String>{},
  };

  // 직접 입력용
  final TextEditingController _customCtrl = TextEditingController();

  bool get _isOnMeds => _statusIndex == 1;

  bool get _canProceed {
    if (_statusIndex == null) return false;
    if (!_isOnMeds) return true;
    return _selectedByCategory.values.any((s) => s.isNotEmpty);
  }

  void _onSelectStatus(int i) {
    setState(() {
      _statusIndex = i;
      if (!_isOnMeds) {
        for (final k in _selectedByCategory.keys) {
          _selectedByCategory[k]!.clear();
        }
      }
    });
  }

  void _toggleChip(String category, String label) {
    setState(() {
      final set = _selectedByCategory[category]!;
      if (set.contains(label)) {
        set.remove(label);
      } else {
        set.add(label);
      }
    });
  }

  void _addCustom() {
    final txt = _customCtrl.text.trim();
    if (txt.isEmpty) return;
    setState(() {
      _selectedByCategory['기타']!.add(txt);
      _customCtrl.clear();
    });
  }

  void _goNext() {
    if (!_canProceed) return;

    final nextAnswers = Map<String, dynamic>.from(widget.answers);
    nextAnswers['on_medication'] = _isOnMeds;

    if (_isOnMeds) {
      nextAnswers['medications_by_category'] = {
        for (final e in _selectedByCategory.entries)
          if (e.value.isNotEmpty) e.key: e.value.toList(),
      };
      nextAnswers['medications'] = _selectedByCategory.values
          .expand((s) => s)
          .toSet()
          .toList();
    } else {
      nextAnswers['medications_by_category'] = {};
      nextAnswers['medications'] = <String>[];
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SurveyStep6Page(answers: nextAnswers),
      ),
    );
  }

  @override
  void dispose() {
    _customCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        title: const Text('설문조사'),
        centerTitle: true,
        backgroundColor: theme.colorScheme.inversePrimary,
      ),
      body: SafeArea(
        child: Column(
          children: [
            // 제목/설명
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '복용 중인 약물이 있나요?',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '약물은 호흡/운동 반응에 영향을 줄 수 있어요',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),

            // 상단 단일 선택
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
              child: Column(
                children: List.generate(_statusOptions.length, (i) {
                  final selected = _statusIndex == i;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _SelectableTile(
                      label: _statusOptions[i],
                      selected: selected,
                      onTap: () => _onSelectStatus(i),
                    ),
                  );
                }),
              ),
            ),

            // 하단: 복용 중일 때만 카테고리 칩 + 직접입력
            if (_isOnMeds)
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  itemCount: _medCategories.length,
                  itemBuilder: (context, idx) {
                    final category = _medCategories.keys.elementAt(idx);
                    final options = _medCategories[category]!;
                    final selectedSet = _selectedByCategory[category]!;

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(color: theme.colorScheme.outlineVariant),
                      ),
                      child: Theme(
                        data: theme.copyWith(dividerColor: Colors.transparent),
                        child: ExpansionTile(
                          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                          collapsedShape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                          title: Text(
                            category,
                            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                          children: [
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                children: options.map((label) {
                                  final selected = selectedSet.contains(label);
                                  return ChoiceChip(
                                    label: Text(label),
                                    selected: selected,
                                    onSelected: (_) => _toggleChip(category, label),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(22),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                            if (category == '기타') ...[
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _customCtrl,
                                      decoration: const InputDecoration(
                                        hintText: '직접 입력 (예: 베라파밀 80mg)',
                                        border: OutlineInputBorder(),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  FilledButton(
                                    onPressed: _addCustom,
                                    child: const Text('추가'),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
              )
            else
              const Spacer(),

            // 다음 버튼
            SafeArea(
              top: false,
              minimum: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: _canProceed ? _goNext : null,
                  child: const Text('다음'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 상단 단일 선택용
class _SelectableTile extends StatelessWidget {
  const _SelectableTile({required this.label, required this.selected, this.onTap});
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Ink(
        decoration: ShapeDecoration(
          color: theme.colorScheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: selected ? theme.colorScheme.primary : theme.colorScheme.outlineVariant,
              width: selected ? 1.5 : 1,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          child: Row(
            children: [
              Expanded(
                child: Text(label, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 24, height: 24,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: selected ? theme.colorScheme.primary : Colors.transparent,
                  border: Border.all(
                    color: selected ? theme.colorScheme.primary : theme.colorScheme.outlineVariant,
                  ),
                ),
                child: selected ? const Icon(Icons.check, size: 18, color: Colors.white) : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 6번 페이지 자리(임시)
class _Step6Placeholder extends StatelessWidget {
  const _Step6Placeholder({required this.answers});
  final Map<String, dynamic> answers;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('10/10')),
      body: Center(child: Text('누적 응답: $answers')),
    );
  }
}
