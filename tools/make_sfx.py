"""ElevenLabs 효과음(Sound Effects)으로 진짜 같은 게임 효과음을 만들고, 고르고, 소리 크기를 맞추는 도우미예요.

흐름
  1. python tools/make_sfx.py            tools/sfx_list.csv 의 소리마다 후보 3개를 만들어요 (flip_a, flip_b, flip_c)
  2. python tools/make_sfx.py --listen flip   후보를 차례로 들려 줘요   (또는 --html 로 웹 페이지에서 듣기)
  3. python tools/make_sfx.py --pick flip b   마음에 드는 후보를 게임 소리로 골라요 → assets/sounds/flip.mp3
  4. python tools/make_sfx.py --balance       고른 효과음과 AI 음성 멘트의 소리 크기를 맞춰요 (sfx_gain.json)
  5. Godot 에서 게임을 켜면 고른 소리를 써요. 안 고른 소리는 예전 소리(wav)를 그대로 써요.

옵션
  --only flip,miss   이 소리들만 만들기        --count 3   후보 개수 (기본 3, 최대 6)
  --force            이미 있어도 모두 다시 만들기 (크레딧을 써요!)
  --dry-run          키 없이 연습: 짧은 삐 소리로 만들어요 (크레딧 안 써요. 고를 수는 없어요)
  --list             소리 목록과 후보, 고른 상태 보기
  --html             후보를 웹 페이지(assets/sounds/candidates/preview.html)로 열어서 듣기
  --listen [이름]     후보를 차례로 재생 (Windows). 이름을 안 쓰면 전부
  --pick 이름 글자    후보를 게임 소리로 고르기  (예: --pick flip b)
  --unpick 이름       고른 소리를 취소하고 예전 소리로 돌아가기

API 키는 프로젝트 폴더의 .env 한 줄로만 읽어요:  ELEVENLABS_API_KEY=여기에_키   (화면에 찍지 않아요)
"""
import argparse
import html
import json
import math
import os
import shutil
import struct
import subprocess
import sys
import time
import urllib.request
import wave

import make_voices as mv  # 같은 폴더의 음성 도구: 키 읽기, 서버 부르기를 같이 써요

ROOT = mv.ROOT
SOUND_DIR = os.path.join(ROOT, "assets", "sounds")
CAND_DIR = os.path.join(SOUND_DIR, "candidates")
CAND_MANIFEST = os.path.join(CAND_DIR, "manifest.json")
VOICE_DIR = os.path.join(ROOT, "assets", "voices")
GAIN_JSON = os.path.join(SOUND_DIR, "sfx_gain.json")
LIST_CSV = os.path.join(mv.TOOLS, "sfx_list.csv")

API = "https://api.elevenlabs.io/v1/sound-generation"
OUTPUT_FORMAT = "mp3_44100_128"
LETTERS = "abcdef"
# 후보마다 "설명을 얼마나 따를지" 를 조금씩 달리해서 서로 다른 소리가 나오게 해요 (0 ~ 1)
INFLUENCE = [0.3, 0.5, 0.7, 0.4, 0.6, 0.8]
MIN_SECONDS, MAX_SECONDS = 0.5, 30.0

# 소리 크기 맞추기 (--balance): 음성 멘트를 기준으로 효과음을 조금 더 작게
TARGET_VOICE_DB = -20.0   # 음성 멘트가 말하는 동안의 평균 크기 (dBFS)
SFX_OFFSET_DB = -3.0      # 효과음은 음성보다 이만큼 작게 (음성이 또렷하게 들리도록)
PEAK_LIMIT_DB = -1.0      # 가장 큰 순간이 이보다 커지면 안 돼요 (소리 찢어짐 방지)


# ---------------------------------------------------------------- 읽기 / 목록

def load_list():
    """sfx_list.csv → [{name, prompt, seconds}]"""
    items = []
    seen = set()
    for no, cells in mv.read_csv_rows(LIST_CSV):
        if len(cells) < 3 or not cells[0] or not cells[1]:
            raise mv.VoiceError("sfx_list.csv %d번째 줄: 칸이 모자라요 (이름, 설명, 길이)" % no)
        name = cells[0]
        if name in seen:
            raise mv.VoiceError("sfx_list.csv %d번째 줄: 이름이 겹쳐요 '%s'" % (no, name))
        seen.add(name)
        try:
            seconds = float(cells[2])
        except ValueError:
            raise mv.VoiceError("sfx_list.csv %d번째 줄: 길이는 숫자여야 해요 '%s'" % (no, cells[2]))
        if not MIN_SECONDS <= seconds <= MAX_SECONDS:
            raise mv.VoiceError("sfx_list.csv %d번째 줄: 길이는 %.1f ~ %.0f초 사이여야 해요" % (no, MIN_SECONDS, MAX_SECONDS))
        items.append({"name": name, "prompt": cells[1], "seconds": seconds})
    return items


def load_manifest():
    """후보 목록: {"items": [...], "picked": {이름: 글자}}"""
    try:
        with open(CAND_MANIFEST, encoding="utf-8") as f:
            data = json.load(f)
    except (OSError, ValueError):
        data = {}
    data.setdefault("items", [])
    data.setdefault("picked", {})
    return data


def save_manifest(data):
    os.makedirs(CAND_DIR, exist_ok=True)
    data["version"] = 1
    with open(CAND_MANIFEST, "w", encoding="utf-8", newline="\n") as f:
        json.dump(data, f, ensure_ascii=False, indent=1)
        f.write("\n")
    # Godot 이 후보 폴더를 불러오지 않게 해요 (후보는 게임에 안 들어가고, 고른 것만 들어가요)
    gdignore = os.path.join(CAND_DIR, ".gdignore")
    if not os.path.exists(gdignore):
        open(gdignore, "w").close()


def find_item(data, name, letter):
    for it in data["items"]:
        if it["name"] == name and it["letter"] == letter:
            return it
    return None


def candidate_path(it):
    return os.path.join(CAND_DIR, it["file"])


def chosen_path(name):
    """게임이 지금 쓰는 소리 파일 (고른 mp3 → 없으면 예전 wav)"""
    for ext in ("mp3", "ogg", "wav"):
        p = os.path.join(SOUND_DIR, "%s.%s" % (name, ext))
        if os.path.exists(p):
            return p
    return ""


# ---------------------------------------------------------------- ElevenLabs 부르기

def generate(key, prompt, seconds, influence):
    payload = json.dumps({"text": prompt, "duration_seconds": seconds,
                          "prompt_influence": influence}).encode("utf-8")
    req = urllib.request.Request("%s?output_format=%s" % (API, OUTPUT_FORMAT), data=payload, method="POST",
                                 headers={"xi-api-key": key, "Content-Type": "application/json",
                                          "Accept": "audio/mpeg"})
    return mv.api_request(req, key, "효과음 만들기")


def make_dry_wav(path, name, index, seconds):
    """연습용 가짜 소리: 이름마다, 후보마다 높이가 다른 짧은 '삐'"""
    rate = 22050
    freq = 300 + (sum(ord(c) for c in name) % 9) * 60 + index * 90
    n = int(rate * min(seconds, 1.5))
    frames = bytearray()
    for i in range(n):
        t = i / rate
        fade = min(1.0, t / 0.01, (n / rate - t) / 0.08)
        frames += struct.pack("<h", int(math.sin(2 * math.pi * freq * t) * 0.3 * max(fade, 0.0) * 32767))
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(bytes(frames))


# ---------------------------------------------------------------- 만들기

def run_generate(args, items):
    wanted = items
    if args.only:
        names = [n.strip() for n in args.only.split(",") if n.strip()]
        unknown = [n for n in names if n not in {it["name"] for it in items}]
        if unknown:
            print("sfx_list.csv 에 없는 이름이에요: %s\n  쓸 수 있는 이름: %s" % (", ".join(unknown), " ".join(it["name"] for it in items)))
            return 1
        wanted = [it for it in items if it["name"] in names]
    count = max(1, min(args.count, len(LETTERS)))
    data = load_manifest()
    ext = "wav" if args.dry_run else "mp3"

    # 먼저 새로 만들 것을 세어 보여 줘요
    todo = []
    for it in wanted:
        for i in range(count):
            letter = LETTERS[i]
            old = find_item(data, it["name"], letter)
            same = (old is not None and old.get("prompt") == it["prompt"] and abs(old.get("seconds", 0) - it["seconds"]) < 1e-6
                    and bool(old.get("dry", False)) == args.dry_run
                    and os.path.exists(candidate_path(old)))
            if not same or args.force:
                todo.append((it, i, letter))
    skipped = len(wanted) * count - len(todo)
    total_seconds = sum(it["seconds"] for it, _, _ in todo)
    print("새로 만들 소리 %d개 (합계 약 %.0f초), 이미 있어서 건너뛸 것 %d개" % (len(todo), total_seconds, skipped))
    if not args.dry_run and todo:
        print("(ElevenLabs 크레딧은 만든 소리 길이만큼 들어요)")

    os.makedirs(CAND_DIR, exist_ok=True)
    done = failed = 0
    stop = False
    for n, (it, i, letter) in enumerate(todo, 1):
        file_name = "%s_%s.%s" % (it["name"], letter, ext)
        path = os.path.join(CAND_DIR, file_name)
        influence = INFLUENCE[i]
        try:
            if args.dry_run:
                make_dry_wav(path, it["name"], i, it["seconds"])
            else:
                with open(path, "wb") as f:
                    f.write(generate(args.key, it["prompt"], it["seconds"], influence))
                time.sleep(0.2)
            other = os.path.join(CAND_DIR, "%s_%s.%s" % (it["name"], letter, "mp3" if args.dry_run else "wav"))
            if os.path.exists(other):
                os.remove(other)  # 연습용 wav ↔ 진짜 mp3 가 같이 남지 않게
            data["items"] = [x for x in data["items"] if not (x["name"] == it["name"] and x["letter"] == letter)]
            data["items"].append({"name": it["name"], "letter": letter, "file": file_name, "prompt": it["prompt"],
                                  "seconds": it["seconds"], "influence": influence, "dry": args.dry_run})
            done += 1
            print("[%d/%d] 만들었어요: %s" % (n, len(todo), file_name))
        except mv.VoiceError as err:
            failed += 1
            print("[%d/%d] 실패: %s\n    %s" % (n, len(todo), file_name, err))
            if any(code in str(err) for code in ("코드 401", "코드 402")):
                stop = True
        save_manifest(data)  # 하나 만들 때마다 저장해서, 중간에 멈춰도 이어서 할 수 있어요
        if stop:
            break
    order = [it["name"] for it in items]
    data["items"].sort(key=lambda x: (order.index(x["name"]) if x["name"] in order else 99, x["letter"]))
    save_manifest(data)
    print("\n끝! 새로 만든 것 %d개, 건너뛴 것 %d개, 실패 %d개" % (done, skipped, failed))
    if args.dry_run:
        print("연습용 가짜 소리(삐)예요. 진짜 소리는 키를 넣고 python tools/make_sfx.py 를 돌리세요. (연습용은 --pick 으로 고를 수 없어요)")
    else:
        print("다음: python tools/make_sfx.py --listen   (들어 보기)  →  --pick 이름 글자  (고르기)  →  --balance  (크기 맞추기)")
    if stop:
        print("키나 크레딧 문제로 중간에 멈췄어요. 고친 뒤 다시 돌리면 이어서 만들어요.")
    return 1 if failed else 0


# ---------------------------------------------------------------- 목록 / 듣기 / 고르기

def run_list(items):
    data = load_manifest()
    print("%-12s %-8s %-18s %s" % ("이름", "후보", "게임이 쓰는 소리", "설명"))
    for it in items:
        letters = "".join(sorted(x["letter"] for x in data["items"] if x["name"] == it["name"]))
        dry = any(x.get("dry") for x in data["items"] if x["name"] == it["name"])
        chosen = chosen_path(it["name"])
        picked = data["picked"].get(it["name"])
        if chosen.endswith(".mp3"):
            status = "새 소리 (후보 %s)" % picked if picked else "새 소리"
        elif chosen:
            status = "예전 소리 (wav)"
        else:
            status = "(없음)"
        print("%-12s %-8s %-18s %s" % (it["name"], (letters or "-") + (" (연습용)" if dry else ""), status, it["prompt"][:60]))
    print("\n들어 보기: --listen 이름   고르기: --pick 이름 글자   웹 페이지로 듣기: --html")
    return 0


def run_listen(items, name):
    data = load_manifest()
    names = [name] if name else [it["name"] for it in items]
    if name and name not in {it["name"] for it in items}:
        print("모르는 이름이에요:", name)
        return 1
    if sys.platform != "win32":
        print("이 컴퓨터에서는 --html 로 웹 페이지에서 들어 주세요.")
        return 1
    played = 0
    for n in names:
        cands = [x for x in data["items"] if x["name"] == n and os.path.exists(candidate_path(x))]
        if not cands:
            print("%s: 후보가 아직 없어요 (python tools/make_sfx.py --only %s)" % (n, n))
            continue
        for x in sorted(cands, key=lambda c: c["letter"]):
            print("▶ %s  (%s)" % (x["file"], x["prompt"][:50]))
            play_file(candidate_path(x), x["seconds"] + 0.8)
            played += 1
    if played:
        print("\n마음에 드는 걸 고르세요:  python tools/make_sfx.py --pick 이름 글자   (예: --pick flip b)")
    return 0


def play_file(path, wait_seconds):
    """Windows 기본 미디어 플레이어 기능으로 소리를 틀고, 끝날 때까지 기다려요."""
    quoted = path.replace("'", "''")
    script = ("Add-Type -AssemblyName presentationCore;"
              "$p = New-Object System.Windows.Media.MediaPlayer;"
              "$p.Open([uri]'%s'); $p.Play(); Start-Sleep -Milliseconds %d; $p.Close()" % (quoted, int(wait_seconds * 1000)))
    subprocess.run(["powershell", "-NoProfile", "-NonInteractive", "-Command", script], check=False)


def run_html(items):
    data = load_manifest()
    rows = []
    for it in items:
        cands = sorted((x for x in data["items"] if x["name"] == it["name"]), key=lambda c: c["letter"])
        players = []
        for x in cands:
            players.append('<div class="c"><b>%s</b><audio controls preload="none" src="%s"></audio>'
                           '<code>--pick %s %s</code></div>' % (html.escape(x["letter"].upper()), html.escape(x["file"]), it["name"], x["letter"]))
        old = os.path.join(SOUND_DIR, it["name"] + ".wav")
        if os.path.exists(old):
            players.append('<div class="c old"><b>예전</b><audio controls preload="none" src="../%s.wav"></audio><code>(지금 쓰는 예전 소리)</code></div>' % it["name"])
        new = os.path.join(SOUND_DIR, it["name"] + ".mp3")
        if os.path.exists(new):
            players.append('<div class="c now"><b>고른 소리</b><audio controls preload="none" src="../%s.mp3"></audio></div>' % it["name"])
        rows.append('<section><h2>%s <small>%.1f초</small></h2><p>%s</p>%s</section>' % (
            html.escape(it["name"]), it["seconds"], html.escape(it["prompt"]), "".join(players) or "<p>후보가 아직 없어요.</p>"))
    page = ("<!doctype html><html lang='ko'><meta charset='utf-8'><title>효과음 후보 듣기</title>"
            "<style>body{font-family:'Malgun Gothic',sans-serif;background:#143a24;color:#fff;max-width:900px;margin:20px auto;padding:0 16px}"
            "section{background:#0d2a1a;border-radius:10px;padding:10px 16px;margin:12px 0}h2{margin:4px 0;color:#ffd96b}small{color:#9c9}"
            "p{margin:2px 0 8px;color:#bdb}.c{display:flex;align-items:center;gap:12px;margin:6px 0}.c b{width:70px}"
            "code{background:#000;padding:3px 8px;border-radius:5px;color:#9f9}.old{opacity:.75}.now b{color:#ffd96b}</style>"
            "<h1>효과음 후보 듣기</h1><p>마음에 드는 후보의 아래 명령을 프로젝트 폴더에서 실행하세요: "
            "<code>python tools/make_sfx.py --pick 이름 글자</code></p>%s</html>" % "".join(rows))
    os.makedirs(CAND_DIR, exist_ok=True)
    path = os.path.join(CAND_DIR, "preview.html")
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(page)
    print("웹 페이지를 만들었어요:", os.path.relpath(path, ROOT))
    try:
        import webbrowser
        webbrowser.open("file:///" + path.replace("\\", "/"))
    except Exception:
        pass
    return 0


def run_pick(items, name, letter):
    if name not in {it["name"] for it in items}:
        print("모르는 이름이에요:", name)
        return 1
    data = load_manifest()
    it = find_item(data, name, letter.lower())
    if it is None or not os.path.exists(candidate_path(it)):
        print("그 후보가 없어요: %s_%s  (python tools/make_sfx.py --list 로 확인해요)" % (name, letter))
        return 1
    if it.get("dry"):
        print("연습용 가짜 소리(삐)는 고를 수 없어요. 키를 넣고 진짜 소리를 만든 뒤에 골라 주세요.")
        return 1
    dest = os.path.join(SOUND_DIR, name + ".mp3")
    shutil.copyfile(candidate_path(it), dest)
    data["picked"][name] = it["letter"]
    save_manifest(data)
    print("골랐어요: %s_%s → %s" % (name, it["letter"], os.path.relpath(dest, ROOT)))
    print("(예전 %s.wav 는 그대로 남겨 뒀어요. 새 소리가 우선이에요)" % name)
    print("다음: python tools/make_sfx.py --balance  (소리 크기 맞추기), Godot 에서 한 번 열어 새 파일을 불러와요")
    return 0


def run_unpick(name):
    dest = os.path.join(SOUND_DIR, name + ".mp3")
    data = load_manifest()
    if os.path.exists(dest):
        os.remove(dest)
        for extra in (dest + ".import",):
            if os.path.exists(extra):
                os.remove(extra)
        data["picked"].pop(name, None)
        save_manifest(data)
        print("%s 를 예전 소리로 되돌렸어요." % name)
    else:
        print("%s 는 고른 새 소리가 없어요 (이미 예전 소리를 써요)." % name)
    return 0


# ---------------------------------------------------------------- 소리 크기 맞추기

try:
    import warnings
    with warnings.catch_warnings():
        warnings.simplefilter("ignore")  # "audioop 은 곧 없어져요" 경고는 숨겨요
        import audioop  # 파이썬 3.12 까지 들어 있어요. 없으면 느리지만 직접 계산해요
except ImportError:  # pragma: no cover
    audioop = None


def _rms16(chunk):
    if audioop:
        return audioop.rms(chunk, 2)
    n = len(chunk) // 2
    if n == 0:
        return 0
    vals = struct.unpack("<%dh" % n, chunk[:n * 2])
    return math.sqrt(sum(v * v for v in vals) / n)


def _peak16(pcm):
    if audioop:
        return audioop.max(pcm, 2)
    n = len(pcm) // 2
    return max((abs(v) for v in struct.unpack("<%dh" % n, pcm[:n * 2])), default=0)


def read_pcm(path):
    """소리 파일 → (16비트 모노 PCM bytes, 초당 샘플 수). mp3 는 miniaudio 가 필요해요."""
    if path.lower().endswith(".wav"):
        with wave.open(path, "rb") as w:
            raw = w.readframes(w.getnframes())
            channels, width, rate = w.getnchannels(), w.getsampwidth(), w.getframerate()
        if width != 2:
            raise mv.VoiceError("16비트 wav 만 읽을 수 있어요: " + os.path.basename(path))
        if channels > 1:
            if not audioop:
                raise mv.VoiceError("스테레오 wav 를 읽으려면 파이썬 3.12 이하가 필요해요")
            raw = audioop.tomono(raw, 2, 0.5, 0.5)
        return raw, rate
    try:
        import miniaudio
    except ImportError:
        raise mv.VoiceError("mp3 소리 크기를 재려면 먼저 'pip install miniaudio' 를 해 주세요")
    # 폴더 이름에 한글이 있어도 읽히도록, 파일은 파이썬이 읽어서 바이트로 넘겨요
    with open(path, "rb") as f:
        data = f.read()
    try:
        decoded = miniaudio.decode(data, output_format=miniaudio.SampleFormat.SIGNED16, nchannels=1, sample_rate=22050)
    except Exception:
        raise mv.VoiceError("소리 파일을 읽지 못했어요: " + os.path.basename(path))
    return decoded.samples.tobytes(), 22050


def measure(path):
    """말하는(소리가 나는) 부분의 평균 크기와 가장 큰 순간 (dBFS). 조용한 부분은 빼고 재요."""
    pcm, rate = read_pcm(path)
    window = int(rate * 0.02) * 2
    silence = 32768 * 10 ** (-50 / 20)
    energy = 0.0
    count = 0
    for i in range(0, len(pcm) - window + 1, window):
        r = _rms16(pcm[i:i + window])
        if r > silence:
            energy += r * r
            count += 1
    if count == 0:
        return None
    rms_db = 10 * math.log10(energy / count / (32768.0 ** 2))
    peak = _peak16(pcm)
    peak_db = 20 * math.log10(max(peak, 1) / 32768.0)
    return rms_db, peak_db


def run_balance(items):
    # 1) 음성 멘트 (기준)
    voice_files = []
    if os.path.isdir(VOICE_DIR):
        voice_files = [os.path.join(VOICE_DIR, f) for f in sorted(os.listdir(VOICE_DIR)) if f.lower().endswith((".mp3", ".wav"))]
    voice_gain = 0.0
    voice_median = None
    if voice_files:
        levels = []
        for f in voice_files:
            try:
                m = measure(f)
            except mv.VoiceError as err:
                if "miniaudio" in str(err):
                    raise  # 설치 안내는 그대로 보여 줘요
                print("  건너뜀:", err)
                continue
            if m:
                levels.append(m)
        if levels:
            rms_list = sorted(l[0] for l in levels)
            peak_list = sorted(l[1] for l in levels)
            voice_median = rms_list[len(rms_list) // 2]
            peak95 = peak_list[min(len(peak_list) - 1, int(len(peak_list) * 0.95))]
            voice_gain = max(-12.0, min(6.0, TARGET_VOICE_DB - voice_median))
            voice_gain = min(voice_gain, PEAK_LIMIT_DB - peak95)
            print("음성 멘트 %d개: 평균 크기 %.1f dB, 가장 큰 순간(95%%) %.1f dB → 보정 %+.1f dB" % (len(levels), voice_median, peak95, voice_gain))
    else:
        print("음성 멘트 파일이 없어서 음성 보정은 0 으로 둬요. (python tools/make_voices.py)")
    voice_level = (voice_median + voice_gain) if voice_median is not None else TARGET_VOICE_DB
    sfx_target = voice_level + SFX_OFFSET_DB

    # 2) 효과음: 게임이 실제로 쓰는 파일 (새 mp3 → 없으면 예전 wav)
    gains = {}
    measured = {}
    for it in items:
        path = chosen_path(it["name"])
        if not path:
            continue
        try:
            m = measure(path)
        except mv.VoiceError as err:
            if "miniaudio" in str(err):
                raise
            print("  건너뜀:", err)
            continue
        if m is None:
            continue
        rms_db, peak_db = m
        gain = max(-18.0, min(12.0, sfx_target - rms_db))
        gain = min(gain, PEAK_LIMIT_DB - peak_db)
        gains[it["name"]] = round(gain, 1)
        measured[it["name"]] = round(rms_db, 1)
        print("%-12s %-4s 평균 %6.1f dB  가장 큰 순간 %6.1f dB → 보정 %+5.1f dB" % (
            it["name"], os.path.splitext(path)[1][1:], rms_db, peak_db, gain))
    data = {"version": 1,
            "target_voice_db": TARGET_VOICE_DB, "sfx_offset_db": SFX_OFFSET_DB,
            "voice_gain_db": round(voice_gain, 1), "sfx": gains,
            "measured": {"voice_median_db": None if voice_median is None else round(voice_median, 1), "sfx": measured}}
    with open(GAIN_JSON, "w", encoding="utf-8", newline="\n") as f:
        json.dump(data, f, ensure_ascii=False, indent=1)
        f.write("\n")
    print("\n저장했어요:", os.path.relpath(GAIN_JSON, ROOT), "(게임이 시작할 때 읽어서 소리 크기를 맞춰요)")
    return 0


# ---------------------------------------------------------------- 메인

def main(argv=None):
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(errors="replace")
    ap = argparse.ArgumentParser(description="ElevenLabs 효과음 만들기 / 고르기 / 크기 맞추기")
    ap.add_argument("--only", default="", help="이 소리들만 (쉼표로 구분, 예: flip,miss)")
    ap.add_argument("--count", type=int, default=3, help="후보 개수 (기본 3)")
    ap.add_argument("--force", action="store_true", help="이미 있어도 모두 다시 만들기")
    ap.add_argument("--dry-run", action="store_true", help="키 없이 삐 소리로 연습")
    ap.add_argument("--list", action="store_true", help="목록 보기")
    ap.add_argument("--html", action="store_true", help="웹 페이지로 듣기")
    ap.add_argument("--listen", nargs="?", const="", default=None, metavar="이름", help="후보 차례로 재생")
    ap.add_argument("--pick", nargs=2, metavar=("이름", "글자"), help="후보 고르기")
    ap.add_argument("--unpick", metavar="이름", help="고른 소리 취소")
    ap.add_argument("--balance", action="store_true", help="효과음/음성 소리 크기 맞추기")
    args = ap.parse_args(argv)

    try:
        items = load_list()
        if args.list:
            return run_list(items)
        if args.html:
            return run_html(items)
        if args.listen is not None:
            return run_listen(items, args.listen)
        if args.pick:
            return run_pick(items, args.pick[0], args.pick[1])
        if args.unpick:
            return run_unpick(args.unpick)
        if args.balance:
            return run_balance(items)
    except mv.VoiceError as err:
        print("문제가 생겼어요:", err)
        return 1

    # 여기부터는 소리 만들기
    args.key = ""
    if not args.dry_run:
        args.key = mv.read_api_key()
        if not args.key:
            print("API 키가 없어요.")
            print("프로젝트 폴더의 .env 파일에 이렇게 한 줄을 넣어 주세요:")
            print("  ELEVENLABS_API_KEY=여기에_내_키")
            print("(키 없이 연습만 하려면: python tools/make_sfx.py --dry-run)")
            return 1
    try:
        return run_generate(args, items)
    except mv.VoiceError as err:
        print("문제가 생겼어요:", err)
        return 1


if __name__ == "__main__":
    sys.exit(main())
