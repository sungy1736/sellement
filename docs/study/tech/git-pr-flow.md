# Git과 PR: 이슈 하나를 develop에 넣기까지

| 항목 | 내용 |
|---|---|
| 처음 쓴 곳 | #9 PR을 만든 과정 그대로 |
| 규칙 원본 | 개발 프로세스(`docs/08-dev-process.md`) 2절 브랜치 전략, 3절 작업 절차, 5절 커밋 규칙, 6절 PR 규칙 |

## 한 줄 요약

**develop에서 브랜치를 따고 → 커밋을 쌓고 → push하고 → PR로 "develop에 넣어 주세요"라고 요청한다.** develop은 보호 브랜치라 직접 push할 수 없고, PR을 통해서만 들어간다.

---

## 1. 전체 흐름

```
develop ──●────────────────────────────●──  (squash merge: 커밋 3개가 1개로)
           \                          /
feature/9   ●── 커밋1 ── 커밋2 ── 커밋3      ← 내 PC에서 만들고 push
                                   │
                                   └ PR #18: "feature/9 → develop에 넣어 주세요"
```

| 단계 | 어디서 | 명령 |
|---|---|---|
| 1. 최신 develop 받기 | 내 PC | `git switch develop` → `git pull --ff-only` |
| 2. 작업 브랜치 만들기 | 내 PC | `git switch -c feature/9-module-boundary` |
| 3. 코드 수정, 상태 보기 | 내 PC | `git status`, `git diff` |
| 4. 커밋 | 내 PC | `git add 파일…` → `git commit` |
| 5. 올리기 | 내 PC → GitHub | `git push -u origin feature/9-module-boundary` |
| 6. PR 만들기 | GitHub | `gh pr create …` (또는 웹 화면의 "Compare & pull request") |
| 7. 확인 후 merge | GitHub 웹 | Checks(`api-test`, `web-build`)가 통과한 뒤 "Squash and merge" → 브랜치 자동 삭제 (CI: [08 문서](../08-ci.md)) |
| 8. 정리 | 내 PC | `git switch develop` → `git pull --ff-only` → `git branch -D feature/9-module-boundary` |

---

## 2. 명령 하나씩

### 1~2. 브랜치

```bash
git switch develop              # develop으로 옮긴다
git pull --ff-only              # GitHub의 develop을 받아온다. 내 develop이 갈라져 있으면 멈춘다(안전)
git switch -c feature/9-module-boundary   # -c: 새 브랜치를 만들고(create) 바로 옮긴다
```

- 브랜치 이름: `feature/{이슈번호}-{짧은 요약}` (개발 프로세스 문서 2절).
- 항상 **최신 develop에서** 딴다. 오래된 develop에서 따면 PR 때 충돌이 난다.

### 3. 무엇이 바뀌었나

```bash
git status                      # 바뀐 파일 목록. M = 수정, ?? = 새 파일(아직 Git이 모름)
git diff                        # 바뀐 줄
```

### 4. 커밋: `add`로 고르고 `commit`으로 기록

```bash
git add api/build.gradle api/src/test/java/com/sellement/ModularityTest.java   # 이번 커밋에 넣을 파일만 고른다
git commit -m "test: Spring Modulith 모듈 경계 검사 (#9)"                      # 한 줄 메시지
```

여러 줄 메시지는 `-m`을 여러 번 쓰거나(문단마다 하나), 편집기 없이 아래처럼 쓴다.

```bash
git commit -F - <<'EOF'
test: Spring Modulith 모듈 경계 검사 (#9)

- 본문은 한 줄 띄우고 쓴다
- 무엇을 왜 바꿨는지, 남이 읽어도 알 수 있게 (문서는 이름과 경로로)
EOF
```

| 메시지 규칙 (Conventional Commits) | 예 |
|---|---|
| `type: 내용 (#이슈번호)` | `feat: 요청 추적 ID 필터 (#8)` |
| type | `feat` 기능, `fix` 버그, `test` 테스트, `docs` 문서, `refactor` 구조 변경, `chore` 설정·잡일 |
| 코드와 문서는 커밋을 나눈다 | #9: `test:` 1개 + `docs:` 2개 |

`git add .`(전부)는 편하지만 `.env`나 임시 파일(`Tmp.java`)까지 들어갈 수 있다. 파일을 골라 넣는 습관을 들인다.

### 5. push

```bash
git push -u origin feature/9-module-boundary
#        │  │      └ 올릴 브랜치
#        │  └ 원격 저장소 이름 (clone한 GitHub 주소)
#        └ -u: 이 브랜치의 짝을 origin/feature/9-…로 기억 → 다음부터 git push만 쳐도 된다
```

### 6. PR 만들기 (`gh` = GitHub CLI)

```bash
gh pr create --base develop --head feature/9-module-boundary --title "test: Spring Modulith 모듈 경계 검사 (#9)" --body-file pr-body.md
```

| 옵션 | 뜻 |
|---|---|
| `--base develop` | 어디에 넣을지 (받는 쪽) |
| `--head feature/9-…` | 무엇을 넣을지 (보내는 쪽) |
| `--title` | PR 제목. 커밋 규칙과 같은 모양 |
| `--body-file` | 본문 파일. PR 템플릿 순서대로 쓴다 |

| 본문 칸 (PR 템플릿) | 쓰는 것 |
|---|---|
| 관련 이슈 | `Closes #9` → **merge되면 이슈 #9가 자동으로 닫힌다** |
| 작업 내용 | 무엇을 만들었나 |
| 변경 사항 / 설계 판단 | 왜 이렇게 했나, 고려한 다른 방법 |
| 테스트 | 실행한 테스트와 확인한 것 (`- [x]` 체크) |

웹으로 할 때: push 직후 GitHub 저장소 화면에 뜨는 **Compare & pull request** → base를 `develop`으로 바꾸는 것을 잊지 않는다 (기본이 `main`일 수 있다).

### 7. merge (사용자가 웹에서)

| 방식 | 결과 | 이 프로젝트 |
|---|---|---|
| Squash and merge | 브랜치의 커밋 여러 개를 **하나로** 합쳐 develop에 | 이걸 쓴다. 최종 메시지에 PR 제목과 각 커밋 메시지가 들어간다 |
| Create a merge commit | 커밋을 그대로 + merge 커밋 하나 | 안 씀 |
| Rebase and merge | 커밋을 그대로 develop 위에 다시 쌓음 | 안 씀 |

### 8. 정리

```bash
git switch develop
git pull --ff-only                          # squash된 커밋을 받는다
git branch -D feature/9-module-boundary     # 내 PC의 브랜치 지우기
```

`-d`(소문자)가 아니라 `-D`인 이유: squash는 새 커밋을 만들기 때문에, Git은 내 브랜치의 커밋이 develop에 "들어갔다"고 알아보지 못한다. 그래서 강제 삭제가 필요하다.

---

## 3. 이미 push한 커밋 메시지를 고칠 때 (#8에서 한 것)

merge 전이고, 그 브랜치를 나만 쓸 때만 한다.

```bash
git push --force-with-lease origin feature/8-trace-id
```

- `--force`: GitHub의 브랜치를 내 것으로 **덮어쓴다**.
- `--force-with-lease`: 그 사이 다른 사람이 push했으면 **거부**한다. 덮어쓸 때는 항상 이것을 쓴다.
- develop, main에는 절대 하지 않는다 (보호 브랜치라 막혀 있기도 하다).

---

## 4. IntelliJ로 할 때

| 명령 | IntelliJ |
|---|---|
| `git switch -c` | 오른쪽 아래 브랜치 이름 클릭 → New Branch |
| `git status`, `git diff` | 왼쪽 Commit 창 (`Alt+0`) |
| `git add` + `git commit` | Commit 창에서 파일 체크 → 메시지 → Commit |
| `git push` | `Ctrl+Shift+K` |
| PR 만들기 | GitHub 웹, 또는 Pull Requests 창 (GitHub 계정 연결 필요) |

---

## 5. 기억할 것

1. **develop에는 PR로만 들어간다.** 브랜치 → 커밋 → push → PR → squash merge.
2. **`git add`는 골라서, 메시지는 남이 읽을 수 있게.** `Closes #번호`로 이슈를 잇는다.
