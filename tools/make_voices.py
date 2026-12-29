"""AI 음성 멘트(mp3)를 미리 만들어 두는 도우미예요. (ElevenLabs 사용)

하는 일
  1. tools/voice_lines.csv (언제, 캐릭터, 멘트) 와 tools/voice_config.csv (캐릭터별 목소리) 를 읽어요.
  2. 멘트마다 ElevenLabs 에 부탁해서 assets/voices/ 에 mp3 파일을 만들어요.
       파일 이름 = 영어 이름표:  언제__캐릭터id__번호.mp3   (예: turn__bear_m__1.mp3)
                   족보는       jokbo__족보__캐릭터id__번호.mp3 (예: jokbo__38gwang__all__1.mp3)
  3. 어떤 파일이 있는지 적은 목록 assets/voices/manifest.json 을 같이 만들어요. (게임이 이걸 읽어요)

크레딧 아끼기: 이미 있는 파일이고 멘트(와 목소리)가 같으면 건너뛰어요. 바뀐 줄만 새로 만들어요.

사용법 (프로젝트 폴더에서)
  python tools/make_voices.py                만들기 (API 키가 필요해요)
  python tools/make_voices.py --dry-run      키 없이 연습: 짧은 "삐" 소리로 만들어요 (크레딧 안 써요)
  python tools/make_voices.py --list-voices  내 계정에서 쓸 수 있는 목소리 보기
  python tools/make_voices.py --only 놓침     '놓침' 멘트만 만들기 (족보는 --only 족보)
  python tools/make_voices.py --force        이미 있어도 모두 다시 만들기 (크레딧을 써요!)

API 키는 프로젝트 폴더의 .env 파일 한 줄로만 읽어요:   ELEVENLABS_API_KEY=여기에_키
(.env 는 .gitignore 에 들어 있어서 GitHub 에 올라가지 않아요. 키는 화면에 절대 찍지 않아요.)
"""
import argparse
import csv
import json
import math
import os
import struct
import sys
import time
import re
import urllib.error
import urllib.request
import wave

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
TOOLS = os.path.join(ROOT, "tools")
LINES_CSV = os.path.join(TOOLS, "voice_lines.csv")
CONFIG_CSV = os.path.join(TOOLS, "voice_config.csv")
OUT_DIR = os.path.join(ROOT, "assets", "voices")
MANIFEST = os.path.join(OUT_DIR, "manifest.json")
ENV_FILE = os.path.join(ROOT, ".env")

API = "https://api.elevenlabs.io/v1"
MODEL_ID = "eleven_multilingual_v2"  # 한국어를 잘 읽는 다국어 모델
OUTPUT_FORMAT = "mp3_44100_128"

# 한글 "언제" → 영어 이름표
WHEN_NAMES = {
    "인사": "hello", "게임시작": "start", "패돌리기": "deal", "내차례": "turn", "패선택": "pick",
    "비김": "draw", "다시하기": "redeal", "홀우승": "hole_win", "최종우승": "final_win",
}
# 한글 족보 → 영어 이름표 (N땡, N끗 은 아래에서 만들어요)
HAND_NAMES = {
    "삼팔광땡": "38gwang", "일팔광땡": "18gwang", "일삼광땡": "13gwang", "장땡": "jangddaeng",
    "갑오": "gabo", "알리": "alli", "독사": "doksa", "구삥": "gupping", "장삥": "jangpping",
    "장사": "jangsa", "세륙": "seryuk", "암행어사": "amhaeng", "땡잡이": "ddaengjabi",
    "구사": "gusa", "멍텅구리구사": "meongteongguri_gusa", "망통": "mangtong",
}
for _n, _name in enumerate("삥 이 삼 사 오 육 칠 팔 구".split(), 1):
    HAND_NAMES[_name + "땡"] = "%dddaeng" % _n  # 파일 이름은 예전 그대로 숫자로
for _n, _name in enumerate("한 두 세 네 다섯 여섯 일곱 여덟".split(), 1):
    HAND_NAMES[_name + " 끗"] = "%dkkeut" % _n


class VoiceError(Exception):
    """사용자가 고칠 수 있는 문제 (쉬운 한국어로 알려 줘요)"""


# ---------------------------------------------------------------- 읽기

def read_csv_rows(path):
    """# 로 시작하는 설명 줄은 빼고, 맨 윗줄(칸 이름)도 빼고 읽어요. (줄 번호, 칸들) 을 돌려줘요."""
    if not os.path.exists(path):
        raise VoiceError("파일이 없어요: " + os.path.relpath(path, ROOT))
    rows = []
    with open(path, encoding="utf-8-sig", newline="") as f:
        lines = f.read().splitlines()
    kept = [(i + 1, ln) for i, ln in enumerate(lines) if ln.strip() and not ln.lstrip().startswith("#")]
    reader = csv.reader([ln for _, ln in kept])
    for k, cells in enumerate(reader):
        if k == 0:
            continue  # 칸 이름 줄
        rows.append((kept[k][0], [c.strip() for c in cells]))
    return rows


def load_config():
    """캐릭터 이름 → (캐릭터id, voice_id)"""
    cfg = {}
    for no, cells in read_csv_rows(CONFIG_CSV):
        if len(cells) < 3:
            raise VoiceError("voice_config.csv %d번째 줄: 칸이 모자라요 (캐릭터, 캐릭터id, voice_id)" % no)
        cfg[cells[0]] = (cells[1], cells[2])
    if "전체" not in cfg:
        raise VoiceError("voice_config.csv 에 '전체' (안내용 목소리) 줄이 있어야 해요")
    return cfg


def parse_when(when, line_no):
    """'족보_삼팔광땡' → ('jokbo', '삼팔광땡', '38gwang'),  '내차례' → ('turn', '', '')"""
    if when in WHEN_NAMES:
        return WHEN_NAMES[when], "", ""
    miss = re.fullmatch(r"놓침_([1-9])", when)
    if miss:
        return "miss_" + miss.group(1), "", ""
    if when.startswith("족보_"):
        hand = when[len("족보_"):]
        if hand not in HAND_NAMES:
            raise VoiceError("voice_lines.csv %d번째 줄: 모르는 족보예요 '%s'\n  쓸 수 있는 족보: %s"
                             % (line_no, hand, " ".join(HAND_NAMES)))
        return "jokbo", hand, HAND_NAMES[hand]
    raise VoiceError("voice_lines.csv %d번째 줄: 모르는 '언제' 예요 '%s'\n  쓸 수 있는 말: %s, 족보_이름"
                     % (line_no, when, " ".join(WHEN_NAMES) + ", 놓침_1~9"))


def load_lines(cfg):
    """멘트 목록을 읽어서 파일 이름까지 정해요. 돌려주는 값: [{when, hand, char, text, base, ...}]"""
    items = []
    counters = {}
    for no, cells in read_csv_rows(LINES_CSV):
        if len(cells) < 3 or not cells[2]:
            raise VoiceError("voice_lines.csv %d번째 줄: 칸이 모자라요 (언제, 캐릭터, 멘트)" % no)
        when, char_name, text = cells[0], cells[1], cells[2]
        if char_name not in cfg:
            raise VoiceError("voice_lines.csv %d번째 줄: 모르는 캐릭터예요 '%s'\n  쓸 수 있는 캐릭터: %s"
                             % (no, char_name, " ".join(cfg)))
        when_en, hand, slug = parse_when(when, no)
        char_id, voice_id = cfg[char_name]
        key = (when_en, hand, char_id)
        counters[key] = counters.get(key, 0) + 1
        number = counters[key]
        if when_en == "jokbo":
            base = "jokbo__%s__%s__%d" % (slug, char_id, number)
        else:
            base = "%s__%s__%d" % (when_en, char_id, number)
        items.append({"when": when_en, "hand": hand, "char": char_id, "char_name": char_name,
                      "voice_id": voice_id, "text": text, "base": base, "when_kr": when})
    return items


# ---------------------------------------------------------------- API 키

def read_api_key():
    """.env 의 ELEVENLABS_API_KEY 만 읽어요. (키를 화면이나 로그에 찍지 않아요)"""
    key = ""
    if os.path.exists(ENV_FILE):
        with open(ENV_FILE, encoding="utf-8-sig") as f:
            for raw in f:
                line = raw.strip()
                if not line or line.startswith("#"):
                    continue
                if line.startswith("export "):
                    line = line[len("export "):].strip()
                name, sep, value = line.partition("=")
                if sep and name.strip() == "ELEVENLABS_API_KEY":
                    key = value.strip().strip('"').strip("'")
    return key


# ---------------------------------------------------------------- ElevenLabs 부르기

def api_request(req, key, what):
    """요청을 보내고 결과 bytes 를 돌려줘요. 잠깐 막히면(429) 조금 기다렸다가 다시 해 봐요."""
    for attempt in range(4):
        try:
            with urllib.request.urlopen(req, timeout=90) as res:
                return res.read()
        except urllib.error.HTTPError as err:
            body = err.read().decode("utf-8", "replace").replace(key, "***")
            if err.code == 429 and attempt < 3:
                time.sleep(3 * (attempt + 1))
                continue
            raise VoiceError(explain_http(err.code, body, what))
        except (urllib.error.URLError, TimeoutError) as err:
            if attempt < 3:
                time.sleep(2)
                continue
            raise VoiceError("%s: 인터넷에 연결하지 못했어요 (%s)" % (what, getattr(err, "reason", err)))
    raise VoiceError(what + ": 알 수 없는 문제")


def explain_http(code, body, what):
    hint = {
        401: "API 키가 맞지 않아요. .env 의 ELEVENLABS_API_KEY 를 확인해 주세요.",
        402: "크레딧이 모자라거나 이 목소리는 내 요금제에서 쓸 수 없어요.",
        404: "voice_id 를 찾을 수 없어요. voice_config.csv 의 voice_id 를 확인해 주세요. (python tools/make_voices.py --list-voices)",
        422: "요청 내용이 잘못됐어요. voice_id 또는 멘트를 확인해 주세요.",
        429: "너무 빨리 많이 보내서 막혔어요. 잠시 뒤에 다시 해 주세요.",
    }.get(code, "서버가 오류를 알려 왔어요.")
    return "%s: %s (코드 %d)\n    서버 설명: %s" % (what, hint, code, body[:300].replace("\n", " "))


def synthesize(key, voice_id, text):
    url = "%s/text-to-speech/%s?output_format=%s" % (API, voice_id, OUTPUT_FORMAT)
    payload = json.dumps({"text": text, "model_id": MODEL_ID}).encode("utf-8")
    req = urllib.request.Request(url, data=payload, method="POST", headers={
        "xi-api-key": key, "Content-Type": "application/json", "Accept": "audio/mpeg"})
    return api_request(req, key, "음성 만들기")


def list_voices(key):
    req = urllib.request.Request(API + "/voices", headers={"xi-api-key": key})
    data = json.loads(api_request(req, key, "목소리 목록").decode("utf-8"))
    print("내 계정에서 쓸 수 있는 목소리 (이름 | voice_id | 설명)")
    for v in data.get("voices", []):
        labels = v.get("labels") or {}
        info = ", ".join(str(x) for x in [labels.get("gender"), labels.get("age"), labels.get("accent"),
                                          labels.get("description") or labels.get("use_case")] if x)
        print("  %s | %s | %s" % (v.get("name", "?"), v.get("voice_id", "?"), info))


# ---------------------------------------------------------------- 가짜 음성 (--dry-run)

def make_beep_wav(path, text, tone_index):
    """멘트 길이에 맞는 짧은 '삐' 소리 (캐릭터마다 높이가 달라요). 가짜 음성이라 wav 로 저장해요."""
    rate = 22050
    seconds = min(0.25 + 0.04 * len(text), 2.5)
    freq = 330 + 55 * tone_index
    n = int(rate * seconds)
    frames = bytearray()
    for i in range(n):
        t = i / rate
        fade = min(1.0, t / 0.02, (seconds - t) / 0.06)
        # 삐-삐- 짧게 끊어서 소리가 끝없이 이어지지 않게 해요
        gate = 1.0 if (t % 0.3) < 0.2 else 0.0
        v = math.sin(2 * math.pi * freq * t) * 0.35 * max(fade, 0.0) * gate
        frames += struct.pack("<h", int(v * 32767))
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(bytes(frames))


# ---------------------------------------------------------------- 목록 (manifest)

def load_manifest():
    """지금 있는 목록. {파일 이름: 그 파일의 정보}"""
    if not os.path.exists(MANIFEST):
        return {}
    try:
        with open(MANIFEST, encoding="utf-8") as f:
            data = json.load(f)
    except (OSError, ValueError):
        return {}
    known = {}
    for entry in data.get("lines", []):
        for item in entry.get("files", []):
            known[item["file"]] = item
    return known


def write_manifest(items, results):
    """results: {base: {"file":..., "text":..., "dry":...}} 중 성공한 것만 목록에 넣어요."""
    groups = {}
    for it in items:
        info = results.get(it["base"])
        if not info:
            continue
        key = (it["when"], it["hand"], it["char"])
        g = groups.setdefault(key, {"when": it["when"], "hand": it["hand"], "char": it["char"], "files": []})
        g["files"].append(info)
    data = {"version": 1, "model": MODEL_ID, "lines": list(groups.values())}
    os.makedirs(OUT_DIR, exist_ok=True)
    with open(MANIFEST, "w", encoding="utf-8", newline="\n") as f:
        json.dump(data, f, ensure_ascii=False, indent=1)
        f.write("\n")


# ---------------------------------------------------------------- 메인

def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(errors="replace")
    ap = argparse.ArgumentParser(description="AI 음성 멘트(mp3) 만들기")
    ap.add_argument("--dry-run", action="store_true", help="키 없이 짧은 삐 소리로 연습")
    ap.add_argument("--list-voices", action="store_true", help="내 계정의 목소리 목록 보기")
    ap.add_argument("--force", action="store_true", help="이미 있어도 모두 다시 만들기")
    ap.add_argument("--only", default="", help="이 '언제' 만 만들기 (예: 놓침, 족보)")
    args = ap.parse_args()

    key = ""
    if not args.dry_run:
        key = read_api_key()
        if not key:
            print("API 키가 없어요.")
            print("프로젝트 폴더의 .env 파일에 이렇게 한 줄을 넣어 주세요:")
            print("  ELEVENLABS_API_KEY=여기에_내_키")
            print("(키 없이 연습만 하려면: python tools/make_voices.py --dry-run)")
            return 1
    if args.list_voices:
        try:
            list_voices(key)
        except VoiceError as err:
            print("문제가 생겼어요:", err)
            return 1
        return 0

    try:
        cfg = load_config()
        items = load_lines(cfg)
    except VoiceError as err:
        print("표를 읽다가 문제가 있어요:", err)
        return 1
    if args.only:
        items = [it for it in items if it["when_kr"] == args.only or it["when_kr"].startswith(args.only + "_") or (args.only == "족보" and it["when"] == "jokbo")]
        if not items:
            print("'%s' 에 해당하는 멘트가 없어요." % args.only)
            return 1

    os.makedirs(OUT_DIR, exist_ok=True)
    known = load_manifest()
    tone_ids = {cid: i for i, (cid, _) in enumerate(cfg.values())}
    ext = "wav" if args.dry_run else "mp3"
    results = {}  # base → 목록에 넣을 정보
    # --only 로 일부만 만들 때는 나머지 목록은 그대로 둬요
    all_items = load_lines(cfg) if args.only else items
    done = skipped = failed = 0
    total_chars = 0
    stop_all = False
    for n, it in enumerate(items, 1):
        file_name = "%s.%s" % (it["base"], ext)
        path = os.path.join(OUT_DIR, file_name)
        old = known.get(file_name)
        same = (old is not None and old.get("text") == it["text"] and old.get("voice_id") == it["voice_id"]
                and bool(old.get("dry", False)) == args.dry_run and os.path.exists(path))
        info = {"file": file_name, "text": it["text"], "voice_id": it["voice_id"], "dry": args.dry_run}
        if same and not args.force:
            skipped += 1
            results[it["base"]] = info
            continue
        try:
            if args.dry_run:
                make_beep_wav(path, it["text"], tone_ids.get(it["char"], 0))
            else:
                audio = synthesize(key, it["voice_id"], it["text"])
                with open(path, "wb") as f:
                    f.write(audio)
                total_chars += len(it["text"])
                time.sleep(0.15)
            done += 1
            results[it["base"]] = info
            # 같은 이름의 다른 확장자(연습용 wav ↔ 진짜 mp3)는 지워요
            other = os.path.join(OUT_DIR, "%s.%s" % (it["base"], "mp3" if args.dry_run else "wav"))
            if os.path.exists(other):
                os.remove(other)
            print("[%d/%d] 만들었어요: %s  \"%s\"" % (n, len(items), file_name, it["text"]))
        except VoiceError as err:
            failed += 1
            print("[%d/%d] 실패: %s\n    %s" % (n, len(items), file_name, err))
            if "코드 401" in str(err) or "코드 402" in str(err) or "코드 404" in str(err):
                stop_all = True  # 키/크레딧/목소리 문제는 계속해도 똑같이 실패해서 멈춰요
        if stop_all:
            break

    # 목록(manifest) 저장: 이번에 건드리지 않은 줄은 예전 정보를 그대로 가져와요
    if args.only:
        mine = {it["base"] for it in items}
        for it in all_items:
            if it["base"] in mine:
                continue
            for e in (".mp3", ".wav"):
                if it["base"] + e in known and os.path.exists(os.path.join(OUT_DIR, it["base"] + e)):
                    results[it["base"]] = known[it["base"] + e]
    write_manifest(all_items, results)

    print()
    print("끝! 새로 만든 것 %d개, 건너뛴 것 %d개, 실패 %d개" % (done, skipped, failed))
    if not args.dry_run and done:
        print("(ElevenLabs 에 보낸 글자 수: 약 %d자)" % total_chars)
    if args.dry_run:
        print("연습용 가짜 음성(삐 소리)이에요. 진짜 목소리는 키를 넣고 python tools/make_voices.py 를 돌리세요.")
    print("목록 파일:", os.path.relpath(MANIFEST, ROOT))
    if stop_all:
        print("위 문제 때문에 중간에 멈췄어요. 고친 뒤에 다시 돌리면 이어서 만들어요.")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
