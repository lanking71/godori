---
description: 테스트하고 Windows exe 를 새로 내보내요 (런처용 파일까지 같이)
argument-hint: "[저장할 폴더]"
---
exe 를 새로 만들어 주세요. 저장할 폴더: $ARGUMENTS (비어 있으면 `D:\<id>_release` 로 해요. id 는 `launcher/game.json` 의 id)

1. `python tools/run_tests.py` 가 모두 통과해야 해요.
2. `scripts/game_version.gd` 의 `VERSION` 을 하나 올려요.
3. 커밋 안 한 내용이 섞이지 않게, `git archive HEAD` 로 임시 폴더에 풀어서 거기서 내보내요.
   (`godot --headless --path . --import` 다음에 `godot --headless --path . --export-release "Windows Desktop" <폴더>/이름.exe`)
4. 내보낸 폴더 이름은 `<id>_release` 예요 (예: `D:\seotda_release`). id 는 `launcher/game.json` 의 `id` 예요.
5. exe 옆에 `launcher/` 안의 `game.json`, `cover.png`, `preview.png`, `voice_start.mp3` 를 복사해요. (없는 파일은 건너뛰어요)
6. 복사한 `game.json` 을 이렇게 고쳐 써요:
   - `version` → `GameVersion.VERSION`
   - `exe` → 실제로 내보낸 exe 파일 이름
   - `added` → 내보낼 폴더에 이미 `game.json` 이 있으면 **그 값을 그대로** 두고, 없으면 오늘 날짜 (`YYYY-MM-DD`)
7. exe 옆 `settings/` 폴더는 **절대 지우거나 덮어쓰지 않아요.** (새 버전은 exe 와 위 파일들만 덮어써요)
8. exe 의 복사본을 새 폴더에서 켜 보고, 로그에 `SCRIPT ERROR` 가 없는지와 버전을 확인해요.
9. 마지막에 `python tools/check_game_json.py <id>_release --strict` 를 돌려요. 통과해야 끝이에요.
   (`<id>_release` 는 내보낸 폴더의 전체 경로, 예: `D:/seotda_release`)
10. 파일 날짜, 크기, 버전을 알려 주세요. 검사에서 나온 경고가 있었는지(특히 "카드 그림이 기본이에요" 같은 것)도 꼭 알려 주세요.
