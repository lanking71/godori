"""가짜 golf_traker: 공이 멈췄다는 UDP 쪽지를 Godot 게임에 보내요.

진짜 golf_traker 없이 게임이 쪽지를 잘 받는지 시험할 때 써요.
파이썬 기본 기능만 써서 따로 설치할 것이 없어요.

실행:  python tools/fake_tracker.py
입력 예:
  1 3        → 1줄 3칸 카드 가운데로 공을 보내요 (줄 1~4, 칸 1~5)
  @ 812 455  → 매트 화면 (812, 455) 픽셀 위치로 보내요
  빈 곳       → 카드가 없는 곳 (50, 50) 으로 보내요
  q          → 끝내기
"""

import json
import socket

HOST = "127.0.0.1"   # Godot 이 있는 컴퓨터 (같은 컴퓨터면 그대로)
PORT = 4242          # Godot TrackerReceiver 의 port 와 같아야 해요

# Godot 의 Deck 배치와 같은 숫자예요 (scenes/main.tscn, scripts/deck.gd)
DECK_CENTER = (960, 540)
CARD_SIZE = (140, 220)
GAP = (30, 20)
ROWS, COLUMNS = 4, 5


def card_center(row: int, column: int) -> tuple[int, int]:
    """줄(1부터)과 칸(1부터)으로 카드 가운데 픽셀 위치를 계산해요."""
    step_x = CARD_SIZE[0] + GAP[0]
    step_y = CARD_SIZE[1] + GAP[1]
    start_x = DECK_CENTER[0] - (COLUMNS - 1) * step_x / 2
    start_y = DECK_CENTER[1] - (ROWS - 1) * step_y / 2
    return round(start_x + (column - 1) * step_x), round(start_y + (row - 1) * step_y)


def send_ball_stop(sock: socket.socket, x: int, y: int) -> None:
    message = json.dumps({"type": "ball_stop", "x": x, "y": y})
    sock.sendto(message.encode("utf-8"), (HOST, PORT))
    print(f"  보냄 → {message}")


def main() -> None:
    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    print(f"가짜 golf_traker: {HOST}:{PORT} 로 쪽지를 보내요. (q = 끝)")
    while True:
        try:
            line = input("줄 칸 / @ x y / 빈 곳 > ").strip()
        except (EOFError, KeyboardInterrupt):
            break
        if line in ("q", "quit", "exit"):
            break
        parts = line.split()
        try:
            if line == "빈 곳":
                send_ball_stop(sock, 50, 50)
            elif len(parts) == 3 and parts[0] == "@":
                send_ball_stop(sock, int(parts[1]), int(parts[2]))
            elif len(parts) == 2:
                row, column = int(parts[0]), int(parts[1])
                if not (1 <= row <= ROWS and 1 <= column <= COLUMNS):
                    print(f"  줄은 1~{ROWS}, 칸은 1~{COLUMNS} 사이로 써 주세요")
                    continue
                send_ball_stop(sock, *card_center(row, column))
            else:
                print("  예: 1 3   또는   @ 812 455   또는   빈 곳")
        except ValueError:
            print("  숫자로 써 주세요")
    sock.close()


if __name__ == "__main__":
    main()
