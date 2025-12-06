//flutter의 기본 위젯과 모드 선택 페이지를 import
import 'package:flutter/material.dart';
import 'package:project_arduino2/screens/mode_selection_page.dart';
import 'package:project_arduino2/screens/signup_page.dart';
import 'package:project_arduino2/screens/survey_step1_page.dart';
//로그인 페이지를 StatefulWidget으로 구현현
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

//로그인 페이지의 상태를 관리하는 클래스
class _LoginPageState extends State<LoginPage> {
  //텍스트 입력을 관리하는 컨트롤러들들
  final _idController = TextEditingController();
  final _passwordController = TextEditingController();
  //로딩 상태를 관리하는 변수수
  bool _isLoading = false;


  //로그인 처리 함수수
  void _login() {
    // 아이디, 비밀번호 빈칸 체크
    if (_idController.text.trim().isEmpty || _passwordController.text.trim().isEmpty) {
      //입력값이 비어있으면 에러 다이얼로그 표시시
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('로그인 오류'),
          content: const Text('아이디와 비밀번호를 확인 해 주세요'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('확인'),
            ),
          ],
        ),
      );
      return;
    }
    
    //로딩 상태 활성화 
    setState(() => _isLoading = true);
    
    // 여기에 실제 로그인 로직을 추가할 수 있습니다
    // 현재는 1 초 후 자동으로 다음 페이지로 이동하는 데모 구현 
    Future.delayed(const Duration(seconds: 1), () {
      setState(() => _isLoading = false);
      
      // 로그인 성공 후 SurveyPage로 이동
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (context) => const ModeSelectionPage(),
        ),
      );
    });
  }

  // 위젯이 dispose될 떄 컨트롤러들도 함께 정리 
  @override
  void dispose() {
    _idController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  //UI 를 구성하는 build 메서드 
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          // 전체 화면에 24 픽셀의 패딩 적용 
          padding: const EdgeInsets.all(24.0),
          child: Column(
            // 세로 방향 중앙 정렬렬
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // 로고나 타이틀
              const Text(
                'Arduino Serial Monitor',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 48), //타이틀과 입력 필드 사이 간격 
              
              // 아이디 입력
              TextField(
                controller: _idController,
                decoration: const InputDecoration(
                  labelText: '아이디',
                  border: OutlineInputBorder(), //테두리 스타일 
                  prefixIcon: Icon(Icons.person), // 아이콘 추가 
                ),
              ),
              const SizedBox(height: 16), // 입력 필드 사이 간격 
              
              // 비밀번호 입력
              TextField(
                controller: _passwordController,
                obscureText: true, // 비밀번호 숨김 처리 
                decoration: const InputDecoration(
                  labelText: '비밀번호',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.lock),
                ),
              ),
              const SizedBox(height: 24), //비밀번호 필드와 버튼 사이 간격 
              
              // 로그인 버튼
              SizedBox(
                width: double.infinity, // 버튼 너비를 최대로 
                height: 48, // 버튼 높이 
                child: ElevatedButton(
                  //로딩 중일 때는 버튼 비활성화 
                  onPressed: _isLoading ? null : _login,
                  child: _isLoading
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(),// 로딩 인디케이터
                      )
                    : const Text('로그인'),
                ),
              ),
              const SizedBox(height: 16),
              
              // 회원가입 페이지로 이동하는 링크
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('계정이 없으신가요? '),
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => const SignupPage(),
                        ),
                      );
                    },
                    child: const Text('회원가입'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
} 