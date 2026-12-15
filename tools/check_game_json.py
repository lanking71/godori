"""게임 폴더(예: D:/bowling_release)가 런처에서 잘 보일지 검사해요.
런처의 scripts/game_info.gd 와 같은 규칙이에요. 게임 저장소(하네스)에 그대로 복사해서 써요.

사용법:
    python tools/check_game_json.py D:/bowling_release
    python tools/check_game_json.py D:/bowling_release --strict   # 경고도 실패로 (export 때)

끝 코드: 0 = 통과, 1 = 오류가 있음 (런처에서 안 보여요), --strict 면 경고도 1
파이썬 기본 기능만 써요 (설치할 것 없음).
"""
import json
import re
import struct
import sys
from pathlib import Path

REQUIRED = ("id", "name", "exe", "category", "players")
COVER_SIZE = (600, 800)
PREVIEW_SIZE = (1920, 1080)


def png_size(path: Path):
    """png 가로·세로. png 가 아니면 None."""
    with open(path, "rb") as f:
        head = f.read(24)
    if len(head) < 24 or head[:8] != b"\x89PNG\r\n\x1a\n":
        return None
    return struct.unpack(">II", head[16:24])


def check(folder: str) -> tuple:
    """(오류 목록, 경고 목록)"""
    errors, warnings = [], []
    root = Path(folder)
    path = root / "game.json"
    if not path.is_file():
        return [f"game.json 이 없어요: {path}"], warnings
    try:
        data = json.loads(path.read_text(encoding="utf-8-sig"))
    except json.JSONDecodeError as e:
        return [f"game.json 이 깨졌어요: {e}"], warnings
    if not isinstance(data, dict):
        return ["game.json 은 { } 모양이어야 해요"], warnings

    for key in REQUIRED:
        if key not in data or data[key] in ("", [], None):
            errors.append(f"'{key}' 칸이 없어요")
    gid = str(data.get("id", ""))
    if gid and not re.fullmatch(r"[a-z0-9_]+", gid):
        errors.append("id 는 영어 소문자·숫자·_ 만 써요 (기록과 인기 순위가 이 이름으로 세어져요)")
    exe = str(data.get("exe", ""))
    if exe:
        if "/" in exe or "\\" in exe or ".." in exe:
            errors.append("exe 는 같은 폴더 안 파일 이름만 쓸 수 있어요")
        elif not (root / exe).is_file():
            errors.append(f"exe 파일이 없어요: {exe}")
    if not isinstance(data.get("category", []), list):
        errors.append("category 는 목록이에요 (예: [\"sports\"])")
    players = data.get("players")
    if players is not None:
        ok = (isinstance(players, list) and len(players) == 2
              and all(isinstance(n, int) and not isinstance(n, bool) for n in players))
        if not ok:
            errors.append("players 는 [최소, 최대] 정수 두 개예요")
        elif players[0] < 1 or players[1] < players[0]:
            errors.append("players 숫자가 이상해요 (1 이상, 최소 ≤ 최대)")

    # 경고: 없어도 런처에서 보이지만 있어야 좋은 것
    if not re.fullmatch(r"\d+\.\d+\.\d+", str(data.get("version", ""))):
        warnings.append("version 이 없거나 모양이 틀려요 (예: 1.0.0)")
    if not re.fullmatch(r"\d{4}-\d{2}-\d{2}", str(data.get("added", ""))):
        warnings.append("added 가 없어요 (예: 2026-12-15) — 'NEW' 딱지에 써요")
    for key, want in (("cover", COVER_SIZE), ("preview", PREVIEW_SIZE)):
        name = data.get(key)
        if not name:
            warnings.append(f"{key} 칸이 없어요 ({'카드' if key == 'cover' else '큰 모니터 소개'} 그림이 기본 모양으로 나와요)")
            continue
        file = root / str(name)
        if not file.is_file():
            warnings.append(f"{key} 파일이 없어요: {name}")
            continue
        size = png_size(file)
        if size is None:
            warnings.append(f"{name} 은 png 가 아니에요")
        elif size != want:
            warnings.append(f"{name} 크기가 {size[0]}×{size[1]} 이에요 ({want[0]}×{want[1]} 이 좋아요)")
    if not (root / "voice_start.mp3").is_file():
        warnings.append("voice_start.mp3 가 없어요 (게임 시작 목소리. 없으면 런처 기본 목소리)")
    return errors, warnings


def main() -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(errors="replace")
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if not args:
        print(__doc__)
        return 1
    errors, warnings = check(args[0])
    for e in errors:
        print("오류:", e)
    for w in warnings:
        print("경고:", w)
    if not errors and not warnings:
        print("통과: 런처에서 잘 보여요")
    elif not errors:
        print("통과 (경고 %d개)" % len(warnings))
    if errors:
        return 1
    return 1 if warnings and "--strict" in sys.argv else 0


if __name__ == "__main__":
    sys.exit(main())
