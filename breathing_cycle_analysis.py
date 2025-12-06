"""
호흡 사이클 도출 분석 - 코랩 노트북용 Python 스크립트

이 파일을 코랩에 업로드하고 각 섹션을 셀로 나누어 실행하세요.
"""

# ============================================================================
# 1. 라이브러리 임포트
# ============================================================================
import pandas as pd
import numpy as np
import matplotlib.pyplot as plt
from scipy import signal  # 선택적

# 한글 폰트 설정 (필요시)
plt.rcParams['font.family'] = 'DejaVu Sans'
plt.rcParams['axes.unicode_minus'] = False

# ============================================================================
# 2. CSV 데이터 로드
# ============================================================================
# 구글 드라이브 마운트
from google.colab import drive
drive.mount('/content/drive')

# 파일 읽기 (구글 드라이브 경로)
df = pd.read_csv('/content/drive/MyDrive/WS/압력신호(시간, 압력) 1회 호흡 사이클')

# 데이터 확인
print(f"데이터 크기: {len(df)} 행")
print(f"컬럼: {df.columns.tolist()}")
print(df.head())

# ============================================================================
# 3. 데이터 추출 및 스무딩
# ============================================================================
# 컬럼명: Time_s, Combined_adc
signal_data_raw = df['Combined_adc'].values
time_data = df['Time_s'].values

# 스무딩 적용 (적당한 수준 - 노이즈 제거)
from scipy import signal
window_length = 15  # 적당한 윈도우 크기 (너무 크지 않게)
polyorder = 3       # 다항식 차수
signal_data = signal.savgol_filter(signal_data_raw, window_length, polyorder)

print(f"원본 신호 범위: {signal_data_raw.min():.2f} ~ {signal_data_raw.max():.2f}")
print(f"스무딩 후 범위: {signal_data.min():.2f} ~ {signal_data.max():.2f}")

# ============================================================================
# 4. 호흡 사이클 포인트 감지 함수
# ============================================================================
def detect_red_points(signal, threshold=0.0):
    """빨간색 포인트 감지: 0에서 양수로 전환 (임계값 0으로 낮춤)"""
    red_points = []
    for i in range(1, len(signal)):
        if signal[i-1] <= 0 and signal[i] > threshold:
            red_points.append(i)
    return red_points

def detect_blue_points(signal):
    """파란색 포인트 감지: 양수 → 0 → 음수로 전환"""
    blue_points = []
    for i in range(1, len(signal)-1):
        if signal[i-1] > 0 and signal[i] <= 0 and signal[i+1] < 0:
            blue_points.append(i)
    return blue_points

def detect_orange_points(signal, threshold=0.0):
    """주황색 포인트 감지: 음수에서 0으로 복귀 (임계값 0 유지)"""
    orange_points = []
    for i in range(1, len(signal)):
        if signal[i-1] < 0 and signal[i] >= threshold:
            orange_points.append(i)
    return orange_points

# ============================================================================
# 5. 포인트 감지 실행
# ============================================================================
# 포인트 감지
red_points = detect_red_points(signal_data)
blue_points = detect_blue_points(signal_data)
orange_points = detect_orange_points(signal_data)

print(f"빨간색 포인트 개수: {len(red_points)}")
print(f"파란색 포인트 개수: {len(blue_points)}")
print(f"주황색 포인트 개수: {len(orange_points)}")

# 포인트별 신호 값 확인 (처음 5개만)
print("\n=== 포인트별 신호 값 확인 ===")
print("빨간색 포인트 (처음 5개):")
for i, idx in enumerate(red_points[:5]):
    prev_val = signal_data[idx-1] if idx > 0 else 0
    curr_val = signal_data[idx]
    print(f"  {i+1}. 시간: {time_data[idx]:.3f}s, 이전값: {prev_val:.2f}, 현재값: {curr_val:.2f}")

print("\n파란색 포인트 (처음 5개):")
for i, idx in enumerate(blue_points[:5]):
    prev_val = signal_data[idx-1] if idx > 0 else 0
    curr_val = signal_data[idx]
    next_val = signal_data[idx+1] if idx < len(signal_data)-1 else 0
    print(f"  {i+1}. 시간: {time_data[idx]:.3f}s, 이전값: {prev_val:.2f}, 현재값: {curr_val:.2f}, 다음값: {next_val:.2f}")

print("\n주황색 포인트 (처음 5개):")
for i, idx in enumerate(orange_points[:5]):
    prev_val = signal_data[idx-1] if idx > 0 else 0
    curr_val = signal_data[idx]
    print(f"  {i+1}. 시간: {time_data[idx]:.3f}s, 이전값: {prev_val:.2f}, 현재값: {curr_val:.2f}")

# ============================================================================
# 6. 사이클 매칭 로직
# ============================================================================
def match_cycles(red_points, blue_points, orange_points, time_data):
    """빨간색 → 파란색 → 주황색 순서로 사이클 매칭"""
    cycles = []
    
    red_idx = 0
    blue_idx = 0
    orange_idx = 0
    
    while red_idx < len(red_points) and blue_idx < len(blue_points) and orange_idx < len(orange_points):
        # 현재 빨간색 포인트 찾기
        red = red_points[red_idx]
        
        # 빨간색 이후의 파란색 찾기
        while blue_idx < len(blue_points) and blue_points[blue_idx] <= red:
            blue_idx += 1
        if blue_idx >= len(blue_points):
            break
        blue = blue_points[blue_idx]
        
        # 파란색 이후의 주황색 찾기
        while orange_idx < len(orange_points) and orange_points[orange_idx] <= blue:
            orange_idx += 1
        if orange_idx >= len(orange_points):
            break
        orange = orange_points[orange_idx]
        
        # 완전한 사이클 발견
        cycles.append({
            'red': red,
            'blue': blue,
            'orange': orange,
            'start_time': time_data[red],
            'end_time': time_data[orange],
            'duration': time_data[orange] - time_data[red]
        })
        
        red_idx += 1
        blue_idx += 1
        orange_idx += 1
    
    return cycles

# 사이클 매칭
cycles = match_cycles(red_points, blue_points, orange_points, time_data)
print(f"완전한 사이클 개수: {len(cycles)}")

# ============================================================================
# 7. 빨간색-파란색만 도출 (옵션)
# ============================================================================
def get_red_blue_pairs(red_points, blue_points, time_data):
    """빨간색-파란색 쌍만 추출 (호기 구간 분석용)"""
    pairs = []
    red_idx = 0
    blue_idx = 0
    
    while red_idx < len(red_points) and blue_idx < len(blue_points):
        red = red_points[red_idx]
        
        # 빨간색 이후의 첫 번째 파란색 찾기
        while blue_idx < len(blue_points) and blue_points[blue_idx] <= red:
            blue_idx += 1
        if blue_idx >= len(blue_points):
            break
        blue = blue_points[blue_idx]
        
        pairs.append({
            'red': red,
            'blue': blue,
            'start_time': time_data[red],
            'end_time': time_data[blue],
            'duration': time_data[blue] - time_data[red]
        })
        
        red_idx += 1
        blue_idx += 1
    
    return pairs

# 빨간색-파란색 쌍 추출
red_blue_pairs = get_red_blue_pairs(red_points, blue_points, time_data)
print(f"빨간색-파란색 쌍 개수: {len(red_blue_pairs)}")

# ============================================================================
# 8. 시각화
# ============================================================================
# 원본 vs 스무딩 비교 그래프
plt.figure(figsize=(15, 10))

plt.subplot(2, 1, 1)
plt.plot(time_data, signal_data_raw, 'gray', alpha=0.5, linewidth=0.8, label='Original Signal')
plt.plot(time_data, signal_data, 'teal', linewidth=1.5, label='Smoothed Signal')
plt.axhline(y=0, color='black', linestyle='--', linewidth=0.5, alpha=0.5)
plt.xlabel('Time (s)', fontsize=12)
plt.ylabel('ADC (counts, offset-applied)', fontsize=12)
plt.title('Original vs Smoothed Signal Comparison', fontsize=14, fontweight='bold')
plt.legend(loc='upper right', fontsize=10)
plt.grid(True, alpha=0.3, linestyle='--')
plt.ylim(-1000, 1000)

plt.subplot(2, 1, 2)
# 스무딩된 신호 플롯
plt.plot(time_data, signal_data, color='teal', linewidth=1.5, label='Combined', alpha=0.8)
plt.axhline(y=0, color='black', linestyle='--', linewidth=0.5, alpha=0.5)

# 포인트 마커
if red_points:
    plt.scatter(time_data[red_points], signal_data[red_points], 
                color='red', s=100, marker='o', label='Red (Exhale Start)', zorder=5, edgecolors='darkred', linewidths=1)
if blue_points:
    plt.scatter(time_data[blue_points], signal_data[blue_points], 
                color='blue', s=100, marker='s', label='Blue (Exhale End/Inhale Start)', zorder=5, edgecolors='darkblue', linewidths=1)
if orange_points:
    plt.scatter(time_data[orange_points], signal_data[orange_points], 
                color='orange', s=100, marker='^', label='Orange (Inhale End)', zorder=5, edgecolors='darkorange', linewidths=1)

# 사이클별 구간 색칠
for idx, cycle in enumerate(cycles):
    start_idx = cycle['red']
    end_idx = cycle['orange']
    label = 'Complete Cycle' if idx == 0 else ''
    plt.axvspan(time_data[start_idx], time_data[end_idx], 
                alpha=0.1, color='green', label=label)

# 원본 그래프와 동일한 축 설정
plt.xlabel('Time (s)', fontsize=12)
plt.ylabel('ADC (counts, offset-applied)', fontsize=12)
plt.title('Max - Group 1 (Detected Points)', fontsize=14, fontweight='bold')
plt.ylim(-1000, 1000)  # 원본과 동일한 Y축 범위
plt.xlim(time_data[0], time_data[-1])  # 전체 시간 범위
plt.legend(loc='upper right', fontsize=10)
plt.grid(True, alpha=0.3, linestyle='--')
plt.tight_layout()
plt.show()

# ============================================================================
# 9. 통계 정보 출력
# ============================================================================
if cycles:
    durations = [c['duration'] for c in cycles]
    
    print("=== 사이클 통계 ===")
    print(f"총 사이클 수: {len(cycles)}")
    print(f"평균 사이클 지속시간: {np.mean(durations):.3f} 초")
    print(f"최소 사이클 지속시간: {np.min(durations):.3f} 초")
    print(f"최대 사이클 지속시간: {np.max(durations):.3f} 초")
    print(f"표준편차: {np.std(durations):.3f} 초")
    
    # 호흡률 계산 (분당 호흡 수)
    total_time = time_data[-1] - time_data[0]
    breathing_rate = (len(cycles) / total_time) * 60
    print(f"\n호흡률: {breathing_rate:.2f} 회/분")
    
    # 사이클별 상세 정보
    print("\n=== 사이클별 상세 정보 ===")
    for i, cycle in enumerate(cycles[:10], 1):  # 처음 10개만 출력
        red_idx = cycle['red']
        blue_idx = cycle['blue']
        orange_idx = cycle['orange']
        print(f"사이클 {i}:")
        print(f"  빨간색: {cycle['start_time']:.3f}s (신호값: {signal_data[red_idx]:.2f})")
        print(f"  파란색: {time_data[blue_idx]:.3f}s (신호값: {signal_data[blue_idx]:.2f})")
        print(f"  주황색: {cycle['end_time']:.3f}s (신호값: {signal_data[orange_idx]:.2f})")
        print(f"  지속시간: {cycle['duration']:.3f}s")
        print()
else:
    print("완전한 사이클이 감지되지 않았습니다.")

# ============================================================================
# 10. 결과 CSV 저장 (선택적)
# ============================================================================
# 사이클 결과를 DataFrame으로 변환
if cycles:
    cycles_df = pd.DataFrame(cycles)
    
    # CSV 저장
    output_file = 'breathing_cycles_result.csv'
    cycles_df.to_csv(output_file, index=False)
    print(f"결과가 저장되었습니다: {output_file}")
    
    # 빨간색-파란색 쌍도 저장
    if red_blue_pairs:
        pairs_df = pd.DataFrame(red_blue_pairs)
        pairs_output_file = 'red_blue_pairs_result.csv'
        pairs_df.to_csv(pairs_output_file, index=False)
        print(f"빨간색-파란색 쌍 결과가 저장되었습니다: {pairs_output_file}")

