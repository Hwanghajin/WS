import 'package:flutter/material.dart';
import 'package:project_arduino2/serial_data_parser.dart';
import 'package:project_arduino2/screens/mode_selection_page.dart';

class ValveControlPage extends StatefulWidget {
  final String? userId;

  const ValveControlPage({super.key, this.userId});

  @override
  State<ValveControlPage> createState() => _ValveControlPageState();
}

class _ValveControlPageState extends State<ValveControlPage> {
  final SerialDataParser _parser = SerialDataParser(group: 1); // 그룹은 밸브 제어에 영향 없음
  bool _isConnected = false;
  String _lastError = '';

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
  }

  void _connectSerial() {
    try {
      _parser.connect(SerialDataParser.defaultPort);
      Future.delayed(const Duration(milliseconds: 300), () {
        _parser.valveStatus();
        debugPrint('[UI] Valve control session started');
      });
    } catch (e) {
      debugPrint('Failed to connect: $e');
    }
  }

  @override
  void dispose() {
    _parser.disconnect();
    super.dispose();
  }

  Future<void> _sendValveCommand(String command) async {
    try {
      if (command == 'open') {
        await _parser.valveOpen();
      } else if (command == 'close') {
        await _parser.valveClose();
      } else if (command == 'stop' || command == 's') {
        await _parser.valveStop();
      } else if (command.startsWith('sv ')) {
        final parts = command.split(' ');
        if (parts.length == 2) {
          final percent = int.tryParse(parts[1]);
          if (percent != null && percent >= 0 && percent <= 100) {
            await _parser.setValvePercent(percent);
          } else {
            throw Exception('Invalid valve percentage (0-100)');
          }
        }
      } else if (command == 'status') {
        await _parser.valveStatus();
      } else {
        throw Exception('Unknown command');
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('명령 전송: $command')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('명령 실패: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('솔레노이드 제어'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (_) => ModeSelectionPage(userId: widget.userId),
              ),
            );
          },
        ),
        actions: [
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
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_lastError.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 16.0),
                child: Text(
                  'Error: $_lastError',
                  style: const TextStyle(color: Colors.red),
                ),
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
            const Text(
              '명령어:',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text('  open / close / s(정지)'),
            const Text('  sv N     → 개도율 N% (0..100)'),
            const Text('  status   → UART/모드 상태 표시'),
            const SizedBox(height: 24),
            // 빠른 명령 버튼
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton(
                  onPressed: () => _sendValveCommand('open'),
                  child: const Text('Open'),
                ),
                ElevatedButton(
                  onPressed: () => _sendValveCommand('close'),
                  child: const Text('Close'),
                ),
                ElevatedButton(
                  onPressed: () => _sendValveCommand('stop'),
                  child: const Text('Stop'),
                ),
                ElevatedButton(
                  onPressed: () => _sendValveCommand('status'),
                  child: const Text('Status'),
                ),
              ],
            ),
            const SizedBox(height: 24),
            const Text(
              '밸브 개도율 설정:',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            // 빠른 퍼센트 버튼
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton(
                  onPressed: () => _sendValveCommand('sv 0'),
                  child: const Text('0%'),
                ),
                ElevatedButton(
                  onPressed: () => _sendValveCommand('sv 25'),
                  child: const Text('25%'),
                ),
                ElevatedButton(
                  onPressed: () => _sendValveCommand('sv 50'),
                  child: const Text('50%'),
                ),
                ElevatedButton(
                  onPressed: () => _sendValveCommand('sv 75'),
                  child: const Text('75%'),
                ),
                ElevatedButton(
                  onPressed: () => _sendValveCommand('sv 100'),
                  child: const Text('100%'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

