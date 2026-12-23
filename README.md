# 학교 부수기

방학이라 텅 빈 학교를 9가지 도구로 부수는 Flutter 게임.

## 실행

```
flutter run            # 연결된 휴대폰이나 에뮬레이터
flutter run -d chrome  # 브라우저
flutter test
```

## 구조

| 위치 | 내용 |
|---|---|
| `lib/game/config.dart` | 학교, 도구, 제한 시간, 내구도 같은 조절 값 |
| `lib/game/school.dart` | 학교를 12px 칸 격자로 만들기 |
| `lib/game/engine.dart`, `entities.dart` | 규칙과 물리. 화면과 분리돼 있어 테스트로 돌릴 수 있음 |
| `lib/game/school_art.dart`, `renderer.dart` | 그리기 |
| `lib/game/sound.dart` | 효과음 재생 |
| `lib/ui/` | 메뉴, 게임 화면, 도구함, 도구 창고, 성적표 |
| `tool/make_sounds.mjs` | 효과음 합성 (`node tool/make_sounds.mjs`) |
| `web_prototype/` | 처음 만든 웹 초안 (`index.html`을 열면 실행) |

## 코인과 도구

한 판이 끝나면 총점 100점마다 코인 1개를 받는다(자유 모드는 제외). 망치, 철거공, 폭탄은
처음부터 쓸 수 있고 나머지는 도구 창고에서 해금한다. 모든 도구는 5레벨까지 강화된다.
가격은 `config.dart`의 `Tool`, 레벨 효과는 `powerAt`, `reachAt`, `cooldownAt`에서 바꾼다.

## 무너짐 계산

무너짐은 칸이 부서질 때마다 땅에서부터 받침을 다시 따라가서 계산한다. 땅과
끊기거나 받침에서 9칸 넘게 튀어나온 부분은 덩어리로 떨어진다.

제목과 간판 글꼴(Black Han Sans)은 처음 실행할 때 인터넷에서 받아온다. 오프라인이면
기본 글꼴로 나온다.
