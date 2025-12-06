// lib/serial_data_parser.dart
import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_libserialport/flutter_libserialport.dart';

/// 명령 ACK 처리 모드
/// - okErr: OK/ERR 라인 응답을 기다림 (기본)
/// - timeoutSuccess: 타임아웃이어도 성공으로 간주
/// - none: 전송만 하고 즉시 반환(fire-and-forget)
enum AckMode { okErr, timeoutSuccess, none }

// -------------------------------
// (선택) 연결 상태를 스트림으로 내보내고 싶을 때 쓰는 매니저
// -------------------------------
class SerialConnectionManager {
  final SerialDataParser _parser;
  bool _isConnected = false;
  String _lastError = '';

  final _connectionController = StreamController<bool>.broadcast();
  final _errorController = StreamController<String>.broadcast();

  Stream<bool> get connectionStream => _connectionController.stream;
  Stream<String> get errorStream => _errorController.stream;

  SerialConnectionManager(this._parser) {
    _parser.onConnectionChanged = (connected) {
      _isConnected = connected;
      _connectionController.add(connected);
    };
    _parser.onError = (error) {
      _lastError = error;
      _errorController.add(error);
    };
  }

  Future<void> connect(String portName, {int baudRate = SerialDataParser.defaultBaudRate}) async {
    try {
      _parser.connect(portName, baudRate: baudRate);
      _isConnected = true;
      _lastError = '';
      _errorController.add('');
    } catch (e) {
      _isConnected = false;
      _lastError = e.toString();
      _errorController.add(e.toString());
      rethrow;
    }
  }

  void disconnect() {
    _parser.disconnect();
    _isConnected = false;
  }

  void dispose() {
    _connectionController.close();
    _errorController.close();
  }

  bool get connectionStatus => _isConnected;
  String get lastError => _lastError;
}

// -------------------------------
// 실제 시리얼 파서/제어
// -------------------------------
class SerialDataParser {
  // 외부에서 쓰는 기본값
  static const String defaultPort = 'COM10';
  static const int defaultBaudRate = 38400;

  // 그룹별 채널 매핑
  final int group;      // 1: PF0(+)/PF1(-), 2: PF3(+)/PF2(-)
  final int offsetG1;   // (옵션) 보정치
  final int offsetG2;   // (옵션) 보정치

  // 연결/IO
  SerialPort? _port;
  SerialPortReader? _reader;
  StreamSubscription<Uint8List>? _subscription;
  final List<int> _buffer = <int>[]; // 공용 입력 버퍼(이진/텍스트 함께 처리)

  // 상태 콜백
  void Function(bool)? onConnectionChanged;
  void Function(String)? onError;
  bool _isConnected = false;
  bool get isConnected => _isConnected;

  // 통계/최근값
  int _validPackets = 0;
  int _invalidPackets = 0;
  DateTime _lastPacketTime = DateTime.now();
  final List<Duration> _packetIntervals = [];
  int _lastRaw0 = 0;
  int _lastRaw1 = 0;

  // 오토제로
  bool _autoZeroEnabled = true;
  int _autoZeroCount = 0;
  int _autoZeroNeeded = 400;  // 1초(400Hz)
  double _autoZeroSum0 = 0.0;
  double _autoZeroSum1 = 0.0;
  bool _autoZeroDone = false;
  double _offset0 = 0.0;
  double _offset1 = 0.0;

  // 최근 7바이트 패킷 디버그용
  List<int> _lastPacketBytes = const [];
  int _lastChecksum = 0;
  bool _lastChecksumValid = false;

  // 디버깅용 카운터
  int _receiveCount = 0;

  // ===== 명령 송신/응답 =====
  Completer<void>? _pendingCmd;
  Timer? _cmdTimeout;
  final StringBuffer _lineBuf = StringBuffer(); // (옵션) 순수 라인 파싱용 버퍼
  bool _debugCmd = true; // 명령 TX/RX 로그 토글

  SerialDataParser({
    required this.group,
    this.offsetG1 = 0,
    this.offsetG2 = 0,
    this.onConnectionChanged,
    this.onError,
  });

  // -------------------------------
  // 연결/해제
  // -------------------------------
  void connect(String portName, {int baudRate = defaultBaudRate}) {
    try {
      final ports = SerialPort.availablePorts;
      if (!ports.contains(portName)) {
        final msg = 'Port $portName not found. Available: $ports';
        onError?.call(msg);
        throw Exception(msg);
      }

      // 연결 시 offset 상태 확인
      if (_autoZeroDone) {
        debugPrint('[Connect] 기존 offset 유지: off0=${_offset0.toStringAsFixed(2)}, off1=${_offset1.toStringAsFixed(2)}');
      } else {
        debugPrint('[Connect] Auto-zero 미완료 - 연결 후 자동으로 시작됩니다');
      }

      _port = SerialPort(portName);
      if (!_port!.openReadWrite()) {
        final msg = 'Failed to open port $portName';
        onError?.call(msg);
        throw Exception(msg);
      }

      _port!.config = SerialPortConfig()
        ..baudRate = baudRate
        ..bits = 8
        ..stopBits = 1
        ..parity = SerialPortParity.none
        ..setFlowControl(SerialPortFlowControl.none);

      _reader = SerialPortReader(_port!, timeout: 1000);
      _subscription = _reader!.stream.listen(
        _processData,
        onError: (err) {
          debugPrint('[SERIAL] onError: $err');
          onError?.call(err.toString());
          _isConnected = false;
          onConnectionChanged?.call(false);
        },
        cancelOnError: false,
      );

      _isConnected = true;
      onConnectionChanged?.call(true);
      debugPrint('[SERIAL] Connected to $portName @ ${baudRate}bps');
    } catch (e) {
      debugPrint('[SERIAL] open failed: $e');
      disconnect();
      rethrow;
    }
  }

  void disconnect() {
    _cmdTimeout?.cancel();
    if (_pendingCmd != null && !_pendingCmd!.isCompleted) {
      _pendingCmd!.completeError('disconnected');
    }
    _pendingCmd = null;

    _subscription?.cancel();
    _subscription = null;
    try {
      _reader?.close();
    } catch (_) {}
    _reader = null;

    if (_port?.isOpen ?? false) {
      _port?.close();
    }
    _port = null;

    _buffer.clear();
    _isConnected = false;
    onConnectionChanged?.call(false);
    debugPrint('[SERIAL] Disconnected');
  }

  // -------------------------------
  // 포트 write 헬퍼
  // -------------------------------
  Future<void> _writeBytes(Uint8List bytes) async {
    if (_port == null || !_port!.isOpen) throw Exception('port not open');
    final written = _port!.write(bytes);
    if (written != bytes.length) {
      throw Exception('short write: $written/${bytes.length}');
    }
  }

  // -------------------------------
  // 텍스트 명령 송신 (ACK 모드 지원)
  // -------------------------------
  Future<void> sendRaw(
    String line, {
    Duration timeout = const Duration(milliseconds: 600),
    AckMode ack = AckMode.okErr,
  }) async {
    // 다른 명령 진행 중이면 충돌 방지 (단, fire-and-forget은 예외)
    if (_pendingCmd != null && ack != AckMode.none) {
      throw Exception('command in-flight');
    }

    // fire-and-forget 모드: 전송만 하고 즉시 반환
    if (ack == AckMode.none) {
      await _writeBytes(Uint8List.fromList(line.codeUnits));
      if (_debugCmd) {
        debugPrint('[TX] ${line.replaceAll('\r', '\\r').replaceAll('\n', '\\n')} (no-ack)');
      }
      return;
    }

    // OK/ERR 또는 timeoutSuccess 모드
    _pendingCmd = Completer<void>();
    await _writeBytes(Uint8List.fromList(line.codeUnits));
    if (_debugCmd) {
      debugPrint('[TX] ${line.replaceAll('\r', '\\r').replaceAll('\n', '\\n')}');
    }

    _cmdTimeout?.cancel();
    _cmdTimeout = Timer(timeout, () {
      if (_pendingCmd?.isCompleted == false) {
        if (ack == AckMode.timeoutSuccess) {
          _pendingCmd?.complete(); // 타임아웃이어도 성공으로 간주
        } else {
          _pendingCmd?.completeError('timeout');
        }
        _pendingCmd = null;
      }
    });

    return _pendingCmd!.future;
  }

  // -------------------------------
  // 밸브/ADC 제어 API (펌웨어 문자열에 맞게 조정)
  // -------------------------------
  Future<void> setValvePercent(int p) async {
    if (p < 0 || p > 100) throw Exception('valve percent out of range');
    // OK를 안 주는 펌웨어도 고려 → timeoutSuccess
    await sendRaw('sv $p\r', ack: AckMode.timeoutSuccess);
  }

  Future<void> valveOpen()  => sendRaw('open\r',   ack: AckMode.timeoutSuccess);
  Future<void> valveClose() => sendRaw('close\r',  ack: AckMode.timeoutSuccess);
  Future<void> valveStop()  => sendRaw('s\r',      ack: AckMode.timeoutSuccess);
  Future<void> valveStatus()=> sendRaw('status\r', ack: AckMode.timeoutSuccess);

  Future<void> setAdcGain(int g) async {
    if (![1, 2, 4, 5].contains(g)) {
      debugPrint('[WARN] unusual gain: $g');
    }
    await sendRaw('ADCGAIN $g\r', ack: AckMode.timeoutSuccess);
  }

  // -------------------------------
  // 수신 처리: 텍스트 라인 vs 7바이트 패킷 같이 처리
  // -------------------------------
  void _processData(Uint8List chunk) {
    // 들어오는 바이트 수 로그 추가 (처음 몇 번만)
    if (chunk.isNotEmpty) {
      _receiveCount++;
      if (_receiveCount <= 5 || _receiveCount % 100 == 0) {
        debugPrint('[SERIAL] Received ${chunk.length} bytes (total receives: $_receiveCount), first bytes: ${chunk.take(10).toList()}');
      }
    }
    
    _buffer.addAll(chunk);

    try {
      while (true) {
        final len = _buffer.length;
        if (len == 0) break;

        // 텍스트 라인('\n')과 헤더(0xAA 0x55) 중 앞선 이벤트를 먼저 처리
        final lfIdx = _buffer.indexOf(0x0A); // '\n'
        int hdrIdx = -1;
        for (int i = 0; i <= len - 2; i++) {
          if (_buffer[i] == 0xAA && _buffer[i + 1] == 0x55) {
            hdrIdx = i;
            if (i > 0) {
              debugPrint('[SERIAL] Found packet header at index $i (skipping ${i} bytes)');
            }
            break;
          }
        }

        if (lfIdx < 0 && hdrIdx < 0) {
          // 헤더를 찾지 못했을 때 로그 (버퍼가 충분히 클 때만)
          if (len > 20 && len % 100 == 0) {
            debugPrint('[SERIAL] No header found, buffer size: $len, first bytes: ${_buffer.take(20).toList()}');
          }
          break; // 이벤트 없음
        }

        // 1) 텍스트 라인이 더 앞이면 텍스트 먼저
        if (lfIdx >= 0 && (hdrIdx < 0 || lfIdx < hdrIdx)) {
          final lineBytes = _buffer.sublist(0, lfIdx + 1);
          _buffer.removeRange(0, lfIdx + 1);

          final line = String.fromCharCodes(lineBytes).trim();
          if (_debugCmd) debugPrint('[RX] "$line"');

          // 명령 응답
          if (line == 'OK') {
            _cmdTimeout?.cancel();
            _cmdTimeout = null;
            _pendingCmd?.complete();
            _pendingCmd = null;
            continue;
          }
          if (line.startsWith('ERR')) {
            _cmdTimeout?.cancel();
            _cmdTimeout = null;
            _pendingCmd?.completeError(line);
            _pendingCmd = null;
            continue;
          }

          // (선택) 텍스트로 내려오는 데이터 라인
          if (line.startsWith('D,')) {
            try {
              final parts = line.split(',');
              final adc0 = int.parse(parts[1]);
              final adc1 = int.parse(parts[2]);
              final combined = double.parse(parts[3]);
              _lastRaw0 = adc0 & 0x03FF;
              _lastRaw1 = adc1 & 0x03FF;
              _lastPacketTime = DateTime.now();
              // combined는 화면에서 계산하므로 여기선 보관만 가능
            } catch (_) {/* ignore */}
            continue;
          }

          // 기타 로그 라인은 무시
          continue;
        }

        // 2) 7바이트 패킷이 더 앞이면 패킷 처리
        if (hdrIdx >= 0) {
          if (hdrIdx + 7 > _buffer.length) {
            // 패킷이 아직 완전히 오지 않음
            if (_buffer.length % 50 == 0) {
              debugPrint('[SERIAL] Waiting for complete packet: have ${_buffer.length - hdrIdx} bytes, need 7');
            }
            break; // 아직 다 안옴
          }

          final packet = _buffer.sublist(hdrIdx, hdrIdx + 7);
          final ok = parsePacket(packet);
          if (ok) {
            _buffer.removeRange(0, hdrIdx + 7);
            _validPackets++;
            if (_validPackets <= 5 || _validPackets % 100 == 0) {
              debugPrint('[SERIAL] Valid packet #$_validPackets received');
            }
          } else {
            _buffer.removeRange(0, hdrIdx + 1); // 재동기화
            _invalidPackets++;
            if (_invalidPackets <= 5 || _invalidPackets % 50 == 0) {
              debugPrint('[SERIAL] Invalid packet #$_invalidPackets (parsing failed)');
            }
          }
          continue;
        }
      }

      // 안전장치: 버퍼 과도 시 정리
      if (_buffer.length > 4096) {
        debugPrint('[SERIAL] Buffer overflow (${_buffer.length}), clearing');
        _buffer.clear();
      }
    } catch (e) {
      debugPrint('[SERIAL] process error: $e');
      _buffer.clear();
    }
  }

  // -------------------------------
  // 7바이트 패킷 파싱 (0xAA 0x55 + raw0 + raw1 + checksum)
  // -------------------------------
  bool parsePacket(List<int> packet) {
    if (packet.length != 7) {
      debugPrint('[PKT] Invalid length: ${packet.length}');
      return false;
    }
    if (packet[0] != 0xAA || packet[1] != 0x55) {
      debugPrint('[PKT] Invalid header: 0x${packet[0].toRadixString(16)} 0x${packet[1].toRadixString(16)}');
      return false;
    }

    final raw0 = ((packet[3] << 8) | packet[2]) & 0x03FF;
    final raw1 = ((packet[5] << 8) | packet[4]) & 0x03FF;

    final calcChecksum = (packet[2] + packet[3] + packet[4] + packet[5]) & 0xFF;
    final checksumValid = (calcChecksum == packet[6]);

    _lastPacketBytes = List<int>.from(packet);
    _lastChecksum = calcChecksum;
    _lastChecksumValid = checksumValid;

    if (!checksumValid) {
      debugPrint('[PKT] Checksum mismatch: calc=$calcChecksum, recv=${packet[6]}');
      return false;
    }

    // 적용
    _lastRaw0 = raw0;
    _lastRaw1 = raw1;

    // 타임스탬프/간격 통계
    final now = DateTime.now();
    final dt = now.difference(_lastPacketTime);
    _lastPacketTime = now;
    _packetIntervals.add(dt);
    if (_packetIntervals.length > 2000) _packetIntervals.removeAt(0);

    // Auto-zero 누적
    if (_autoZeroEnabled && !_autoZeroDone) {
      _autoZeroSum0 += _lastRaw0;
      _autoZeroSum1 += _lastRaw1;
      _autoZeroCount++;
      if (_autoZeroCount >= _autoZeroNeeded) {
        _offset0 = _autoZeroSum0 / _autoZeroCount;
        _offset1 = _autoZeroSum1 / _autoZeroCount;
        _autoZeroDone = true;
        debugPrint('[Auto-zero] off0=${_offset0.toStringAsFixed(2)}, off1=${_offset1.toStringAsFixed(2)} (n=$_autoZeroCount)');
        debugPrint('[Auto-zero] Offset 설정 완료 - 이후 모든 데이터에 적용됩니다');
      }
    }

    // 주기적으로 offset 적용 상태 확인 (100개 패킷마다)
    if (_autoZeroDone && _validPackets % 100 == 0) {
      final d0 = _lastRaw0 - _offset0;
      final d1 = _lastRaw1 - _offset1;
      debugPrint('[Offset Check] raw0=$_lastRaw0, raw1=$_lastRaw1 | offset0=${_offset0.toStringAsFixed(2)}, offset1=${_offset1.toStringAsFixed(2)} | corrected: d0=${d0.toStringAsFixed(2)}, d1=${d1.toStringAsFixed(2)}');
    }

    return true;
  }

  // -------------------------------
  // 값 조회/계산
  // -------------------------------
  (int, int) getRawValues() => (_lastRaw0, _lastRaw1);

  (int, int, int) getProcessedValues() {
    // 오프셋 보정
    final d0 = _lastRaw0 - _offset0;
    final d1 = _lastRaw1 - _offset1;

    // 그룹별 채널 매핑
    double vPosRaw, vNegRaw;
    if (group == 1) {
      // PF0(+), PF1(-)
      vPosRaw = d0;
      vNegRaw = -d1;
    } else {
      // PF3(+), PF2(-)
      vPosRaw = d1;
      vNegRaw = -d0;
    }

    const deadBand = 0;
    final vPos = vPosRaw > deadBand ? vPosRaw : 0.0;
    final vNeg = vNegRaw < -deadBand ? vNegRaw : 0.0;

    final vPosClamped = vPos.clamp(0.0, 1023.0);
    final vNegClamped = vNeg.clamp(-1023.0, 0.0);

    final combined = vPosClamped.abs() >= vNegClamped.abs() ? vPosClamped : vNegClamped;
    return (vPosClamped.toInt(), vNegClamped.toInt(), combined.toInt());
  }

  DateTime getLastPacketTime() => _lastPacketTime;

  void resetStats() {
    debugPrint('[Reset] 통계 리셋 - offset도 함께 리셋됩니다 (off0=${_offset0.toStringAsFixed(2)}, off1=${_offset1.toStringAsFixed(2)})');
    _validPackets = 0;
    _invalidPackets = 0;
    _lastPacketTime = DateTime.now();
    _packetIntervals.clear();
    _buffer.clear();

    _autoZeroCount = 0;
    _autoZeroSum0 = 0.0;
    _autoZeroSum1 = 0.0;
    _autoZeroDone = false;
    _offset0 = 0.0;
    _offset1 = 0.0;

    _lastRaw0 = 0;
    _lastRaw1 = 0;
    debugPrint('[Reset] 완료 - Auto-zero가 다시 시작됩니다');
  }

  // -------------------------------
  // (옵션) 장비 스타트/스톱 신호
  // -------------------------------
  void sendStartCommand() {
    if (_port == null || !_port!.isOpen) {
      debugPrint('[SERIAL] Cannot send start command: port not open');
      return;
    }
    
    // 이전 명령이 완료될 때까지 대기
    if (_pendingCmd != null && !_pendingCmd!.isCompleted) {
      debugPrint('[SERIAL] Waiting for pending command to complete before sending start...');
      _pendingCmd!.future.then((_) {
        _sendStartCommandInternal();
      }).catchError((e) {
        debugPrint('[SERIAL] Pending command failed, sending start anyway: $e');
        _sendStartCommandInternal();
      });
    } else {
      _sendStartCommandInternal();
    }
  }
  
  void _sendStartCommandInternal() {
    if (_port == null || !_port!.isOpen) return;
    
    final cmd = group == 1 ? '0' : '1';
    final bytes = Uint8List.fromList(cmd.codeUnits);
    final written = _port!.write(bytes);
    
    if (written == bytes.length) {
      debugPrint('[SERIAL] Sent start: $cmd (group $group) - ${bytes.length} bytes written');
    } else {
      debugPrint('[SERIAL] Failed to send start: only $written/${bytes.length} bytes written');
    }
  }

  void sendStopCommand() {
    if (_port != null && _port!.isOpen) {
      _port!.write(Uint8List.fromList('e'.codeUnits));
      debugPrint('[SERIAL] Sent stop: e');
    }
  }
}
