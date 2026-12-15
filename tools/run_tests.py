"""자동 테스트를 모두 돌려요. 하나라도 실패하면 실패(1)로 끝나요.

사용법 (프로젝트 폴더에서):  python tools/run_tests.py
Godot 위치를 못 찾으면 환경 변수 GODOT 에 콘솔용 exe 경로를 넣어 주세요.
"""
import glob
import os
import shutil
import subprocess
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
BAD = ("SCRIPT ERROR", "Parse Error")


def find_godot() -> str:
    """GODOT 환경 변수 → PATH → C:/D: 드라이브의 Godot 폴더 순서로 찾아요."""
    env = os.environ.get("GODOT", "")
    if env and os.path.isfile(env):
        return env
    for name in ("godot", "godot4"):
        found = shutil.which(name)
        if found:
            return found
    found = []
    for drive in ("C:/", "D:/"):
        for pattern in ("Godot*console.exe", "Godot*/*console.exe", "*/Godot*/*console.exe"):
            found += glob.glob(drive + pattern)
    return sorted(found)[-1] if found else ""


def run(godot: str, args: list, timeout: int) -> tuple:
    try:
        done = subprocess.run([godot, "--headless", "--path", ROOT] + args, capture_output=True,
                              timeout=timeout, encoding="utf-8", errors="replace")
    except subprocess.TimeoutExpired:
        return 1, "시간이 너무 오래 걸려요 (%d초)" % timeout
    return done.returncode, done.stdout + done.stderr


def main() -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(errors="replace")
    godot = find_godot()
    if not godot:
        print("Godot 를 못 찾았어요. 환경 변수 GODOT 에 Godot_..._console.exe 경로를 넣어 주세요.")
        return 1
    run(godot, ["--import"], 300)  # 새로 받은 저장소는 먼저 한 번 불러와야 해요
    tests = sorted(glob.glob(os.path.join(ROOT, "tests", "test_*.gd")))
    failed = []
    for path in tests:
        name = os.path.basename(path)
        code, output = run(godot, ["-s", "res://tests/" + name], 180)
        ok = code == 0 and not any(word in output for word in BAD)
        print("%s %s" % ("통과" if ok else "실패", name))
        if not ok:
            failed.append(name)
            print("\n".join("    " + line for line in output.strip().splitlines()[-15:]))
    print("\n테스트 %d개 중 %d개 실패" % (len(tests), len(failed)))
    return 1 if failed or not tests else 0


if __name__ == "__main__":
    sys.exit(main())
