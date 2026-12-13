"""동물 캐릭터 얼굴 SVG 8개를 만들어요. (assets/characters/ 에 저장)

실행:  python tools/make_characters.py
둥근 얼굴 + 큰 눈 + 볼 터치. 여자 캐릭터는 분홍 리본이 붙어요.
색이나 모양을 바꾸고 싶으면 아래 ANIMALS 를 고친 뒤 다시 실행하세요.
"""
import os

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "characters")

# 동물마다: 얼굴색, 귀 안쪽 색, 남/여 얼굴색 조금 다르게
ANIMALS = {
    "bear":   {"face": ("#B77B4D", "#C98A5E"), "inner": "#F2C9A5", "muzzle": "#F6E0C8"},
    "tiger":  {"face": ("#F7A530", "#FFB04A"), "inner": "#FFE2B0", "muzzle": "#FFF3DC"},
    "rabbit": {"face": ("#F4F4F8", "#FFF1F6"), "inner": "#F9B8CF", "muzzle": "#FFFFFF"},
    "dog":    {"face": ("#E8C16A", "#EBCB80"), "inner": "#B07A3E", "muzzle": "#FFF3D6"},
}
OUTLINE = "#4A3426"
BG = {"m": "#DFF0FF", "f": "#FFE6F0"}


def ears(animal, c, inner):
    if animal == "bear":
        return (f'<circle cx="52" cy="58" r="27" fill="{c}" stroke="{OUTLINE}" stroke-width="4"/>'
                f'<circle cx="148" cy="58" r="27" fill="{c}" stroke="{OUTLINE}" stroke-width="4"/>'
                f'<circle cx="52" cy="58" r="14" fill="{inner}"/><circle cx="148" cy="58" r="14" fill="{inner}"/>')
    if animal == "tiger":
        return (f'<circle cx="48" cy="55" r="23" fill="{c}" stroke="{OUTLINE}" stroke-width="4"/>'
                f'<circle cx="152" cy="55" r="23" fill="{c}" stroke="{OUTLINE}" stroke-width="4"/>'
                f'<circle cx="48" cy="55" r="11" fill="{inner}"/><circle cx="152" cy="55" r="11" fill="{inner}"/>')
    if animal == "rabbit":
        return (f'<ellipse cx="68" cy="40" rx="17" ry="36" fill="{c}" stroke="{OUTLINE}" stroke-width="4"/>'
                f'<ellipse cx="132" cy="40" rx="17" ry="36" fill="{c}" stroke="{OUTLINE}" stroke-width="4"/>'
                f'<ellipse cx="68" cy="42" rx="8" ry="25" fill="{inner}"/><ellipse cx="132" cy="42" rx="8" ry="25" fill="{inner}"/>')
    # dog: 축 처진 귀
    return (f'<ellipse cx="38" cy="95" rx="22" ry="44" fill="{inner}" stroke="{OUTLINE}" stroke-width="4" transform="rotate(12 38 95)"/>'
            f'<ellipse cx="162" cy="95" rx="22" ry="44" fill="{inner}" stroke="{OUTLINE}" stroke-width="4" transform="rotate(-12 162 95)"/>')


def marks(animal):
    """이마 줄무늬(호랑이), 한쪽 눈 얼룩(강아지)"""
    if animal == "tiger":
        s = f'stroke="{OUTLINE}" stroke-width="5" stroke-linecap="round"'
        return (f'<path d="M100 58 V72" {s}/><path d="M82 60 L87 72" {s}/><path d="M118 60 L113 72" {s}/>'
                f'<path d="M30 112 H50" {s}/><path d="M32 128 L50 124" {s}/>'
                f'<path d="M170 112 H150" {s}/><path d="M168 128 L150 124" {s}/>')
    if animal == "dog":
        return '<ellipse cx="68" cy="94" rx="24" ry="26" fill="#B07A3E" opacity="0.85"/>'
    return ""


def ribbon():
    return ('<g transform="translate(100 46) scale(0.85)">'
            f'<path d="M0 0 L-26 -16 Q-32 0 -26 16 Z" fill="#FF6FA5" stroke="{OUTLINE}" stroke-width="3.5" stroke-linejoin="round"/>'
            f'<path d="M0 0 L26 -16 Q32 0 26 16 Z" fill="#FF6FA5" stroke="{OUTLINE}" stroke-width="3.5" stroke-linejoin="round"/>'
            f'<circle r="8" fill="#FF3D86" stroke="{OUTLINE}" stroke-width="3.5"/></g>')


def make(animal, gender):
    a = ANIMALS[animal]
    face = a["face"][0 if gender == "m" else 1]
    female = gender == "f"
    parts = [
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 200 200" width="200" height="200">',
        f'<rect width="200" height="200" rx="36" fill="{BG[gender]}"/>',
        ears(animal, face, a["inner"]),
        f'<circle cx="100" cy="112" r="68" fill="{face}" stroke="{OUTLINE}" stroke-width="4"/>',
        marks(animal),
        # 주둥이
        f'<ellipse cx="100" cy="136" rx="26" ry="19" fill="{a["muzzle"]}"/>',
        # 큰 눈 (까만 눈 + 반짝이)
        f'<ellipse cx="72" cy="104" rx="11" ry="14" fill="{OUTLINE}"/><ellipse cx="128" cy="104" rx="11" ry="14" fill="{OUTLINE}"/>',
        '<circle cx="76" cy="98" r="4.5" fill="#fff"/><circle cx="132" cy="98" r="4.5" fill="#fff"/>',
        '<circle cx="69" cy="109" r="2.2" fill="#fff"/><circle cx="125" cy="109" r="2.2" fill="#fff"/>',
        # 볼 터치
        '<ellipse cx="48" cy="126" rx="13" ry="8" fill="#FF8FAE" opacity="0.65"/>',
        '<ellipse cx="152" cy="126" rx="13" ry="8" fill="#FF8FAE" opacity="0.65"/>',
        # 코와 입
        f'<ellipse cx="100" cy="127" rx="8" ry="5.5" fill="{OUTLINE}"/>',
        f'<path d="M100 133 V139 M100 139 Q91 148 83 141 M100 139 Q109 148 117 141" fill="none" stroke="{OUTLINE}" stroke-width="3.5" stroke-linecap="round"/>',
    ]
    if animal == "dog":
        parts.append('<path d="M107 140 Q108 156 100 156 Q95 150 96 142 Z" fill="#FF8FA3" stroke="#4A3426" stroke-width="2.5" stroke-linejoin="round"/>')
    if female:
        parts.append(ribbon())
    parts.append("</svg>")
    return "\n".join(p for p in parts if p)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for animal in ANIMALS:
        for gender in ("m", "f"):
            path = os.path.join(OUT, f"{animal}_{gender}.svg")
            with open(path, "w", encoding="utf-8") as f:
                f.write(make(animal, gender))
            print("만들었어요:", os.path.normpath(path))
