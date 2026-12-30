# 효과음

예전 소리는 모두 `tools/make_sounds.py` 로 **직접 만든 소리**(wav)예요. 남의 소리를 가져오지 않아서 저작권 걱정이 없어요.

**새 소리(ElevenLabs)**: `python tools/make_sfx.py` 로 후보를 만들고 `--pick 이름 글자` 로 고르면 `이름.mp3` 가 생겨요.
게임은 **`이름.mp3` 가 있으면 그걸 먼저**, 없으면 `이름.wav` 를 써요. (예전 wav 는 지우지 않아요) 자세한 건 `docs/MANUAL.md`.
소리 크기는 `sfx_gain.json` 으로 AI 음성 멘트와 맞춰요 (`python tools/make_sfx.py --balance`).

| 파일 | 언제 나요 |
|---|---|
| `shuffle.wav` | 새 판: 패를 섞을 때 (드르륵) |
| `deal.wav` | 새 판: 패를 한 장씩 매트에 돌릴 때 (슉-탁) |
| `flip.wav` | 매트에서 패가 뒤집힐 때 (휙, 탁) |
| `slap.ogg` | 정면에서 손이 패를 탁! 내리칠 때 (사락-탁). ElevenLabs 로 만들어 사용자가 고른 소리예요. 0.28초에 "탁!" 이 나와서 그만큼 먼저 틀어요 (`RevealSpot.SOUND_LEAD`). 없으면 예전 `slap.wav` |
| `slide.wav` | 모니터에서 패가 좌악~ 나올 때 |
| `turn.wav` | 다음 사람 차례 (띵) |
| `miss.wav` | 빈 곳에 멈추거나 매트 밖으로 나갔을 때 (뿌우) |
| `win.wav` | 승리 팡파레 (도 미 솔 도~) |
| `draw.wav` | 무승부 / 다시 하기 (띵 동) |
| `hand_kkeut.wav` | 족보 공개: 끗 (퐁) |
| `hand_good.wav` | 족보 공개: 좋은 끗 (띠리링 반짝) |
| `hand_ddaeng.wav` | 족보 공개: 땡 (위이잉 → 쿵! → 화음) |
| `select` / `cancel` / `start` | 고르기 화면: 고르기 / 되돌리기 / 시작. (파일이 없으면 flip 높게 / flip 낮게 / turn 으로 대신해요) |
| `hand_gwang.wav` | 족보 공개: 광땡 (길게 차오름 → 큰 쿵! → 웅장한 화음 → 불꽃놀이) |

- 마음에 안 드는 소리는 같은 이름의 `.wav` 파일로 바꿔 넣으면 돼요.
- 소리를 다시 만들려면: `python tools/make_sounds.py`
- 게임 중 **S 키**로 소리를 끄고 켤 수 있어요.
