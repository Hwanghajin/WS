import 'dart:async';
import 'dart:io';


import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:project_arduino2/serial_data_parser.dart';
import 'package:project_arduino2/visualization/chart_data.dart';
import 'package:project_arduino2/visualization/real_time_chart.dart';
import 'package:project_arduino2/screens/mode_selection_page.dart';

class SerialMonitorPage extends StatefulWidget {
  final int selectedMode; // 1: MAX
  final String? userId;


  const SerialMonitorPage({
    super.key,
    required this.selectedMode,
    this.userId,
  });

  @override
  State<SerialMonitorPage> createState() => _SerialMonitorPageState();
}

class _SerialMonitorPageState extends State<SerialMonitorPage> {
  static const int group = 1;

  final SerialDataParser _parser = SerialDataParser(group: group);
  final GlobalKey _chartKey = GlobalKey();
  ChartData _chartData = ChartData.empty();

  Timer? _updateTimer;
  double _elapsedTime = 0.0;
  bool _isConnected = false;
  String _lastError = '';
  bool _isRecording = false;

  // 400Hz 수신 가정. 5개 중 4개만 그려서 부하 감소
  int _visualizationCounter = 0;
  static const int _visualizationInterval = 5;

  // 밸브 제어 버튼 제거됨 (ADC 측정 모드에서는 밸브 제어 없음)

  @override
  void initState() {
    super.initState();

    _parser.onConnectionChanged = (connected) {
      if (!mounted) return;
      setState(() => _isConnected = connected);
    };
    _parser.onError = (error) {
      if (!mounted) return;
      setState(() => _lastError = error);
    };

    _connectSerial();
    _startUpdateTimer();
    
    // ADC 측정 모드에서는 밸브 제어 없이 데이터만 수신
    // 밸브 제어는 별도의 솔레노이드 제어 세션에서만 사용
  }

  void _connectSerial() {
    try {
      _parser.connect(SerialDataParser.defaultPort);
      
      // 연결 후 바로 ADC 모드 시작 (밸브 제어 명령 없음!)
      // Python 코드 구조: ADC 측정 세션에서는 밸브 제어 없이 바로 ADC 모드 시작
      Future.delayed(const Duration(milliseconds: 500), () async {
        if (!_parser.isConnected) {
          debugPrint('[UI] Port not connected, cannot send start command');
          return;
        }
        
        debugPrint('[UI] Starting ADC mode (Group ${_parser.group}) - no valve control');
        
        // Python 코드처럼 직접 '0' 또는 '1' 전송
        try {
          _parser.sendStartCommand();  // '0' 또는 '1' 전송 → ADC 모드 시작
          debugPrint('[UI] ADC start command sent (group ${_parser.group})');
          
          // 패킷 수신 확인 (디버깅용)
          Future.delayed(const Duration(milliseconds: 1000), () {
            final (raw0, raw1) = _parser.getRawValues();
            final packetTime = _parser.getLastPacketTime();
            debugPrint('[UI] After 1s - Raw values: ($raw0, $raw1), Last packet: $packetTime');
          });
          Future.delayed(const Duration(milliseconds: 2000), () {
            final (raw0, raw1) = _parser.getRawValues();
            final packetTime = _parser.getLastPacketTime();
            debugPrint('[UI] After 2s - Raw values: ($raw0, $raw1), Last packet: $packetTime');
          });
        } catch (e) {
          debugPrint('[UI] Failed to send start command: $e');
        }
      });
    } catch (e) {
      debugPrint('Failed to connect: $e');
    }
  }

  void _startUpdateTimer() {
    _updateTimer?.cancel();
    DateTime lastUpdate = DateTime.now();

    // 2.5ms(400Hz) 주기
    _updateTimer = Timer.periodic(const Duration(microseconds: 2500), (timer) {
      final now = DateTime.now();
      final interval = now.difference(lastUpdate);
      // debugPrint('tick ${interval.inMicroseconds}us');
      lastUpdate = now;

      if (_parser.isConnected) {
        final (v0, v1, combined) = _parser.getProcessedValues();
        final (raw0, raw1) = _parser.getRawValues();
        final packetTime = _parser.getLastPacketTime();

        if (_chartData.timestamps.isEmpty) {
          _elapsedTime = 0.0;
        } else {
          _elapsedTime = packetTime
                  .difference(_chartData.timestamps.first)
                  .inMicroseconds /
              1000000.0;
        }

        _visualizationCounter++;
        if (_visualizationCounter >= _visualizationInterval) {
          _visualizationCounter = 0;
        }

        // 5개 중 4개만 그려서 부하 감소
        if (_visualizationCounter < 4) {
          if (!mounted) return;
          setState(() {
            _chartData = _chartData
                .addRawData(raw0, raw1, combined.toDouble())
                .updateDisplay(
                    timeWindow: RealTimeChart
                        .DEFAULT_TIME_WINDOW); // 최신 윈도우만 유지(스크롤UX)
          });
        }
      }
    });
  }

  @override
  void dispose() {
    _updateTimer?.cancel();
    _parser.disconnect();
    super.dispose();
  }

  // 밸브 제어 기능 제거됨 - ADC 측정 모드에서는 밸브 제어 없음
  // 밸브 제어는 별도의 솔레노이드 제어 페이지에서만 사용

  // ---------------------------
  // CSV 저장(전체)
  // ---------------------------
  Future<void> _saveToCSV() async {
    try {
      final path = await _chartData.saveToCSV(userId: widget.userId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('데이터가 저장되었습니다: $path')),
      );
      await Share.shareXFiles([XFile(path)]);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('저장 실패: $e')),
      );
    }
  }

  // ---------------------------
  // CSV 저장(부분: 구간 지정)
  // ---------------------------
  Future<void> _savePartialCSV(double? start, double? end) async {
    try {
      final filtered = _chartData;
      if (filtered.allTimes.isEmpty) {
        throw '데이터가 없습니다.';
      }

      double minTime = filtered.allTimes.first;
      double maxTime = filtered.allTimes.last;
      double s = start ?? minTime;
      double e = end ?? maxTime;

      if (s < minTime) s = minTime;
      if (e > maxTime) e = maxTime;
      if (s > e) throw '시작 시간이 끝 시간보다 큽니다.';

      final buffer = StringBuffer()..writeln('Time (s),ADC0,ADC1,Combined');

      // 400Hz 기준 샘플링 간격 0.0025s(=2.5ms)
      for (double t = s; t <= e; t += 0.0025) {
        // 가장 가까운 인덱스
        int idx = 0;
        double minDiff = (filtered.allTimes[0] - t).abs();
        for (int i = 1; i < filtered.allTimes.length; i++) {
          final diff = (filtered.allTimes[i] - t).abs();
          if (diff < minDiff) {
            minDiff = diff;
            idx = i;
          }
        }
        buffer.writeln(
            '${filtered.allTimes[idx].toStringAsFixed(6)},${filtered.allAdc0Values[idx]},${filtered.allAdc1Values[idx]},${filtered.allCombined[idx].toStringAsFixed(3)}');
      }

      final directory = await getApplicationDocumentsDirectory();
      final now = DateTime.now();
      final formatter = DateFormat('yyyyMMdd_HHmmss');
      final fileName = '${widget.userId ?? 'user'}_${formatter.format(now)}.csv';
      final file = File('${directory.path}\\$fileName');

      await file.writeAsString(buffer.toString());

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('부분 데이터가 저장되었습니다: ${file.path}')),
      );
      await Share.shareXFiles([XFile(file.path)]);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('저장 실패: $e')),
      );
    }
  }

  // 부분 녹화 구간 입력 다이얼로그
  void _showPartialDialog() {
    final startController = TextEditingController();
    final endController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('부분 녹화 구간 설정'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('몇 초부터 몇 초까지 녹화할까요?'),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: startController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: '시작 (초)'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text('~'),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: endController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: '끝 (초)'),
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('취소'),
            ),
            ElevatedButton(
              onPressed: () {
                final start = double.tryParse(startController.text);
                final end = double.tryParse(endController.text);
                Navigator.of(context).pop();
                _savePartialCSV(start, end);
              },
              child: const Text('확인'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: theme.colorScheme.inversePrimary,
        title: Text('Arduino Serial Monitor • Mode ${widget.selectedMode}'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(builder: (_) => const ModeSelectionPage()),
            );
          },
        ),
        actions: [
          // 전체 녹화/중지
          ElevatedButton.icon(
            icon: Icon(_isRecording ? Icons.stop : Icons.fiber_manual_record),
            label: Text(_isRecording ? '녹화 중지' : '전체 녹화'),
            style: ElevatedButton.styleFrom(
              backgroundColor:
                  _isRecording ? Colors.red : theme.primaryColor,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              setState(() {
                _isRecording = !_isRecording;
                if (!_isRecording) {
                  _saveToCSV(); // 중지 시 저장
                }
              });
            },
          ),
          const SizedBox(width: 8),

          // 부분 녹화
          ElevatedButton.icon(
            icon: const Icon(Icons.save_alt),
            label: const Text('부분 녹화'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.deepPurple,
              foregroundColor: Colors.white,
            ),
            onPressed: _showPartialDialog,
          ),
          const SizedBox(width: 8),

          // 연결 토글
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

          // 리셋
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

        // ADC 측정 모드에서는 밸브 제어 버튼 제거 (플로우차트 구조에 따라)
      ),

      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            if (_lastError.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 16.0),
                child: Text('Error: $_lastError',
                    style: const TextStyle(color: Colors.red)),
              ),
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
                  chartData: _chartData
                      .updateDisplay(
                          timeWindow:
                              RealTimeChart.DEFAULT_TIME_WINDOW), // 최신 뷰 유지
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
