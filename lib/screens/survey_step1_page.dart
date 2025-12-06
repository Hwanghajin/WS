// lib/screens/survey_step1_page.dart
import 'package:flutter/material.dart';
import 'package:project_arduino2/screens/survey_step2_page.dart';

class SurveyStep1Page extends StatefulWidget {
  const SurveyStep1Page({super.key, this.initialAnswers});
  final Map<String, dynamic>? initialAnswers;
  @override
  State<SurveyStep1Page> createState() => _SurveyStep1PageState();
}

class _SurveyStep1PageState extends State<SurveyStep1Page> {
  static const _options = <String>[
    '해당사항 없음', '수유 중', '임신 중', '6개월 내 자녀 계획 있음',
  ];
  int? _selectedIndex;

  void _goNext() {
    if (_selectedIndex == null) return;

    final answers = Map<String, dynamic>.from(widget.initialAnswers ?? {});
    answers['pregnancy_status'] = _options[_selectedIndex!];

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SurveyStep2Page(answers: answers),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isNone = _selectedIndex == 0;

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: () => Navigator.of(context).maybePop()),
        title: const Text('설문조사'),
        centerTitle: true,
        backgroundColor: theme.colorScheme.inversePrimary,
      ),
      body: Column(
        children: [
          const SizedBox(height: 20),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('아래 해당하는 상태가 있다면\n선택해주세요',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20, vertical: 6),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('앱의 분석 정밀도를 높이기 위해 필요해요'),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              itemCount: _options.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final selected = _selectedIndex == i;
                final disabled = isNone && i != 0;
                return InkWell(
                  onTap: disabled ? null : () => setState(() => _selectedIndex = i),
                  borderRadius: BorderRadius.circular(14),
                  child: Ink(
                    decoration: ShapeDecoration(
                      color: disabled
                          ? theme.colorScheme.surface.withOpacity(0.5)
                          : theme.colorScheme.surface,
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
                            child: Text(_options[i],
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: disabled
                                      ? theme.colorScheme.onSurface.withOpacity(0.4)
                                      : theme.colorScheme.onSurface,
                                )),
                          ),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            width: 24, height: 24,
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
              },
            ),
          ),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: SizedBox(
              width: double.infinity, height: 52,
              child: FilledButton(
                onPressed: _selectedIndex != null ? _goNext : null,
                child: const Text('다음'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Step2Placeholder extends StatelessWidget {
  const _Step2Placeholder();
  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: Text('7/10 Placeholder')));
}
