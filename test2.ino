#include <avr/io.h>
#include <avr/interrupt.h>
#include <util/delay.h>
#include <math.h>

#define F_CPU 16000000UL
#define OFFSET 100  // 기본 오프셋 값 (그룹1 기준)
#define PI 3.14159265359
#define TWO_PI (2.0 * PI)

// 시리얼 통신 초기화
void uart_init() {
  // 19200 bps 설정
  uint16_t ubrr = 8; // (16000000/16/19200)-1 = 51;
  UBRR0H = (uint8_t)(ubrr >> 8);
  UBRR0L = (uint8_t)(ubrr & 0xFF);

  // 송신 활성화
  UCSR0B = (1 << TXEN0);

  // 8비트 데이터, 1비트 스톱 비트
  UCSR0C = (1 << UCSZ01) | (1 << UCSZ00);
}

// 1바이트 전송
void uart_put_byte(uint8_t data) {
  while (!(UCSR0A & (1 << UDRE0)));
  UDR0 = data;
}

// 타이머1 설정 (400Hz = 2.5ms 주기)
void timer1_init() {
  // CTC 모드, 프리스케일러 8
  TCCR1A = 0;
  TCCR1B = (1 << WGM12) | (1 << CS11);

  // 비교값 설정 (2.5ms = 16MHz/8/400Hz - 1 = 4999)
  OCR1A = 4999; // 400Hz로 동작시키려면 4999가 맞음

  // 타이머1 비교일치 인터럽트 활성화
  TIMSK1 = (1 << OCIE1A);
}

// 더미 데이터 생성을 위한 변수
volatile uint16_t time_counter = 0;

// 타이머1 비교일치 인터럽트 서비스 루틴
ISR(TIMER1_COMPA_vect) {
  uint16_t raw0, raw1;
  uint8_t checksum;

  // === 더미 데이터 생성 ===
  // RAW0: OFFSET + 사인파 (진폭 100)
  raw0 = OFFSET + (uint16_t)(100.0 * sin(time_counter * TWO_PI / 400.0));
  // RAW1: OFFSET + 코사인파 (진폭 80)
  raw1 = OFFSET + (uint16_t)(80.0 * cos(time_counter * TWO_PI / 200.0));
  // =======================

  // 체크섬 계산
  checksum = ((uint8_t)(raw0 & 0xFF) +
              (uint8_t)(raw0 >> 8) +
              (uint8_t)(raw1 & 0xFF) +
              (uint8_t)(raw1 >> 8)) & 0xFF;

  // === 7바이트 패킷 전송 ===
  uart_put_byte(0xAA);            // 헤더1
  uart_put_byte(0x55);            // 헤더2
  uart_put_byte(raw0 & 0xFF);     // RAW0 하위 바이트
  uart_put_byte(raw0 >> 8);       // RAW0 상위 바이트
  uart_put_byte(raw1 & 0xFF);     // RAW1 하위 바이트
  uart_put_byte(raw1 >> 8);       // RAW1 상위 바이트
  uart_put_byte(checksum);        // 체크섬
  // =========================

  time_counter++;
}

void setup() {
  // 시리얼 통신 초기화
  uart_init();

  // 타이머1 초기화 (400Hz)
  timer1_init();

  // 전역 인터럽트 활성화
  sei();
}

void loop() {
  // 메인 루프는 비어있음
  // 모든 처리는 타이머 인터럽트에서 수행
}

int main(void) {
  setup();
  while (1) {
    loop();
  }
  return 0;
}