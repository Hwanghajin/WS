import 'package:flutter/material.dart';
import 'package:project_arduino2/screens/serial_monitor_page.dart';
import 'package:project_arduino2/screens/serial_monitor_page2.dart';
import 'package:project_arduino2/screens/mode_selection_page.dart';

class AdcGroupSelectionPage extends StatelessWidget {
  final String? userId;

  const AdcGroupSelectionPage({super.key, this.userId});

  void _selectGroup(BuildContext context, int group) {
    if (group == 1) {
      // MAX 모드 (Group 1)
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => SerialMonitorPage(
            selectedMode: 1,
            userId: userId,
          ),
        ),
      );
    } else if (group == 2) {
      // NORMAL 모드 (Group 2)
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => SerialMonitorPage2(
            selectedMode: 2,
            userId: userId,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ADC 측정 그룹 선택'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(builder: (_) => ModeSelectionPage(userId: userId)),
            );
          },
        ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'ADC 그룹을 선택하세요',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 32),
              const Text(
                'Group 1: PF0(+), PF1(-)',
                style: TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 8),
              _buildGroupButton(context, 1, 'MAX (Group 1)'),
              const SizedBox(height: 32),
              const Text(
                'Group 2: PF3(+), PF2(-)',
                style: TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 8),
              _buildGroupButton(context, 2, 'NORMAL (Group 2)'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGroupButton(BuildContext context, int group, String label) {
    return SizedBox(
      width: double.infinity,
      height: 60,
      child: ElevatedButton(
        onPressed: () => _selectGroup(context, group),
        style: ElevatedButton.styleFrom(
          backgroundColor: Theme.of(context).primaryColor,
          foregroundColor: Colors.white,
        ),
        child: Text(label, style: const TextStyle(fontSize: 18)),
      ),
    );
  }
}

