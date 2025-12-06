import 'package:flutter/material.dart';
import 'package:project_arduino2/screens/survey_summary_page.dart';

class SurveyStep6Page extends StatefulWidget {
  const SurveyStep6Page({super.key, required this.answers});
  final Map<String, dynamic> answers;

  @override
  State<SurveyStep6Page> createState() => _SurveyStep6PageState();
}

class _SurveyStep6PageState extends State<SurveyStep6Page> {
  // 상단: 주당 운동 빈도(단일 선택)
  static const _freqOptions = <String>[
    '거의 하지 않음',
    '주 1–2회',
    '주 3–4회',
    '주 5회 이상',
  ];
  int? _freqIndex;

  // 하단: 운동 강도(단일 선택)
  static const _intensityOptions = <String>[
    '가벼움',
    '중간',
    '격함',
  ];
  int? _intensityIndex;

  // 운동 종류(다중 선택, 선택 사항)
  static const _exerciseChips = <String>[
    '걷기', '조깅', '자전거', '수영', '근력운동',
    '요가/필라테스', '등산', '구기종목', '기타',
  ];
  final Set<String> _exerciseTypes = {};

  bool get _canProceed => _freqIndex != null && _intensityIndex != null;

  void _goNext() {
    if (!_canProceed) return;

    final nextAnswers = Map<String, dynamic>.from(widget.answers);
    nextAnswers['exercise_freq'] = _freqOptions[_freqIndex!];
    nextAnswers['exercise_intensity'] = _intensityOptions[_intensityIndex!];
    nextAnswers['exercise_types'] = _exerciseTypes.toList();

    // TODO: 실제 다음 단계로 이동 (지금은 placeholder)
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SurveySummaryPage(answers: nextAnswers),
      ),
    );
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
        child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16 + 60), // 버튼 높이만큼 여유
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
            // 제목/설명
            Text('운동 습관에 대해 알려주세요',
                style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text('운동 빈도/강도는 호흡·근력 반응 예측에 사용돼요',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                )),
            const SizedBox(height: 16),

            // 주당 운동 빈도 (단일 선택)
            Text('주당 운동 빈도', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            ...List.generate(_freqOptions.length, (i) {
              final selected = _freqIndex == i;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _SelectableTile(
                  label: _freqOptions[i],
                  selected: selected,
                  onTap: () => setState(() => _freqIndex = i),
                ),
              );
            }),

            const SizedBox(height: 16),

            // 운동 강도 (단일 선택)
            Text('운동 강도', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            ...List.generate(_intensityOptions.length, (i) {
              final selected = _intensityIndex == i;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _SelectableTile(
                  label: _intensityOptions[i],
                  selected: selected,
                  onTap: () => setState(() => _intensityIndex = i),
                ),
              );
            }),

            const SizedBox(height: 16),

            // 운동 종류 칩(다중 선택)
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: _exerciseChips.map((label) {
                final selected = _exerciseTypes.contains(label);
                return ChoiceChip(
                  label: Text(label),
                  selected: selected,
                  onSelected: (_) {
                    setState(() {
                      if (selected) {
                        _exerciseTypes.remove(label);
                      } else {
                        _exerciseTypes.add(label);
                      }
                    });
                  },
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(22),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    ),

    // ✅ 하단 고정 버튼 (스크롤과 분리)
    bottomNavigationBar: SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20, 10, 20,
          10 + MediaQuery.of(context).viewInsets.bottom, // 키보드 올라올 때 여유
        ),
        child: SizedBox(
          height: 52,
          child: FilledButton(
            onPressed: _canProceed ? _goNext : null,
            child: const Text('다음'),
          ),
        ),
      ),
    ),
  );
    }
}

/// 상단/하단 공용 단일 선택 타일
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
      appBar: AppBar(title: const Text('완료')),
      body: Center(child: Text('누적 응답: $answers')),
    );
  }
}
