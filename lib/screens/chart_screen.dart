// 차트 데이터 관리 클래스
import 'package:fl_chart/fl_chart.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:intl/intl.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class ChartDataManager {
  final List<FlSpot> displayPoints;  // UI 표시용 포인트
  final List<double> allTimes;       // 모든 시간 데이터 (초 단위)
  final List<int> allAdc0Values;     // 모든 ADC0 값
  final List<int> allAdc1Values;     // 모든 ADC1 값
  final List<double> allCombined;    // 모든 Combined 값
  final List<DateTime> timestamps;    // 모든 타임스탬프
  final double? startTime;           // 기준 시각(첫 데이터의 초, nullable)
  final double lastUpdateTime;        // 마지막 업데이트 시각
  final double updateInterval;        // 업데이트 간격(초)
  
  const ChartDataManager(
    this.displayPoints,
    this.allTimes,
    this.allAdc0Values,
    this.allAdc1Values,
    this.allCombined,
    this.timestamps,
    this.startTime,
    this.lastUpdateTime,
    this.updateInterval,
  );

  factory ChartDataManager.empty() {
    return const ChartDataManager([], [], [], [], [], [], null, 0.0, 0.0025);
  }

  // 모든 데이터 추가 (저장용)
  ChartDataManager addRawData(int adc0, int adc1, double combined) {
    // 현재 시간을 초 단위로 기록
    final now = DateTime.now();
    final nowSec = now.millisecondsSinceEpoch / 1000.0;
    final base = startTime ?? nowSec;
    final timeInSeconds = nowSec - base;
    
    // 마지막 업데이트로부터 2.5ms 이상 지났는지 확인
    // if (timeInSeconds - lastUpdateTime < updateInterval) {
    //   return this;  // 너무 빨리 들어온 데이터는 무시
    // }

    final newAllTimes = List<double>.from(allTimes)..add(timeInSeconds);
    final newAllAdc0Values = List<int>.from(allAdc0Values)..add(adc0);
    final newAllAdc1Values = List<int>.from(allAdc1Values)..add(adc1);
    final newAllCombined = List<double>.from(allCombined)..add(combined);
    final newTimestamps = List<DateTime>.from(timestamps)..add(now);
    
    return ChartDataManager(
      displayPoints,  // UI 포인트는 그대로 유지
      newAllTimes,
      newAllAdc0Values,
      newAllAdc1Values,
      newAllCombined,
      newTimestamps,
      base, // startTime 유지
      timeInSeconds,  // 마지막 업데이트 시간 갱신
      updateInterval,
    );
  }

  // UI 표시 포인트 업데이트
  ChartDataManager updateDisplay({double timeWindow = 5.0}) {
    if (allTimes.isEmpty) return this;
    
    // 현재 시간을 기준으로 5초 전 시간 계산 (상대 시간 기준)
    final now = DateTime.now().millisecondsSinceEpoch / 1000.0;
    final base = startTime ?? now;
    final currentTime = now - base;
    final cutoffTime = currentTime - timeWindow;
    
    final newDisplayPoints = <FlSpot>[];
    for (var i = 0; i < allTimes.length; i++) {
      if (allTimes[i] >= cutoffTime) {
        newDisplayPoints.add(FlSpot(allTimes[i], allCombined[i]));
      }
    }

    return ChartDataManager(
      newDisplayPoints,
      allTimes,
      allAdc0Values,
      allAdc1Values,
      allCombined,
      timestamps,
      startTime,
      currentTime,  // 마지막 업데이트 시간 갱신
      updateInterval,
    );
  }

  // CSV 파일로 저장
  Future<String> saveToCSV() async {
    final directory = await getApplicationDocumentsDirectory();
    debugPrint('저장 디렉토리: ${directory.path}');
    
    final now = DateTime.now();
    final formatter = DateFormat('yyyyMMdd_HHmmss');
    final fileName = 'pressure_data_${formatter.format(now)}.csv';
    final file = File('${directory.path}\\$fileName');
    debugPrint('저장할 파일 경로: ${file.path}');

    final buffer = StringBuffer();
    buffer.writeln('Time (s),ADC0,ADC1,Combined');
    
    // 모든 데이터 저장
    for (var i = 0; i < allTimes.length; i++) {
      buffer.writeln('${allTimes[i].toStringAsFixed(6)},${allAdc0Values[i]},${allAdc1Values[i]},${allCombined[i].toStringAsFixed(3)}');
    }

    await file.writeAsString(buffer.toString());
    debugPrint('파일 저장 완료: ${file.path}');
    return file.path;
  }
} 