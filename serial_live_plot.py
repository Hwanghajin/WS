import time
import matplotlib.pyplot as plt
import matplotlib.animation as animation
from serial_data_parser import SerialDataParser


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
    try:
        live_plot(parser)
    except KeyboardInterrupt:
        print("\nStopping data collection...")
    finally:
        parser.stop()

if __name__ == '__main__':
    main() 