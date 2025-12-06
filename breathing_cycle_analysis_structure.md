# 호흡 사이클 도출 분석 - 코랩 노트북 구조

## 파일 구조

```
breathing_cycle_analysis/
├── breathing_cycle_analysis.py          # 전체 코드 (Python 스크립트)
└── breathing_cycle_analysis_structure.md  # 이 파일 (구조 설명)
```

## 코랩 노트북 셀 구조

### 셀 1: 제목 및 설명 (Markdown)
```markdown
# 호흡 사이클 도출 분석

## 목표
CSV 데이터에서 호흡 사이클의 3가지 포인트를 도출
- 빨간색: 0에서 양수로 전환 (호기 시작)
- 파란색: 양수 → 0 → 음수로 전환 (호기 끝/흡기 시작)
- 주황색: 음수에서 0으로 복귀 (흡기 끝)
```

### 셀 2: 라이브러리 임포트 (Code)
```python
import pandas as pd
import numpy as np
import matplotlib.pyplot as plt
from scipy import signal  # 선택적

plt.rcParams['font.family'] = 'DejaVu Sans'
plt.rcParams['axes.unicode_minus'] = False
```

### 셀 3: CSV 데이터 로드 (Code)
```python
# 구글 드라이브 마운트
from google.colab import drive
drive.mount('/content/drive')

# 파일 읽기 (구글 드라이브 경로)
df = pd.read_csv('/content/drive/MyDrive/WS/압력신호(시간, 압력) 1회 호흡 사이클')

# 데이터 확인
print(f"데이터 크기: {len(df)} 행")
print(f"컬럼: {df.columns.tolist()}")
print(df.head())
```

### 셀 4: 데이터 추출 및 스무딩 (Code)
```python
# 컬럼명: Time_s, Combined_adc
signal_data_raw = df['Combined_adc'].values
time_data = df['Time_s'].values

# 스무딩 적용 (적당한 수준 - 노이즈 제거)
from scipy import signal
window_length = 15  # 적당한 윈도우 크기
polyorder = 3       # 다항식 차수
signal_data = signal.savgol_filter(signal_data_raw, window_length, polyorder)

print(f"원본 신호 범위: {signal_data_raw.min():.2f} ~ {signal_data_raw.max():.2f}")
print(f"스무딩 후 범위: {signal_data.min():.2f} ~ {signal_data.max():.2f}")
```

### 셀 5: 포인트 감지 함수 정의 (Code)
```python
def detect_red_points(signal, threshold=0.0):
    """빨간색: 0에서 양수로 (임계값 0)"""
    red_points = []
    for i in range(1, len(signal)):
        if signal[i-1] <= 0 and signal[i] > threshold:
            red_points.append(i)
    return red_points

def detect_blue_points(signal):
    """파란색: 양수 → 0 → 음수"""
    blue_points = []
    for i in range(1, len(signal)-1):
        if signal[i-1] > 0 and signal[i] <= 0 and signal[i+1] < 0:
            blue_points.append(i)
    return blue_points

def detect_orange_points(signal, threshold=0.0):
    """주황색: 음수에서 0으로 (임계값 0 유지)"""
    orange_points = []
    for i in range(1, len(signal)):
        if signal[i-1] < 0 and signal[i] >= threshold:
            orange_points.append(i)
    return orange_points
```

### 셀 6: 포인트 감지 실행 (Code)
```python
red_points = detect_red_points(signal_data)
blue_points = detect_blue_points(signal_data)
orange_points = detect_orange_points(signal_data)

print(f"빨간색: {len(red_points)}, 파란색: {len(blue_points)}, 주황색: {len(orange_points)}")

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
```

### 셀 7: 사이클 매칭 함수 (Code)
```python
def match_cycles(red_points, blue_points, orange_points, time_data):
    cycles = []
    red_idx = blue_idx = orange_idx = 0
    
    while (red_idx < len(red_points) and 
           blue_idx < len(blue_points) and 
           orange_idx < len(orange_points)):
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

cycles = match_cycles(red_points, blue_points, orange_points, time_data)
print(f"완전한 사이클 개수: {len(cycles)}")
```

### 셀 8: 빨간색-파란색만 도출 (Code, 선택적)
```python
def get_red_blue_pairs(red_points, blue_points, time_data):
    pairs = []
    red_idx = blue_idx = 0
    
    while red_idx < len(red_points) and blue_idx < len(blue_points):
        red = red_points[red_idx]
        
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

red_blue_pairs = get_red_blue_pairs(red_points, blue_points, time_data)
print(f"빨간색-파란색 쌍 개수: {len(red_blue_pairs)}")
```

### 셀 9: 시각화 (Code)
```python
# 원본 vs 스무딩 비교 그래프
plt.figure(figsize=(15, 10))

# 위쪽: 원본 vs 스무딩 비교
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

# 아래쪽: 포인트 감지 결과
plt.subplot(2, 1, 2)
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

# 사이클 구간 색칠
for idx, cycle in enumerate(cycles):
    label = 'Complete Cycle' if idx == 0 else ''
    plt.axvspan(time_data[cycle['red']], time_data[cycle['orange']], 
                alpha=0.1, color='green', label=label)

plt.xlabel('Time (s)', fontsize=12)
plt.ylabel('ADC (counts, offset-applied)', fontsize=12)
plt.title('Max - Group 1 (Detected Points)', fontsize=14, fontweight='bold')
plt.ylim(-1000, 1000)
plt.xlim(time_data[0], time_data[-1])
plt.legend(loc='upper right', fontsize=10)
plt.grid(True, alpha=0.3, linestyle='--')
plt.tight_layout()
plt.show()
```

### 셀 10: 통계 정보 (Code)
```python
if cycles:
    durations = [c['duration'] for c in cycles]
    
    print("=== 사이클 통계 ===")
    print(f"총 사이클 수: {len(cycles)}")
    print(f"평균 지속시간: {np.mean(durations):.3f} 초")
    print(f"최소/최대: {np.min(durations):.3f} / {np.max(durations):.3f} 초")
    
    total_time = time_data[-1] - time_data[0]
    breathing_rate = (len(cycles) / total_time) * 60
    print(f"호흡률: {breathing_rate:.2f} 회/분")
    
    # 사이클별 상세 정보 (포인트별 신호값 포함)
    print("\n=== 사이클별 상세 정보 (처음 5개) ===")
    for i, cycle in enumerate(cycles[:5], 1):
        red_idx = cycle['red']
        blue_idx = cycle['blue']
        orange_idx = cycle['orange']
        print(f"사이클 {i}:")
        print(f"  빨간색: {cycle['start_time']:.3f}s (신호값: {signal_data[red_idx]:.2f})")
        print(f"  파란색: {time_data[blue_idx]:.3f}s (신호값: {signal_data[blue_idx]:.2f})")
        print(f"  주황색: {cycle['end_time']:.3f}s (신호값: {signal_data[orange_idx]:.2f})")
        print(f"  지속시간: {cycle['duration']:.3f}s")
        print()
```

### 셀 11: 결과 저장 (Code, 선택적)
```python
if cycles:
    cycles_df = pd.DataFrame(cycles)
    cycles_df.to_csv('breathing_cycles_result.csv', index=False)
    print("결과 저장 완료: breathing_cycles_result.csv")
    
    if red_blue_pairs:
        pairs_df = pd.DataFrame(red_blue_pairs)
        pairs_df.to_csv('red_blue_pairs_result.csv', index=False)
        print("빨간색-파란색 쌍 저장 완료: red_blue_pairs_result.csv")
```

## 사용 방법

1. 코랩에서 새 노트북 생성
2. `breathing_cycle_analysis.py` 파일을 업로드하거나
3. 위의 셀 구조를 따라 하나씩 복사하여 실행
4. CSV 파일 업로드 후 실행

## 출력 파일

- `breathing_cycles_result.csv`: 완전한 사이클 정보
- `red_blue_pairs_result.csv`: 빨간색-파란색 쌍 정보 (호기 구간)

