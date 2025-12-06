import 'package:flutter/material.dart';
import 'package:project_arduino2/screens/survey_step3_page.dart';


class SurveyStep2Page extends StatefulWidget {
  const SurveyStep2Page({
    super.key,
    this.answers,
  });

  /// 이전 단계에서 누적해 온 설문 응답(선택)
  final Map<String, dynamic>? answers;

  @override
  State<SurveyStep2Page> createState() => _SurveyStep2PageState();
}

class _SurveyStep2PageState extends State<SurveyStep2Page> {
  static const _options = <String>[
    '비흡연',
    '흡연',
    // 필요하면 '과거 흡연(금연)' 등 추가
  ];

  int? _selectedIndex;

  bool get _canProceed => _selectedIndex != null;

  void _goNext() {
    if (!_canProceed) return;

    final nextAnswers = Map<String, dynamic>.from(widget.answers ?? {});
    nextAnswers['smoking_status'] = _options[_selectedIndex!];

    Navigator.of(context).push(
        MaterialPageRoute(
        builder: (_) => SurveyStep3Page(answers: nextAnswers),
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
        child: Column(
          children: [
            // 제목/설명
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '흡연 여부에 대해\n알려주세요',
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
                  '생활 습관은 분석 정확도에 영향을 줘요',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),

            // 선택 리스트
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                itemCount: _options.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final selected = _selectedIndex == index;
                  return _SelectableTile(
                    label: _options[index],
                    selected: selected,
                    onTap: () => setState(() => _selectedIndex = index),
                  );
                },
              ),
            ),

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

/// 공용 선택 타일(1번 페이지와 톤 맞춤)
class _SelectableTile extends StatelessWidget {
  const _SelectableTile({
    required this.label,
    required this.selected,
    this.onTap,
  });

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
              color: selected
                  ? theme.colorScheme.primary
                  : theme.colorScheme.outlineVariant,
              width: selected ? 1.5 : 1,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: selected ? theme.colorScheme.primary : Colors.transparent,
                  border: Border.all(
                    color: selected
                        ? theme.colorScheme.primary
                        : theme.colorScheme.outlineVariant,
                  ),
                ),
                child: selected
                    ? const Icon(Icons.check, size: 18, color: Colors.white)
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 3번 페이지 자리(임시)
class _Step3Placeholder extends StatelessWidget {
  const _Step3Placeholder({required this.answers});
  final Map<String, dynamic> answers;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('8/10')),
      body: Center(
        child: Text('누적 응답: $answers'),
      ),
    );
  }
}
