# CLAUDE.md — 섯다 (godori) 작업 안내

Claude Code 가 이 저장소에서 일할 때 먼저 읽는 파일이에요.

## 1. 가장 중요한 규칙: 설명은 아주 쉽게

- 사용자는 **처음 배우는 초보 프로그래머**예요.
- 모든 설명은 **한국어로, 초등학생도 알아듣게** 해 주세요.
  - 어려운 말(예: 호모그래피, 시그널, 직렬화)은 쓰지 않거나, 쓰면 바로 쉬운 말로 풀어 주세요.
  - 비유를 쓰면 좋아요. (예: "시그널은 '다 했어!' 하고 손 드는 것")
  - 한 번에 한 가지씩, 짧은 문장으로.
- 코드를 고친 뒤에는 **무엇을, 왜 고쳤는지, 어떻게 확인하는지**를 쉬운 말로 알려 주세요.
- 코드 안 주석도 지금처럼 **쉬운 한국어**로 써 주세요.
- 사용자가 직접 해야 하는 일(Godot 에서 버튼 누르기, GitHub Desktop 등)은 **1, 2, 3 순서**로 알려 주세요.

## 2. 이 게임은 무엇인가요

- **Godot 4.7 (2D, GDScript)** 로 만든 **섯다** 게임이에요. 1~4명이 해요 (`MAX_PLAYERS = 4`).
- 손님에게 보이는 이름은 **"섯다"** 예요("섯다 퍼팅" 아님). `project.godot` 의 `config/name` 만 옛 이름인데, 저장 폴더 이름이라 바꾸면 예전 설정을 못 찾으니 그대로 둬요.
- 프로젝터가 매트 위에 **뒤집힌 화투패**를 비춰요. 골프공을 퍼팅해서 공이 멈춘 자리의 패를 가져가요. 한 사람이 2장씩 가져가고, **족보**로 승패를 정해요.
- 패 영역은 `Deck.play_region()`: 매트 가로 `split_percent`(50) 에서 출발 원 반대쪽 절반, 둘레 여백 `zone_margin_mm`(100). **홀 좌표는 배치에 안 써요.** 패 묶음은 그 가운데.
- 아마: 틈 `ama_gap_x_mm`/`ama_gap_y_mm`(15/32)만 두고 영역을 꽉 채워요. 틈에 멈춘 공은 가까운 패.
- 프로·투어: 패 크기 = 자리 × `level_sizes`(+ / - 키) × `level_boosts`(F2), 간격은 `[` `]`. 영역을 넘치면 같이 줄여요.
- 처음 메뉴(`core/start_menu.gd`, 모든 게임 공통 + 섯다만의 `sutda_menu.gd`)에서 **인원 · 홀(9/18) · 난이도(아마 / 프로 / 투어) · 바다 친구 · 멀리건(X·1·2·3) · 패 보기(3초만 보기 / 계속 보기)** 를 골라요. 보여 주는 시간은 `[deck] show_seconds`(3). 계속 보기의 패는 앞면이 보여도 `is_face_up` 이 false 예요(`Card.stays_open`). 난이도마다 패 크기와 "맞았다고 쳐주는 여유(hit margin)"가 달라요.
- **멀리건 규칙(빗나감도 이것 하나로 합쳤어요, 처음 값 2)**: 사람마다 홀마다 새로 채워요. 빗나가면 저절로 1번 쓰고 다시 쳐요. 없을 때 빗나가면 그 사람의 이번 홀은 끝. 버튼으로는 **첫 번째 패만, 다음 공을 치기 전까지** 돌려놓을 수 있어요(두 번째 패는 족보를 본 뒤라 안 돼요).
- 화면은 볼링과 같은 공통 부품(`scripts/core`)이에요. **core 파일은 이 게임에서만 고치지 말고** 템플릿과 똑같이 둬요. 섯다만의 그림은 `sutda_table.gd`(정면 무대의 패)와 `main.gd` 의 `_draw_seat_cell`(선수 카드 칸)에 있어요.

### 창(화면) 3개

| 창 | 어디에 | 무엇을 보여 주나요 |
| --- | --- | --- |
| **MatWindow** | 프로젝터 → 매트 | 패만 (검은 바탕). 글자 없음 |
| **메인 창 (monitor)** | 정면 모니터 (가로 / 세로) | 가로: 선수 카드 4장 + 가운데 큰 무대. 세로: 차례 카드 + 무대 + 버튼. 홀 결과, 우승 축하 |
| **ControlWindow** | 가로 터치 모니터 | 처음 메뉴, 멀리건 / 다시 하기 / 그만두기 / 규칙 / 족보 / 설정 버튼. 볼트래커 연결 글씨는 F2 에서만 |

- 정면 화면은 **가로와 세로를 모두** 시험해 주세요. 가로에서는 경기 중에 버튼을 안 보여 줘요(손님이 보는 화면).
- 터치 모니터에는 **키보드가 없어요.** 꼭 필요한 기능은 터치 버튼으로도 할 수 있게 해 주세요.

## 3. golf_traker (볼트래커) 연결 — 꼭 지킬 것

- golf_traker 는 사용자가 직접 만든 **파이썬 비전 엔진**(카메라로 공을 찾는 프로그램)이에요.
- 엔진 = 서버, 게임 = 손님(클라이언트). **TCP `127.0.0.1:9000`**, 한 줄에 JSON 하나. 통신 규격은 엔진의 `PROTOCOL.md v2.6`.
- 받는 메시지:
  - `HELLO` : 매트 크기 `mat_w_mm`, `mat_h_mm` (실제 매트 4420 × 1920 mm), `start_zone`, `holes`
  - `STATUS` : `TRACKING` 일 때 공 위치 `x`, `y` → 매트에 공 길(궤적)을 그려요
  - `RESULT` : `reason` 이 `STOP` / `HOLE_IN` 이면 `stop` = [x_mm, y_mm] 자리의 패를 골라요. `LOST` = 매트 밖
  - 좌표: 매트 **왼쪽 위가 (0,0)**, 단위 mm, 공은 **왼쪽 → 오른쪽**으로 굴러가요.
- ⛔ **게임에서 엔진으로 `ALIGN`, `SET_ADDR` 같은 명령을 절대 보내지 마세요.** 엔진 설정을 덮어써 버려요.
- ⛔ **golf_traker 코드는 사용자에게 먼저 물어보지 않고 고치지 마세요.** (이 저장소에는 없어요.)

## 4. 폴더 지도

| 폴더 / 파일 | 무엇이 들어 있나요 |
| --- | --- |
| `project.godot` | Godot 프로젝트 파일. 시작 장면은 `scenes/main.tscn` |
| `scenes/` | 장면 파일 (`main.tscn`, `card.tscn`) |
| `scripts/` | 코드(.gd). 아래 표 참고 |
| `assets/cards/` | 화투 그림 (`MM_N.png`, 이름 규칙은 그 폴더 README). 출처는 `SOURCES.md` (개인용) |
| `assets/sounds/` | 효과음 .wav (`tools/make_sounds.py` 로 만든 것) |
| `assets/voices/` | AI 음성 멘트 mp3 + `manifest.json` (`tools/make_voices.py` 가 만들어요. 처음엔 폴더가 없어요) |
| `tests/` | 자동 테스트 (.gd) |
| `tools/` | 도우미 파이썬: `mock_golf_tracker.py` (가짜 볼트래커), `make_sounds.py` (효과음 만들기), `make_voices.py` + `voice_lines.csv` + `voice_config.csv` (AI 음성 멘트 만들기, ElevenLabs), `make_sfx.py` + `sfx_list.csv` (효과음 후보 만들기·듣기·고르기·크기 맞추기, ElevenLabs) |
| `docs/MANUAL.md` | 사용자 설명서 (설치, exe 만들기, 화면 설정, 매트 맞추기) |
| `export_presets.cfg` | Windows exe 내보내기 설정 → `export/seotda_putting.exe` |

### 주요 스크립트

| 파일 | 하는 일 |
| --- | --- |
| `main.gd` | 전체 진행, 키보드 입력 |
| `game_manager.gd` | 게임 규칙 (차례, 멀리건) |
| `hand_evaluator.gd`, `house_rules.gd` | 족보 계산, 집마다 다른 규칙 |
| `deck.gd`, `card.gd`, `card_data.gd` | 패 배치(4줄 × 5칸, 90° 돌림), 패 돌리기 연출, 뒤집기. 광 패의 "光" 표시는 `Card.add_gwang_mark` (`assets/ui/gwang_mark.png`). 패 그림을 새로 보여 주는 곳을 만들면 이 함수도 불러요 |
| `mat_window.gd`, `mat_view.gd` | 프로젝터 창. 출발 원 로고(`assets/ui/start_logo.png`)는 `mat_view.gd`, 위치·크기는 `MatMapping.start_circle()` (C 맞추기에서 끌어 바꾸고 SettingsStore `mat`/`start_circle`). 공 멈춤 십자는 K 를 켰을 때만 |
| `control_window.gd` | 터치 모니터 창 |
| `input_source.gd`, `golf_tracker_client.gd`, `mouse_simulator.gd` | 공 위치 받기 (볼트래커 또는 마우스) |
| `mat_mapping.gd`, `mat_calibration.gd`, `shared_mat.gd` | 매트 mm → 화면 픽셀 바꾸기, C 키 맞추기. **C 는 한 게임에서만 하면 모든 게임에 같이 적용돼요**: 저장할 때 자기 settings + 런처 공용 파일 `settings\mat_shared.cfg`(exe 폴더 `..\..\`, `games` 폴더가 있을 때만)에 같이 쓰고, 켤 때 공용 → 자기 값 → 기본 순서로 읽어요. `shared_mat.gd`(`SharedMat`)만 SettingsStore 말고 ConfigFile 로 직접 열어요(여러 게임이 같이 쓰는 파일이라서). 게임 id 는 `launcher/game.json` 의 id. F2 "매트 맞춤·화면 설정 모든 게임 같이 쓰기"(`[mat] use_shared`, 기본 켜짐). **화면 설정(1·2·3번 화면 모니터, 2번 방향, 자동 정렬)도 같은 파일 `[screens]` 칸으로 같이 써요** (`DisplaySettings.SHARED_KEYS`). 궤적 로그 둘째 줄 `[MAT] …` 에 공용 파일 상태. 시험: `tests/test_shared_mat.gd`, `tests/test_shared_screens.gd` |
| `shot_filter.gd`, `shot_log.gd` | 매트의 다른 공 점 걸러내기(방향·속도로 다음 자리 예상, `[tracker] near_mm` 40 / `max_jump_mm` 300), STATUS/RESULT 원본 줄을 `settings/logs/track_YYYYMMDD.txt` 에 남기기(첫 줄 = 버전·시작 시각·경로, F2 에 상태, 실패하면 모니터 경고). 새로 내보낼 때 `game_version.gd` 의 `VERSION` 을 올려요 |
| `ball_trail.gd`, `ball_marker.gd` | 공 길, 멈춘 자리 십자 |
| `display_settings.gd`, `settings_menu.gd` | 모니터 나누기, F2 설정 화면 |
| `settings_store.gd` | 설정 저장 상자 (저장 위치 정하기, 예전 설정 옮기기, 깨진 파일 복구, 백업/되돌리기) |
| `characters.gd` | 바다 친구 8명의 이름·색·그림 꺼내기 (진짜 명단은 `core/sea_friends.gd`) |
| `core/` 폴더 | 볼링·템플릿과 똑같은 공통 부품: `start_menu`, `mulligan_picker`, `mulligans`, `rules_guide`, `show/seat_board`(선수 카드), `show/stage_view`(정면 무대와 공의 길), `show/result_cards`(홀 결과·우승), `show/show_effects`(연출 묶음) |
| `sutda_table.gd`, `sutda_view.gd` | 정면 무대에 매트의 패를 그대로 옮겨 그리기. `SutdaView` 는 공통 `StageView` 를 이어받아 패를 무대에 꽉 차게 키워요 |
| `sutda_menu.gd`, `view_choice.gd` | 처음 메뉴에 "패 보기" 묶음 붙이기 |
| `hand_guide.gd` | "족보 보기" 화면 (센 순서 족보표: 광땡, 땡, 갑오~한 끗, 망통만. 중간 족보와 특별 규칙 칸은 사용자 요청으로 뺐어요). 모니터와 터치 창에 하나씩. 열려 있는 동안 `InputSource.blocked` 로 공 입력을 막아요. 홀 결과의 "왜 이겼나" 한 줄은 `HandEvaluator.explain` |
| `hand_fx.gd`, `hand_party.gd` | 패 2장을 다 가져갔을 때 모니터에 나오는 족보 공개 연출. 등급(끗 / 좋은 끗 / 땡 / 광땡, `HandEvaluator.tier_of`)마다 화려함이 달라요. 폭죽·색종이·벚꽃잎 알갱이는 `hand_party.gd` (F2 연출 세기 `Fx.amount()` 를 따라 많아지거나 없어져요). 연출 중에는 공 입력을 안 받아요. 매트(프로젝터)에는 `Card.glow()` 반짝임만 |
| `audio_balance.gd`, `sound_board.gd` | 효과음. 소리 파일은 새 소리 `이름.mp3`(ElevenLabs, `tools/make_sfx.py` 로 만들고 `--pick` 으로 고른 것) → 없으면 예전 `이름.wav` 순서로 써요 (**예전 wav 는 지우지 마세요**). 새 이름 `select`/`cancel`/`start` 가 없으면 flip/turn 으로 대신해요. 소리 크기는 `assets/sounds/sfx_gain.json` (`python tools/make_sfx.py --balance` 가 효과음·음성 멘트를 직접 재서 맞춰요) |
| `voice_bank.gd` | AI 음성 멘트 틀기. 찾는 순서: 그 캐릭터 멘트 → "전체"(all) 멘트 → 없으면 `false` (그러면 예전 Windows 음성/효과음). 새 멘트가 나오면 앞 멘트는 멈춰요. 멘트는 효과음·연출이 끝난 뒤에 말하게 `delay` 와 `line_finished` 로 순서를 맞춰요. 족보 이름만은 연출이 끝나길 안 기다리고, 이름이 화면에 나오는 순간(`HandFx.named`) 말해요. F2 "AI 음성 멘트" 칸은 `settings_menu.gd` |
| `korean.gd` | 받침에 맞게 조사 붙이기 (`Korean.i_ga("호돌이")` → 호돌이가). 안내 글씨에 "이(가)" 를 직접 쓰지 말고 이 함수를 써요 |
| `launcher_link.gd`, `launcher_idle.gd` | 런처("퍼터존 게임 천국")와 이어 주는 도구. 런처가 `exe -- --from-launcher` 쪽지와 함께 켰을 때만 처음 메뉴 왼쪽 위와 우승 화면의 "🏠 다른 게임 고르기", 처음 메뉴 3분 자동 종료가 생겨요 (쪽지 없으면 예전 그대로). 끄는 순서: 설정 저장 → 볼트래커 `close()` → 끄기. 붙인 곳은 `main.gd` 의 `_setup_launcher`. `launcher/` 폴더(game.json, cover.png, preview.png, voice_start.mp3)는 `/export` 가 exe 옆에 복사해요 |
| `tournament.gd` | 라운드 게임 점수, 족보 이름, 가져간 패 그림 장부. 정면 점수 칸은 글자 말고 패 그림을 보여 줘요 (홀마다 이긴 사람 +1점, 비기면 모두 +1, 합계 1등이 우승, 다음 홀은 지난 홀 1등부터) |
| `reveal_spot.gd`, `slap_hand.gd`, `monitor_backdrop.gd` | 손이 큰 패를 딱! 내리치는 연출(연출 세기 "끄기"면 예전처럼 좌악~), 손 그림(진짜 같은 손 PNG 두 장: 패 뒤 `assets/ui/hand_back.png`, 패 앞 엄지 `hand_front.png`, 출처는 `HAND_SOURCES.md`), 정면 배경. "탁!" 소리(`slap.ogg`)는 파일 안의 "탁" 이 손이 닿는 순간에 오게 `RevealSpot.SOUND_LEAD`(0.28초) 먼저 틀어요 |
| `sound_board.gd`, `announcer.gd` | 효과음, 음성 안내 (Windows 한국어 음성) |

## 5. 실행하고 시험하는 방법

1. **게임 켜기**: Godot 4.7 에서 `project.godot` 를 열고 오른쪽 위 ▶ 버튼.
2. **볼트래커 없이 시험**: 명령 창에서 `python tools/mock_golf_tracker.py`
   - 입력 예: `1 3` (1줄 3칸 패에서 멈춤), `mm 2000 900`, `hole`, `lost`, `cancel`, `other 2 2` (끝에 다른 공이 섞임), `side 2 2` (다른 공이 옆 15cm), `q`
   - ⚠️ 진짜 볼트래커와 **같은 포트 9000** 을 써서 **둘을 같이 켜면 안 돼요.**
   - 볼트래커의 시뮬레이터(`run_sim.bat`)로도 시험할 수 있어요.
3. **자동 테스트** (프로젝트 폴더에서):
   ```
   godot --headless -s res://tests/test_hand_evaluator.gd
   godot --headless -s res://tests/test_game_manager.gd
   godot --headless -s res://tests/test_mat_mapping.gd
   godot --headless -s res://tests/test_mat_calibration.gd
   godot --headless -s res://tests/test_display_settings.gd
   godot --headless -s res://tests/test_start_menu.gd
   godot --headless -s res://tests/test_seat_board.gd
   godot --headless -s res://tests/test_match_flow.gd
   godot --headless -s res://tests/test_lost_ball.gd
   godot --headless -s res://tests/test_tournament.gd
   godot --headless -s res://tests/test_korean.gd
   godot --headless -s res://tests/test_voice_bank.gd
   godot --headless -s res://tests/test_voice_lines.gd
   godot --headless -s res://tests/test_card_ratio.gd
   godot --headless -s res://tests/test_deck_boost.gd
   godot --headless -s res://tests/test_card_view.gd
   godot --headless -s res://tests/test_sound_board.gd
   godot --headless -s res://tests/test_hand_guide.gd
   godot --headless -s res://tests/test_hand_party.gd
   godot --headless -s res://tests/test_settings_store.gd
   godot --headless -s res://tests/test_shot_filter.gd
   godot --headless -s res://tests/test_launcher_link.gd
   godot --headless -s res://tests/test_launcher_main.gd
   godot --headless -s res://tests/test_shared_mat.gd
   godot --headless -s res://tests/test_shared_screens.gd
   ```
   전체를 한 번에: `python tools/run_tests.py` (Godot 콘솔 exe 경로를 환경 변수 `GODOT` 에 넣어요). "모두 통과" 가 나오면 성공. 규칙·계산을 고쳤으면 관련 테스트를 꼭 돌려 주세요.
4. **exe 만들기**: Godot → 프로젝트 → 내보내기 → Windows Desktop. 자세한 건 `docs/MANUAL.md`.

## 6. 키보드 단축키 (새 키를 만들 때 겹치지 않게)

| 키 | 하는 일 |
| --- | --- |
| F2 | 화면 설정 (Esc 로 닫기) |
| F11 | 시험 모드(작은 창) ↔ 실전 모드(전체화면) |
| C | 매트 좌표 맞추기 (빨간 모서리 점 + 주황 공 점). Tab = 홀컵, Backspace = 마지막 점 지우기, A = 빨간 점 자동 정렬(직사각형 / F2 에서 사다리꼴 허용), Z = 정렬 전으로 |
| K | 볼트래커 맞추기용 노란 십자 1~4 |
| + / - | 패 크기 (지금 난이도 것) |
| [ / ] | 패 간격 |
| S | 효과음 끄기/켜기 |
| V | 음성 안내 끄기/켜기 (Windows 음성 + AI 음성 멘트 같이) |
| Enter | 처음 메뉴: 시작 / 홀 결과: 다음 |
| M | 멀리건 쓰기 (첫 번째 패 돌려놓기) |
| R / Q 두 번 | 다시 하기(1홀부터) / 그만두고 처음 메뉴 |
| F | 족보 공개 연출 미리 보기 (끗 → 좋은 끗 → 땡 → 광땡 순서로 돌아가며) |
| J / G | 규칙 보기 / 족보 보기 (Esc 로도 닫아요) |

## 7. 코드 쓰는 약속

- **움직임(애니메이션)은 `Tween`** 으로 만들어요. (`create_tween()`)
- **설정 저장은 `SettingsStore` 로만** 해요. 파일을 직접 열지 마세요.
  - 예: `SettingsStore.get_value("deck", "card_size", 0.5)`, `SettingsStore.set_values("deck", {...})`
  - 저장 위치: **exe 로 실행하면 exe 옆 `settings/`** (exe 를 바꿔 넣어도 설정이 남게), **에디터에서는 `user://`**. `settings/` 에 못 쓰면 `user://` 로 대신하고 안내(`SettingsStore.take_notices()`). 처음 실행 때 `settings/` 가 비어 있으면 예전 `user://` 설정을 복사해 와요.
  - SQLite 플러그인이 있으면 `settings.db`, 없으면 `settings.cfg`. 옛날 `display.cfg`, `deck.cfg`, `mat_calibration.cfg` 도 읽어요.
  - 깨진 파일은 멈추지 않고 `settings/broken/` 으로 옮긴 뒤 기본값(또는 `.bak`)으로 시작해요. 백업은 `SettingsStore.backup()` / `restore()` (F2 "설정 백업", "백업 불러오기", 최근 10개). **`settings/` 폴더는 지우거나 커밋하지 마세요.**
- 위치 계산은 **매트 mm** 로 하고, 화면 픽셀로는 `MatMapping` 이 바꿔 줘요.
- **매트 위 패의 `scale` 은 가로·세로를 같은 값**으로 해요 (`Deck.fit_scale`). 프로젝터 그림이 매트에 맞춰 늘어나도 패 비율(140:220)은 그대로여야 해요. 뒤집기·날아오기 같은 연출은 `scale` 을 직접 덮어쓰지 말고 `base_scale × 배율`(`Card._set_scale_factor`)로 해요. 어기면 `test_card_ratio.gd` 가 실패해요.
- 패를 돌리는 동안(`Deck.is_dealing`)에는 공 입력을 무시해요.
- `project.godot` 의 큰 설정(예: TTS 설정)은 함부로 바꾸지 말고 먼저 물어보세요.
- 새 `.gd` 파일을 만들면 Godot 이 만드는 `.uid` 파일, 그림·소리의 `.import` 파일도 **같이 커밋**해요.
- `.godot/`, `export/`, `*.exe` 는 올리지 않아요 (`.gitignore`).
- ⛔ **`.env`(ElevenLabs API 키)는 절대 올리거나 열어 보지 마세요.** 키는 `.env` 의 `ELEVENLABS_API_KEY` 에서만 읽고, 화면·로그·커밋 어디에도 찍지 않아요. `.env` 는 `.gitignore` 에 들어 있어요.
- `tools/` 폴더에는 `.gdignore` 가 있어요. (Godot 이 csv 를 번역 파일로 잘못 불러오지 않게. 지우지 마세요)
- 사용자가 고른 것(규칙, 크기, 화면 배치 등)을 바꿀 때는 **먼저 물어보세요.**

## 8. 일하는 순서

1. 일을 시작하기 전에 **GitHub Desktop 에서 Pull (최신 받기)** 를 했는지 확인해요.
2. 한 번에 **작은 것 하나씩** 고쳐요. 고친 뒤 Godot 에서 실행해 보고, 테스트도 돌려요.
3. 커밋 메시지는 **쉬운 한국어 한 줄**로. (예: "새 판: 패를 한 장씩 돌리는 연출 추가")
4. **커밋과 Push 는 사용자가 GitHub Desktop 으로 해요.** Claude 는 사용자가 부탁할 때만 git 명령을 써요.
5. 고친 기능이 사용자 설명서에 들어가야 하면 `docs/MANUAL.md` 도 같이 고쳐요.
