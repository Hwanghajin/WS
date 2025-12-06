import 'package:flutter/material.dart';
import 'package:project_arduino2/screens/survey_step5_page.dart';

class SurveyStep3Page extends StatefulWidget {
  const SurveyStep3Page({super.key, required this.answers});
  final Map<String, dynamic> answers;

  @override
  State<SurveyStep3Page> createState() => _SurveyStep3PageState();
}

class _SurveyStep3PageState extends State<SurveyStep3Page> {
  // 상단 단일 선택
  static const _statusOptions = <String>['기저질환이 없어요', '기저질환이 있어요'];
  int? _statusIndex;

  // 하단 “4번 페이지 스타일” — 카테고리별 질환 목록
  static const Map<String, List<String>> _diseaseCategories = {
    '순환기계': ['고혈압', '심근경색', '협심증', '심부전', '부정맥'],
    '호흡기계': ['천식', 'COPD', '폐섬유증', '수면무호흡'],
    '내분비/대사': ['당뇨', '갑상선질환', '고지혈증', '비만'],
    '신장/요로': ['만성신부전', '사구체질환', '요로질환'],
    '간/소화기': ['간질환', '간경변', '염증성장질환', '위식도역류'],
    '신경/정신': ['뇌졸중', '파킨슨', '우울/불안', '치매'],
    '근골격': ['골관절염', '류마티스', '근육질환'],
    '면역/혈액': ['자가면역', '혈액질환'],
    '암(과거/현재)': ['폐암', '유방암', '대장암', '위암', '기타암'],
    '기타': ['희귀질환', '기타(직접입력)'],
  };

  // 선택 상태: 카테고리별로 다중 선택
  final Map<String, Set<String>> _selectedByCategory = {
    for (final cat in _diseaseCategories.keys) cat: <String>{},
  };

  bool get _isHaveDisease => _statusIndex == 1;

  bool get _canProceed {
    if (_statusIndex == null) return false;
    if (!_isHaveDisease) return true;
    // 하나라도 선택돼 있으면 통과
    return _selectedByCategory.values.any((set) => set.isNotEmpty);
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

  void _goNext() {
    if (!_canProceed) return;

    final nextAnswers = Map<String, dynamic>.from(widget.answers);
    nextAnswers['has_comorbidity'] = _isHaveDisease;

    if (_isHaveDisease) {
      // 카테고리별 선택 결과를 Map<String, List<String>>로 저장
      nextAnswers['comorbidities_by_category'] = {
        for (final e in _selectedByCategory.entries)
          if (e.value.isNotEmpty) e.key: e.value.toList(),
      };
      // 평면 리스트도 함께 저장(백엔드 단순화용)
      nextAnswers['comorbidities'] = _selectedByCategory.values
          .expand((s) => s)
          .toSet()
          .toList();
    } else {
      nextAnswers['comorbidities_by_category'] = {};
      nextAnswers['comorbidities'] = <String>[];
    }

    // TODO: 실제 4번(다음 단계)로 이동
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SurveyStep5Page(answers: nextAnswers),
      ),
    );
  }

  void _onSelectStatus(int i) {
    setState(() {
      _statusIndex = i;
      if (!_isHaveDisease) {
        // ‘없어요’ 선택하면 하단 모두 초기화
        for (final k in _selectedByCategory.keys) {
          _selectedByCategory[k]!.clear();
        }
      }
    });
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
                  '갖고있는 질환이 있다면\n선택해주세요',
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
                  '“있어요”를 고르면 아래에 카테고리가 펼쳐져요',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),

            // 상단 단일 선택(없어요 / 있어요)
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

            // 하단: ‘있어요’일 때만 — 카테고리 섹션(= 4번 페이지 UI)
            if (_isHaveDisease)
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  itemCount: _diseaseCategories.length,
                  itemBuilder: (context, idx) {
                    final category = _diseaseCategories.keys.elementAt(idx);
                    final options = _diseaseCategories[category]!;
                    final selectedSet = _selectedByCategory[category]!;

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(color: theme.colorScheme.outlineVariant),
                      ),
                      child: Theme(
                        // ExpansionTile 분리선 제거 톤 맞춤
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

/// 공용 선택 타일 (상단 단일 선택용)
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

/// 다음 단계 자리(임시)
class _NextStepPlaceholder extends StatelessWidget {
  const _NextStepPlaceholder({required this.answers});
  final Map<String, dynamic> answers;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('8/10')),
      body: Center(child: Text('누적 응답: $answers')),
    );
  }
}
