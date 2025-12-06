// lib/screens/survey_summary_page.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:project_arduino2/screens/mode_selection_page.dart';
import 'package:project_arduino2/services/api_service.dart';
import 'package:project_arduino2/data/survey_repository.dart';
 // ← 경로 다르면 수정

class SurveySummaryPage extends StatefulWidget {
  const SurveySummaryPage({super.key, required this.answers});
  final Map<String, dynamic> answers;

  @override
  State<SurveySummaryPage> createState() => _SurveySummaryPageState();
}

class _SurveySummaryPageState extends State<SurveySummaryPage> {
  bool _submitting = false;

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _submitting = true);

    final userId = (widget.answers['userId'] ?? '').toString();

    bool ok = false;

    try {
      final payload = {
        'type': 'onboarding_survey',
        'submitted_at': DateTime.now().toIso8601String(),
        'user_id': userId,
        'answers': widget.answers,
      };

      final api = ApiService();
      //응답이 느려도 최대 3 초만 기다림 
      await api.postData(payload).timeout(const Duration(seconds: 3));
      ok = true;

    } catch (e) {
      //실패 사유 안내 ( 이후에도 이동 )
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('제출 실패 : $e - 로컬에 저장 후 진행합니다.')),
        );
      }
    } finally {
      //로컬 완료 플래그 저장 ( 성공/ 실패 관계없이 캐시)
      await SurveyRepository().setSurveyDone(userId, answers: widget.answers);

      if(mounted){
        if(ok) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('제출 완료 !')),
          );
        }
      }

      // 스택 정리 후 모드선택으로 
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => const ModeSelectionPage(),
        ),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pretty = const JsonEncoder.withIndent('  ').convert(widget.answers);

    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        title: const Text('요약 & 제출'),
        centerTitle: true,
        backgroundColor: theme.colorScheme.inversePrimary,
      ),

      // 본문 스크롤
      body: SafeArea(
        child: Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16 + 60),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('입력하신 내용을 확인해주세요',
                      style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Text('제출 후에도 프로필에서 수정할 수 있어요',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      )),
                  const SizedBox(height: 16),

                  _SummaryCard(answers: widget.answers),
                  const SizedBox(height: 12),

                  // 원시 JSON 보기 (선택)
                  Theme(
                    data: theme.copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      tilePadding: const EdgeInsets.symmetric(horizontal: 12),
                      title: const Text('원시 JSON 보기 (고급)'),
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: theme.colorScheme.outlineVariant),
                          ),
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Text(pretty, style: const TextStyle(fontFamily: 'monospace')),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // 제출 로딩 오버레이
            if (_submitting)
              Container(
                color: Colors.black.withOpacity(0.18),
                child: const Center(
                  child: SizedBox(
                    width: 56, height: 56,
                    child: CircularProgressIndicator(strokeWidth: 4),
                  ),
                ),
              ),
          ],
        ),
      ),

      // 하단 고정 버튼
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20, 10, 20, 10 + MediaQuery.of(context).viewInsets.bottom,
          ),
          child: SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: _submitting ? null : _submit,
              child: const Text('제출하기'),
            ),
          ),
        ),
      ),
    );
  }
}

/// 답변 요약 카드
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.answers});
  final Map<String, dynamic> answers;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // 표시용 라벨 매핑 (원하는 대로 추가/수정)
    const labelMap = <String, String>{
      'pregnancy_status': '임신/수유/가임계획',
      'smoking_status': '흡연 여부',
      'has_comorbidity': '기저질환 유무',
      'comorbidities': '기저질환',
      'comorbidities_by_category': '기저질환(카테고리별)',
      'on_medication': '복용 약물 유무',
      'medications': '복용 약물',
      'medications_by_category': '복용 약물(카테고리별)',
      'exercise_freq': '운동 빈도',
      'exercise_intensity': '운동 강도',
      'exercise_types': '운동 종류',
    };

    final rows = <Widget>[];
    for (final entry in answers.entries) {
      final label = labelMap[entry.key] ?? entry.key;
      rows
        ..add(_RowTile(label: label, value: _format(entry.value)))
        ..add(const Divider(height: 12));
    }

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Column(children: rows),
      ),
    );
  }

  String _format(dynamic v) {
    if (v == null) return '-';
    if (v is bool) return v ? '예' : '아니오';
    if (v is List) return v.isEmpty ? '-' : v.join(', ');
    if (v is Map) {
      if (v.isEmpty) return '-';
      return v.entries
          .map((e) => '${e.key}: ${e.value is List ? (e.value as List).join(", ") : e.value}')
          .join(' | ');
    }
    return v.toString();
  }
}

/// 요약 행 한 줄
class _RowTile extends StatelessWidget {
  const _RowTile({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 6,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: theme.textTheme.bodyMedium,
              softWrap: true,
            ),
          ),
        ],
      ),
    );
  }
}
