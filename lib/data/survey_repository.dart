import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class SurveyRepository {
  static const _doneKey = 'survey_done_';
  static const _cacheKey = 'survey_cache_';

  Future<void> setSurveyDone(String userId, {Map<String, dynamic>? answers}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('$_doneKey$userId', true);
    if (answers != null) {
      await prefs.setString('$_cacheKey$userId', jsonEncode(answers));
    }
  }

  Future<bool> isSurveyDone(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('$_doneKey$userId') ?? false;
    // 서버 확인이 더 정확하면 여기서 API 조회로 대체/보완 가능
  }

  Future<Map<String, dynamic>?> getCachedAnswers(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString('$_cacheKey$userId');
    if (jsonStr == null) return null;
    return jsonDecode(jsonStr) as Map<String, dynamic>;
  }

  Future<void> clearSurvey(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_doneKey$userId');
    await prefs.remove('$_cacheKey$userId');
  }
}
