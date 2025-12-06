import 'package:flutter/material.dart';
import 'package:project_arduino2/screens/adc_group_selection_page.dart';
import 'package:project_arduino2/screens/valve_control_page.dart';
import 'package:project_arduino2/screens/login_page.dart';

class ModeSelectionPage extends StatelessWidget {
  final String? userId;

  const ModeSelectionPage({super.key, this.userId});

  void _selectMode(BuildContext context, int mode) {
    if (mode == 1) {
      // ADC 측정 선택 → 그룹 선택 화면으로 이동
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => AdcGroupSelectionPage(userId: userId),
        ),
      );
    } else if (mode == 2) {
      // 솔레노이드 제어 선택 → 밸브 제어 전용 화면
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => ValveControlPage(userId: userId),
        ),
      );
    } else if (mode == 3) {
      // 종료 (LOG OUT)
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const LoginPage()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = userId != null ? '$userId 님 환영합니다!' : '모드 선택';
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        automaticallyImplyLeading: false,
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('모드를 선택 하세요 ',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              const SizedBox(height: 48),
              _buildModeButton(context, 1, ' ADC 측정 '),
              const SizedBox(height: 16),
              _buildModeButton(context, 2, ' 솔레노이드 제어 '),
              const SizedBox(height: 16),
              _buildModeButton(context, 3, ' 종료 '),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModeButton(BuildContext context, int mode, String label) {
    return SizedBox(
      width: double.infinity,
      height: 60,
      child: ElevatedButton(
        onPressed: () => _selectMode(context, mode),
        style: ElevatedButton.styleFrom(
          backgroundColor: Theme.of(context).primaryColor,
          foregroundColor: Colors.white,
        ),
        child: Text(label, style: const TextStyle(fontSize: 18)),
      ),
    );
  }
}
