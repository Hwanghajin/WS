import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiService {
  // EC2 인스턴스의 퍼블릭 IP 주소나 도메인 이름을 여기에 입력하세요
  static const String baseUrl = 'http://43.202.57.20:8080';

  // GET 요청 예시
  Future<Map<String, dynamic>> getData() async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/api/data'));
      
      switch (response.statusCode) {
        case 200:
          return json.decode(response.body);
        case 404:
          throw Exception('API 엔드포인트를 찾을 수 없습니다');
        case 500:
          throw Exception('서버 오류가 발생했습니다');
        default:
          throw Exception('데이터를 불러오는데 실패했습니다: ${response.statusCode}');
      }
    } on FormatException {
      throw Exception('서버 응답 형식이 올바르지 않습니다');
    } catch (e) {
      throw Exception('네트워크 오류: $e');
    }
  }

  // POST 요청 예시
  Future<Map<String, dynamic>> postData(Map<String, dynamic> data) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/data'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: json.encode(data),
      );

      switch (response.statusCode) {
        case 201:
        case 200:
          return json.decode(response.body);
        case 400:
          throw Exception('잘못된 요청입니다');
        case 401:
          throw Exception('인증이 필요합니다');
        case 500:
          throw Exception('서버 오류가 발생했습니다');
        default:
          throw Exception('데이터 전송에 실패했습니다: ${response.statusCode}');
      }
    } on FormatException {
      throw Exception('서버 응답 형식이 올바르지 않습니다');
    } catch (e) {
      throw Exception('네트워크 오류: $e');
    }
  }
} 