# 다음에 할 일

2026-12-24에 정리했어요.

- [ ] **부수는 장비 추가**
  - 도구 목록과 가격은 `lib/game/config.dart`의 `Tool`, 동작은 `engine.dart`와 `entities.dart`, 아이콘은 `lib/ui/tool_bar.dart`
- [ ] **난이도 올리기.** 지금은 너무 단조롭고 쉬움
  - 숫자(내구도, 시간)만 올리지 말고 단조로움도 같이 풀기
  - 챕터 목표와 시간은 `lib/game/story.dart`, 소재별 단단함은 `config.dart`의 `Build`
- [ ] **기본 학교 이름을 난이도로 바꾸기**
  - 와르르초등학교 → 쉬움, 우지끈중학교 → 보통, 폭삭고등학교 → 어려움
  - `config.dart`의 `stages`, README의 표도 같이 고치기

## 확인할 것

- [ ] 휴대폰 브라우저로 링크에 들어가 터치, 소리, 끊김 확인
- [ ] 위 작업이 끝나면 `bash tool/deploy_web.sh`로 웹에 새 버전 올리기

설치용 APK와 깃허브 릴리스는 하지 않기로 했어요. https://jjoowoo20.github.io/SchoolBOOM/ 링크로 바로 플레이해요.

## 참고

- 철거공을 쓸 때 심했던 렉은 최적화 후 좋아진 것을 확인함
