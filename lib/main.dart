// 메인 UI담당

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:project_arduino2/serial_data_parser.dart';
import 'package:project_arduino2/visualization/real_time_chart.dart';
import 'package:project_arduino2/visualization/chart_data.dart';
import 'package:share_plus/share_plus.dart';
import 'package:project_arduino2/screens/login_page.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Arduino Serial Monitor',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: const LoginPage(),  // SerialMonitorPage 대신 LoginPage를 시작 화면으로 설정
    );
  }
}

class SerialMonitorPage extends StatefulWidget {
  const SerialMonitorPage({super.key});

  @override
  State<SerialMonitorPage> createState() => _SerialMonitorPageState();
}

class _SerialMonitorPageState extends State<SerialMonitorPage> {
  static const int group = 1;  // 그룹 1 선택
  
  final SerialDataParser _parser = SerialDataParser(group: group);
  final GlobalKey _chartKey = GlobalKey();
  ChartData _chartData = ChartData.empty();
  Timer? _updateTimer;
  double _elapsedTime = 0.0;
  bool _isConnected = false;
  String _lastError = '';
  bool _isRecording = false;

  @override
  void initState() {
    super.initState();
    _parser.onConnectionChanged = (connected) {
      setState(() => _isConnected = connected);
    };
    _parser.onError = (error) {
      setState(() => _lastError = error);
    };
    _connectSerial();
    _startUpdateTimer();
  }

  void _connectSerial() {
    try {
      _parser.connect(SerialDataParser.defaultPort);  // 기본 포트 사용
    } catch (e) {
      debugPrint('Failed to connect: $e');
    }
  }

  void _startUpdateTimer() {
    _updateTimer?.cancel();
    DateTime lastUpdate = DateTime.now();

    // 통합된 타이머 (10ms = 100Hz)
    _updateTimer = Timer.periodic(const Duration(milliseconds: 10), (timer) {
      final now = DateTime.now();
      final interval = now.difference(lastUpdate);
      debugPrint('Timer tick at: ${now.millisecondsSinceEpoch}ms, interval: ${interval.inMicroseconds}µs');
      lastUpdate = now;

      if (_parser.isConnected) {
        // 데이터 수집
        final (v0, v1, combined) = _parser.getProcessedValues();
        final (raw0, raw1) = _parser.getRawValues();
        final packetTime = _parser.getLastPacketTime();
        
        if (_chartData.timestamps.isEmpty) {
          _elapsedTime = 0.0;
        } else {
          _elapsedTime = packetTime.difference(_chartData.timestamps.first).inMicroseconds / 1000000.0;
        }

        setState(() {
          // 데이터 저장 및 UI 업데이트
          _chartData = _chartData
            .addRawData(raw0, raw1, combined.toDouble())
            .updateDisplay(timeWindow: RealTimeChart.DEFAULT_TIME_WINDOW);
        });
      }
    });
  }

  @override
  void dispose() {
    _updateTimer?.cancel();
    _parser.disconnect();
    super.dispose();
  }

  // CSV 파일로 저장
  Future<void> _saveToCSV() async {
    try {
      final path = await _chartData.saveToCSV();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('데이터가 저장되었습니다: $path')),
      );
      await Share.shareXFiles([XFile(path)]);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('저장 실패: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: const Text('Arduino Serial Monitor'),
        actions: [
          // 녹화 시작/중지 버튼
          IconButton(
            icon: Icon(_isRecording ? Icons.stop : Icons.fiber_manual_record),
            color: _isRecording ? Colors.red : null,
            onPressed: () {
              setState(() {
                _isRecording = !_isRecording;
                if (!_isRecording) {
                  _saveToCSV();  // 녹화 중지시 CSV 저장
                }
              });
            },
          ),
          IconButton(
            icon: Icon(_isConnected ? Icons.link : Icons.link_off),
            onPressed: () {
              if (_isConnected) {
                _parser.disconnect();
                setState(() => _isConnected = false);
              } else {
                _connectSerial();
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              setState(() {
                _elapsedTime = 0.0;
                _chartData = ChartData.empty();
                _parser.resetStats();
              });
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // 연결 상태 및 에러 표시
            if (_lastError.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 16.0),
                child: Text(
                  'Error: $_lastError',
                  style: const TextStyle(color: Colors.red),
                ),
              ),
            // 연결 상태 표시
            Padding(
              padding: const EdgeInsets.only(bottom: 16.0),
              child: Text(
                'Status: ${_isConnected ? 'Connected' : 'Disconnected'}',
                style: TextStyle(
                  color: _isConnected ? Colors.green : Colors.red,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            Expanded(
              child: RepaintBoundary(
                key: _chartKey,
                child: RealTimeChart(
                  chartData: _chartData,
                  title: 'Pressure Values',
                  lineColor: Colors.green,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
