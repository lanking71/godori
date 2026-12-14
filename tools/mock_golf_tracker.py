"""가짜 golf_traker 엔진: 볼트래커와 같은 통신 규격(PROTOCOL.md v2.6)으로 결과를 보내요.

카메라·매트 없이 Godot 게임이 golf_traker 메시지를 잘 받는지 시험할 때 써요.
진짜 볼트래커(볼트래커.exe / run_ui.bat / run_sim.bat)와 같은 포트 9000 을 쓰니까
**둘을 동시에 켜지 마세요.** 파이썬 기본 기능만 써서 설치할 것이 없어요.

실행:  python tools/mock_golf_tracker.py
입력 예:
  1 3          → 1줄 3칸 카드 위에서 공이 멈춤 (줄 1~4, 칸 1~5)
  mm 2000 900  → 매트 (2000mm, 900mm) 에서 멈춤
  hole         → 홀컵에 들어감 (HOLE_IN)
  lost         → 매트 밖으로 나감 (LOST)
  cancel       → 자리만 고침 (TRACK CANCEL, 결과 없음)
  other 2 2    → 2줄 2칸으로 굴러갔는데, 끝에 매트의 다른 공이 잡힘 (궤적 끝과 stop 이 다른 공 자리)
  side 2 2     → 같은데, 다른 공이 멈춘 자리 바로 옆 15cm 에 있음
  q            → 끝내기

※ 위치는 모두 매트 mm 라서, Godot 에서 매트 좌표 맞추기(C 키)를 해도 그대로 맞아요.
"""

import json
import socket
import threading
import time

HOST = "127.0.0.1"
PORT = 9000

MAT_W_MM, MAT_H_MM = 4420, 1920
START_ZONE = {"x_mm": 375.2, "y_mm": 956.4, "radius_mm": 150.0}
HOLES = [{"id": 1, "x_mm": 4257.0, "y_mm": 996.0}]

# Godot 아마 난이도의 패 배치 (scripts/deck.gd 의 play_region + _fill_region 과 같은 계산, 매트 mm)
# 프로·투어는 패가 작고 간격이 달라서 줄/칸 입력이 조금 어긋날 수 있어요. 그때는 mm 입력을 쓰세요.
START_CLEARANCE_MM = 300
EDGE_MARGIN_RATIO = 0.05
RIGHT_MARGIN_RATIO = 0.03
HOLE_REACH_MM = 54 + 40
AMA_GAP_MM = (15, 32)  # settings 의 ama_gap_x_mm / ama_gap_y_mm
ROWS, COLUMNS = 4, 5


def play_region() -> tuple[float, float, float, float]:
    """패를 놓는 네모 (왼쪽, 위, 오른쪽, 아래) mm"""
    left = min(START_ZONE["x_mm"] + START_ZONE["radius_mm"], MAT_W_MM * 0.35) + START_CLEARANCE_MM
    right, top = MAT_W_MM * (1 - RIGHT_MARGIN_RATIO), MAT_H_MM * EDGE_MARGIN_RATIO
    bottom = MAT_H_MM * (1 - EDGE_MARGIN_RATIO)
    middle_right, rightmost = None, None
    for hole in HOLES:
        x, y = hole["x_mm"], hole["y_mm"]
        if x < left:
            continue
        rightmost = x if rightmost is None else max(rightmost, x)
        if y < MAT_H_MM * 0.3:
            top = max(top, y + HOLE_REACH_MM)
        elif y > MAT_H_MM * 0.7:
            bottom = min(bottom, y - HOLE_REACH_MM)
        elif x > MAT_W_MM * 0.6:
            middle_right = x - HOLE_REACH_MM if middle_right is None else min(middle_right, x - HOLE_REACH_MM)
    if middle_right is not None:
        right = min(right, middle_right)
    elif rightmost is not None and rightmost > MAT_W_MM * 0.6:
        right = min(right, rightmost - HOLE_REACH_MM)
    return left, top, right, bottom


clients: list[socket.socket] = []
lock = threading.Lock()


def card_center_mm(row: int, column: int) -> tuple[float, float]:
    """줄/칸 카드 가운데 위치를 매트 mm 로 계산해요."""
    left, top, right, bottom = play_region()
    aspect = 220 / 140  # 눕힌 패의 가로 / 세로
    width = min((right - left - (COLUMNS - 1) * AMA_GAP_MM[0]) / COLUMNS,
                (bottom - top - (ROWS - 1) * AMA_GAP_MM[1]) / ROWS * aspect)
    height = width / aspect
    pitch_x, pitch_y = width + AMA_GAP_MM[0], height + AMA_GAP_MM[1]
    center_x = right - ((COLUMNS - 1) * pitch_x + width) / 2
    center_y = (top + bottom) / 2
    return (center_x + (column - 1 - (COLUMNS - 1) / 2) * pitch_x,
            center_y + (row - 1 - (ROWS - 1) / 2) * pitch_y)


def now_ms() -> int:
    return int(time.time() * 1000)


def send(sock: socket.socket, message: dict) -> None:
    data = (json.dumps(message, ensure_ascii=False) + "\n").encode("utf-8")
    try:
        sock.sendall(data)
    except OSError:
        with lock:
            if sock in clients:
                clients.remove(sock)


def broadcast(message: dict) -> None:
    with lock:
        targets = list(clients)
    for sock in targets:
        send(sock, message)


def status(state: str, x=None, y=None, t=None) -> dict:
    return {"cmd": "STATUS", "state": state, "calibrated": True, "camera": "OK",
            "x": x, "y": y, "t": t, "ts": now_ms(), "frame": 0}


def accept_loop(server: socket.socket) -> None:
    while True:
        try:
            sock, addr = server.accept()
        except OSError:
            return
        with lock:
            clients.append(sock)
        print(f"\n  [접속] {addr[0]}:{addr[1]}")
        send(sock, {"cmd": "HELLO", "version": "2.6", "state": "READY", "calibrated": True,
                    "camera": "OK", "profile": "mock", "frame_w": 1920, "frame_h": 1080,
                    "holes": HOLES, "auto": True, "start_zone": START_ZONE,
                    "mat_w_mm": MAT_W_MM, "mat_h_mm": MAT_H_MM, "sim": True})
        send(sock, status("READY"))
        # 앱이 보내는 명령은 읽기만 하고 무시해요 (PING 만 대답)
        threading.Thread(target=read_loop, args=(sock,), daemon=True).start()


def read_loop(sock: socket.socket) -> None:
    buffer = b""
    while True:
        try:
            data = sock.recv(4096)
        except OSError:
            break
        if not data:
            break
        buffer += data
        while b"\n" in buffer:
            line, buffer = buffer.split(b"\n", 1)
            try:
                message = json.loads(line)
            except ValueError:
                continue
            print(f"\n  [앱 → 엔진] {message}")
            if message.get("cmd") == "PING":
                send(sock, {"cmd": "PONG"})
    with lock:
        if sock in clients:
            clients.remove(sock)
    print("\n  [접속 끊김]")


# "다른 공" 이 놓여 있는 자리 (매트 mm)
OTHER_BALL_MM = (1500.0, 300.0)


def putt(stop_mm, reason: str = "STOP", hole=None, other=None) -> None:
    """공 놓기 → 퍼팅 → 굴러감 → 결과 순서로 메시지를 보내요."""
    sx, sy = START_ZONE["x_mm"], START_ZONE["y_mm"]
    broadcast({"cmd": "INIT", "event": "AUTO", "x": sx, "y": sy})
    broadcast(status("ARMED", sx, sy))
    time.sleep(0.5)
    broadcast({"cmd": "TRACK", "event": "START", "ts": now_ms()})
    if reason == "CANCEL":
        time.sleep(0.3)
        broadcast({"cmd": "TRACK", "event": "CANCEL", "reason": "READDRESS"})
        broadcast(status("ARMED", sx, sy))
        return
    tx, ty = stop_mm if stop_mm else (MAT_W_MM + 200, sy)
    # 진짜 공처럼 살짝 휘어지는 길을 만들어요 (가운데에서 옆으로 150mm 볼록)
    steps = 45
    path = []
    dx, dy = tx - sx, ty - sy
    length = max(1.0, (dx * dx + dy * dy) ** 0.5)
    nx, ny = -dy / length, dx / length
    for i in range(1, steps + 1):
        k = 1 - (1 - i / steps) ** 2          # 처음엔 빠르고 끝에선 느려져요
        bend = 150 * 4 * k * (1 - k)
        x = sx + dx * k + nx * bend
        y = sy + dy * k + ny * bend
        inside = 0 <= x <= MAT_W_MM and 0 <= y <= MAT_H_MM
        broadcast(status("TRACKING", round(x, 1) if inside else None, round(y, 1) if inside else None,
                         round(i / 30, 3)))
        if inside:
            path.append([round(x, 1), round(y, 1), round(i / 30, 3)])
        if i == 4:
            broadcast({"cmd": "TRACK", "event": "LAUNCH", "speed": 1500.0, "angle": 0.0})
        time.sleep(1 / 30)
    if other:
        # 진짜 볼트래커처럼: 멈출 때 검출이 다른 공으로 옮겨 가서 STATUS·points·stop 이 모두 그 자리가 돼요
        for i in range(1, 31):
            broadcast(status("TRACKING", other[0], other[1], round((steps + i) / 30, 3)))
            if i >= 2:
                path.append([other[0], other[1], round((steps + i) / 30, 3)])
            time.sleep(1 / 30)
        tx, ty = other
    broadcast(status("FINISHED"))
    distance = (dx ** 2 + dy ** 2) ** 0.5
    broadcast({"cmd": "RESULT", "reason": reason, "hole": hole, "ts": now_ms(),
               "start": [sx, sy], "stop": [round(tx, 1), round(ty, 1)] if reason != "LOST" else None,
               "distance_mm": round(distance, 1), "duration": steps / 30, "avg_speed": None,
               "max_speed": None, "straightness": 1.0, "launch_speed": 1500.0, "launch_angle": 0.0,
               "fields": ["x", "y", "t"], "points": [[sx, sy, 0.0]] + path})


def main() -> None:
    server = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    server.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    server.bind((HOST, PORT))
    server.listen()
    threading.Thread(target=accept_loop, args=(server,), daemon=True).start()
    print(f"가짜 golf_traker 엔진: {HOST}:{PORT} 에서 기다려요. Godot 게임을 켜세요. (q = 끝)")
    while True:
        try:
            line = input("줄 칸 / mm x y / hole / lost / cancel > ").strip()
        except (EOFError, KeyboardInterrupt):
            break
        parts = line.split()
        try:
            if line in ("q", "quit", "exit"):
                break
            elif line == "hole":
                h = HOLES[0]
                putt((h["x_mm"], h["y_mm"]), "HOLE_IN", h["id"])
            elif line == "lost":
                putt(None, "LOST")
            elif line == "cancel":
                putt(None, "CANCEL")
            elif len(parts) == 3 and parts[0] == "other":
                putt(card_center_mm(int(parts[1]), int(parts[2])), other=OTHER_BALL_MM)
            elif len(parts) == 3 and parts[0] == "side":
                x, y = card_center_mm(int(parts[1]), int(parts[2]))
                putt((x, y), other=(x, y + 150))
            elif len(parts) == 3 and parts[0] == "mm":
                putt((float(parts[1]), float(parts[2])))
            elif len(parts) == 2:
                row, column = int(parts[0]), int(parts[1])
                if not (1 <= row <= ROWS and 1 <= column <= COLUMNS):
                    print(f"  줄은 1~{ROWS}, 칸은 1~{COLUMNS} 사이로 써 주세요")
                    continue
                putt(card_center_mm(row, column))
            elif line:
                print("  예: 1 3   또는   mm 2000 900   또는   hole / lost / cancel")
                continue
            else:
                continue
            print("  보냈어요")
        except ValueError:
            print("  숫자로 써 주세요")
    server.close()


if __name__ == "__main__":
    main()
