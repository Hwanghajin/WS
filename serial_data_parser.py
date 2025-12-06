import time
import logging
import serial
import threading

# 로그 설정
logging.basicConfig(level=logging.INFO,
                    format='%(asctime)s [%(levelname)s] %(message)s',
                    datefmt='%Y-%m-%d %H:%M:%S')

class SerialDataParser:
    def __init__(self, port, baudrate=19200, threshold0=26, threshold1=29):
        self.port = port
        self.baudrate = baudrate
        self.threshold0 = threshold0
        self.threshold1 = threshold1

        # 고정 간격 샘플링을 위한 리스트들
        self.timestamps = []
        self.adc0_values = []
        self.adc1_values = []
        self.combined_values = []

        self.data_lock = threading.Lock()
        self.running = False
        self.thread = None
        self.ser = None

        # 0.0025초마다 샘플링 (400Hz)
        self.sample_count = 0
        # 시리얼로부터 마지막 읽은 값 (데이터가 없으면 이전 값 유지)
        self.last_p0 = 0
        self.last_p1 = 0

    def open_serial(self):
        while True:
            try:
                self.ser = serial.Serial(self.port, self.baudrate, timeout=0.001)
                logging.info(f"Connected to {self.port} @ {self.baudrate}bps")
                return
            except serial.SerialException as e:
                logging.error(f"Cannot open {self.port}: {e}")
                new_port = input("Re-enter serial port or Enter to retry: ").strip()
                if new_port:
                    self.port = new_port

    def start(self):
        self.open_serial()
        self.running = True
        self.thread = threading.Thread(target=self._reader, daemon=True)
        self.thread.start()

    def stop(self):
        self.running = False
        if self.thread:
            self.thread.join()
        if self.ser:
            self.ser.close()
            logging.info("Serial port closed.")

    def _reader(self):
        buf = bytearray()
        while self.running:
            loop_start = time.perf_counter()
            try:
                # 가능한 모든 바이트를 읽음 (논블로킹)
                data = self.ser.read(self.ser.in_waiting or 1)
                if data:
                    buf.extend(data)
            except Exception as e:
                logging.error(f"Serial read error: {e}")
            
            # 버퍼에 7바이트 이상의 데이터가 있으면 패킷 처리
            while len(buf) >= 7:
                # 헤더 확인 (0xAA, 0x55)
                if buf[0] != 0xAA or buf[1] != 0x55:
                    buf.pop(0)
                    continue
                
                # 7바이트 패킷 파싱
                header1, header2, raw0_low, raw0_high, raw1_low, raw1_high, checksum = buf[:7]
                del buf[:7]
                
                # 16비트 값으로 변환
                raw0 = (raw0_high << 8) | raw0_low
                raw1 = (raw1_high << 8) | raw1_low
                
                # 체크섬 검증
                calc_checksum = (raw0_low + raw0_high + raw1_low + raw1_high) & 0xFF
                if calc_checksum != checksum:
                    logging.warning("Checksum error detected")
                    continue

                # 새 패킷 값 계산 (고정 오프셋 적용)
                new_p0 = raw0 - self.threshold0 if raw0 >= self.threshold0 else 0
                new_p1 = -(raw1 - self.threshold1) if raw1 >= self.threshold1 else 0

                # 최신값 업데이트
                self.last_p0, self.last_p1 = new_p0, new_p1

            # 패킷이 하나도 처리되지 않았으면 이전 값 사용
            p0 = self.last_p0
            p1 = self.last_p1
            chosen = p0 if abs(p0) >= abs(p1) else p1

            # 고정 타임스탬프 (0.0025초 간격)
            t = self.sample_count * 0.0025
            with self.data_lock:
                self.timestamps.append(t)
                self.adc0_values.append(p0)
                self.adc1_values.append(p1)
                self.combined_values.append(chosen)
            self.sample_count += 1

            # 남은 시간만큼 sleep하여 0.0025초 주기 유지
            elapsed = time.perf_counter() - loop_start
            sleep_time = 0.0025 - elapsed
            if sleep_time > 0:
                time.sleep(sleep_time)
        logging.info("Serial reader stopped.")

    def get_data(self):
        """현재까지 수집된 데이터를 반환"""
        with self.data_lock:
            return {
                'timestamps': self.timestamps.copy(),
                'adc0_values': self.adc0_values.copy(),
                'adc1_values': self.adc1_values.copy(),
                'combined_values': self.combined_values.copy()
            }

def main():
    port = input("Serial port (e.g., COM8): ").strip() or 'COM8'
    
    # 데이터 파서 생성 및 시작
    parser = SerialDataParser(port=port, baudrate=19200,
                            threshold0=26, threshold1=29)
    parser.start()

    try:
        # 데이터 수집 중...
        while True:
            time.sleep(1)
            data = parser.get_data()
            print(f"Collected {len(data['timestamps'])} samples")
            print("Last 10 combined values:", data['combined_values'][-10:])
    except KeyboardInterrupt:
        print("\nStopping data collection...")
    finally:
        parser.stop()

if __name__ == '__main__':
    main()