import time
import os
import matplotlib.pyplot as plt
import matplotlib.animation as animation
import pandas as pd
from serial_data_parser import SerialDataParser

# Plotly import for interactive graph
try:
    import plotly.graph_objects as go
except ImportError:
    go = None

def save_graph_and_csv(parser, csv_fn, png_fn, html_fn):
    # 데이터 가져오기
    data = parser.get_data()
    xs = data['timestamps']
    adc0 = data['adc0_values']
    adc1 = data['adc1_values']
    combined = data['combined_values']

    # CSV 저장
    df = pd.DataFrame({
        'time': xs,
        'adc0': adc0,
        'adc1': adc1,
        'combined_adc': combined
    })
    df.to_csv(csv_fn, index=False)
    print(f"Saved CSV: {csv_fn}")

    # 전체 그래프 저장 (PNG)
    plt.figure(figsize=(12, 5))
    plt.plot(xs, combined, 'g-', label="Combined ADC")
    plt.xlabel("Time (s)")
    plt.ylabel("ADC Value")
    plt.title("Full Combined ADC Data")
    plt.legend()
    plt.tight_layout()
    plt.savefig(png_fn)
    print(f"Saved PNG: {png_fn}")
    plt.close()

    # Plotly 인터랙티브 그래프 저장 (HTML)
    if go is not None:
        fig = go.Figure(data=go.Scatter(x=xs, y=combined, mode='lines', name='Measurement'))
        fig.update_layout(title="Interactive Full Graph", xaxis_title="Time (s)", yaxis_title="Value")
        try:
            fig.write_html(html_fn)
            print(f"Saved interactive HTML: {html_fn}")
        except Exception as e:
            print(f"Error writing HTML: {e}")
    else:
        print("Plotly 미설치: pip install plotly")

def live_plot(parser):
    fig, ax = plt.subplots()
    line, = ax.plot([], [], 'g-', label="Combined ADC")
    ax.set_xlabel("Time (s)")
    ax.set_ylabel("ADC Value")
    ax.set_title("Real-time Combined ADC Data")
    ax.legend()

    def update(frame):
        data = parser.get_data()
        xs = data['timestamps']
        ys = data['combined_values']
        if not xs:
            return line,
        # 최근 5초만 보여주기
        t_end = xs[-1]
        window_start = max(xs[0], t_end - 5)
        import bisect
        idx = bisect.bisect_left(xs, window_start)
        line.set_data(xs[idx:], ys[idx:])
        ax.set_xlim(window_start, t_end + 0.0025)
        ax.relim()
        ax.autoscale_view(scalex=False, scaley=True)
        return line,

    ani = animation.FuncAnimation(fig, update, interval=20, blit=False)
    plt.show()

def main():
    port = input("Serial port (e.g., COM4): ").strip() or 'COM4'
    parser = SerialDataParser(port=port, baudrate=19200, threshold0=26, threshold1=29)
    parser.start()

    print("실시간 그래프를 띄웁니다. 창을 닫거나 Ctrl+C로 종료하면 데이터가 저장됩니다.")
    try:
        live_plot(parser)
    except KeyboardInterrupt:
        print("\nStopping data collection and saving...")
    finally:
        parser.stop()
        # 파일명에 타임스탬프 추가
        timestamp = int(time.time())
        csv_fn = f"adc_data_{timestamp}.csv"
        png_fn = f"full_graph_{timestamp}.png"
        html_fn = f"interactive_graph_{timestamp}.html"
        save_graph_and_csv(parser, csv_fn, png_fn, html_fn)

if __name__ == '__main__':
    main() 