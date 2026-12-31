# 08. 개발 프로세스 (저장소·브랜치·커밋 규칙)

| 항목 | 내용 |
|---|---|
| 상태 | 개정 (2026-12-31): 마일스톤, 역할 분담, MyBatis 코딩 규칙, 릴리스 절차, 배포 보류 |
| 표시 | 표시가 없으면 v1. **[v2]**는 v1 완성 뒤, **[보류]**는 2027년 2월 말까지 다시 정할 것 |
| 목적 | 1인 프로젝트지만 실무와 같은 절차로 진행해 협업 흔적(이슈 → 브랜치 → PR → 리뷰 → 배포)을 남긴다 |

---

## 1. 저장소 구성

**개인 계정** 아래에 저장소 **하나**(`sellement`)를 두고, 문서·백엔드·프론트를 폴더로 나눈다 (**모노레포**). 프로필에 이 저장소를 고정(pin)한다.

> Organization은 쓰지 않는다. 1인 프로젝트는 개인 프로필에서 바로 보이고, 내가 만든 것이 분명한 쪽이 낫다. Organization은 팀 프로젝트일 때 의미가 크다.

| 폴더 | 내용 | 배포 단위 |
|---|---|---|
| `docs/` | 설계 문서 01 ~ 08 (`docs/01-planning.md` 등) | 없음 |
| `docs/adr/` | 결정 기록 (13절) | 없음 |
| `docs/study/` | 학습 노트 (12절) | 없음 |
| `api/` | Spring Boot 백엔드 | API 이미지 |
| `web/` | React 백오피스 + 구매자 화면 | Web 이미지 |
| `deploy/` | `deploy/local/`: 로컬 DB 생성 스크립트. docker-compose, Nginx 설정은 **[보류]** | (배포 구성) |
| `.github/` | Actions 워크플로, 이슈·PR 템플릿 | |

- 저장소: `github.com/sungy1736/sellement` (public)
- 로컬: `d:\env\dev\study\sellement\`
- 서비스 이름 **Sellement**, 패키지 `com.sellement`

> **저장소를 나누지 않고 모노레포로 한 이유 (2026-12-09 변경):** 저장소 하나만 보면 문서·백엔드·프론트를 모두 볼 수 있어 채용 담당자가 보기 편하다. 이슈·PR·보드도 한 곳에서 관리된다. 배포 단위는 폴더로 나누고 CI를 폴더별로 돌려 분리 효과를 유지한다.

---

## 2. 브랜치 전략

국내 실무에서 많이 쓰는 Git Flow를 1인 개발에 맞게 단순화한다.

```
main          ← 릴리스한 코드. 직접 커밋 금지
 └ develop    ← 개발 통합 브랜치. 직접 커밋 금지
    ├ feature/12-seller-crud          ← 기능
    ├ fix/27-settlement-rounding      ← 버그 수정
    └ docs/31-erd-update              ← 문서
```

| 브랜치 | 만드는 곳 | 머지 대상 | 이름 규칙 |
|---|---|---|---|
| feature | develop | develop | `feature/{이슈번호}-{작업-요약}` |
| fix | develop | develop | `fix/{이슈번호}-{작업-요약}` |
| hotfix | main | main, develop | `hotfix/{이슈번호}-{작업-요약}` |
| release (선택) | develop | main | `release/v0.1.0` |

- 브랜치 이름은 영문 소문자와 하이픈만 쓴다.
- 머지가 끝난 브랜치는 삭제한다.
- **v1을 완성하기 전에는 버전별 브랜치를 만들지 않는다.** 완성하면 3절의 v1 릴리스 절차로 아래 두 개를 만든다.

| 브랜치 | 용도 |
|---|---|
| `v1-mybatis` | v1 완성 시점을 비교용으로 보존한다. 고치지 않는다 |
| `v2-jpa` **[v2]** | 일부 도메인을 JPA로 다시 구현해 비교한다 |

v1의 버그는 `main`과 `develop`에서만 고친다. 같은 버그를 여러 곳에서 고치지 않기 위해서다.

---

## 3. 작업 절차 (기능 하나당)

```
① 이슈 생성 (템플릿 선택) → 라벨, 마일스톤 지정
② develop 최신화 → feature 브랜치 생성
③ 작업 + 커밋 (5절 커밋 규칙)
④ push → Pull Request 생성 (PR 템플릿 작성)
⑤ GitHub Actions(빌드·테스트) 통과 확인
⑥ 셀프 리뷰 (변경 파일 점검, 코멘트로 판단 근거 기록) → develop에 Squash Merge
⑦ 이슈 자동 종료 (PR 본문에 "Closes #12")
```

**마일스톤 마감 절차**

```
① 마일스톤의 이슈가 모두 끝남
② develop → main PR 생성, 변경 내역 정리
③ CI 통과 확인 → main에 일반 머지(Create a merge commit) → 태그 생성 (예: v0.1.0)
④ GitHub Release에 변경 내역 기록
```

서버 배포는 **[보류]**다. 배포 방법을 정하면 ③과 ④ 사이에 넣는다.

**v1 릴리스 절차 (v1.0.0)**

```
① 로컬에서 처음부터 끝까지 확인: 주문 → 결제 → 부분취소 → 구매확정 → 정산 배치 → 확정 → 지급
   대시보드 숫자가 업무 규칙(03) 2.4절의 검산 예시와 같은지도 본다
② README에 실행 방법, 아직 없는 기능, 기술 선택 이유를 적음
③ develop → main PR의 CI 통과 확인 → 일반 머지(Create a merge commit)
④ main의 그 커밋에 v1.0.0 태그 + v1-mybatis, v2-jpa 브랜치 생성 (셋이 같은 커밋인지 확인)
```

날짜가 됐다고 릴리스하지 않는다. ①이 통과해야 태그를 붙인다.

---

## 4. 이슈 관리

### 라벨

| 라벨 | 용도 |
|---|---|
| `type: feature` | 새 기능 |
| `type: bug` | 버그 |
| `type: docs` | 문서 |
| `type: refactor` | 리팩터링 |
| `type: test` | 테스트 |
| `type: chore` | 설정, 빌드, 의존성 |
| `area: backend` / `area: frontend` / `area: infra` / `area: docs` | 영역 (폴더와 대응) |
| `priority: high` | 우선 처리 |

### 마일스톤

날짜와 완료 기준은 기획서([01-planning.md](01-planning.md)) 7절에 있다. 번호와 태그는 처음 정한 것을 그대로 쓴다.

| 마일스톤 | 내용 | 기간 | 태그 |
|---|---|---|---|
| M1 기획·설계 | 문서 일체 | ~ 2026-12-31 | - |
| M2 기반 구축 | 프로젝트 세팅, 공통 모듈, DB 스키마, CI (완료) | ~ 2026-12-31 | v0.1.0 |
| M3 개발 1차 | MyBatis 전환, auth, seller, catalog·order, payment, 장애 복구·구매확정 | 1/1 ~ 2/21 | v0.2.0 |
| M4 개발 2차 | settlement, 대시보드 | 2/22 ~ 3/7 | v0.3.0 |
| M5 v1 릴리스 | 통합 검증, README. 배포는 **[보류]** | 3/8 ~ 3/15 | v1.0.0 |
| M6~ v2·확장 | 기획서 6.2, 6.3 | 이후 | v1.x, v2.x |

- `v0.1.0`은 MyBatis로 바꾸기 **전** 커밋에 붙인다. 전환이 막히면 돌아갈 기준점이다.

### 관리 도구

- GitHub Projects 칸반 보드 (Todo → In Progress → In Review → Done)
- 저장소의 Projects 보드 하나로 관리한다. 이슈의 영역은 `area:` 라벨로 구분한다.

---

## 5. 커밋 규칙

**형식:** `타입: 내용 (#이슈번호)`

| 타입 | 용도 | 예시 |
|---|---|---|
| `feat` | 기능 추가 | `feat: 셀러 수수료 정책 등록 API 추가 (#12)` |
| `fix` | 버그 수정 | `fix: 부분취소 누적액 검증 누락 수정 (#27)` |
| `docs` | 문서 | `docs: ERD 정산 항목 테이블 추가 (#31)` |
| `test` | 테스트 | `test: 정산 금액 계산 단위 테스트 추가 (#18)` |
| `refactor` | 동작 변경 없는 구조 개선 | `refactor: 결제 승인 로직 PaymentGateway로 분리 (#22)` |
| `chore` | 설정, 빌드, 의존성 | `chore: GitHub Actions 빌드 설정 (#5)` |
| `style` | 포맷, 세미콜론 등 | `style: 코드 포맷 정리` |

- 내용은 한국어로, "무엇을 했는지"가 드러나게 쓴다.
- 커밋 하나에는 한 가지 변경만 담는다.
- 필요하면 본문에 "왜" 바꿨는지 적는다.

---

## 6. Pull Request 규칙

### PR 템플릿

```markdown
## 관련 이슈
Closes #

## 작업 내용
-

## 변경 사항 / 설계 판단
- (왜 이렇게 했는지)

## 테스트
- [ ] 단위 테스트
- [ ] 로컬 실행 확인

## 스크린샷 (화면 변경 시)
```

- PR 제목은 커밋 규칙과 같은 형식으로 쓴다.
- 기능·문서 브랜치 → develop은 **Squash Merge**(PR 하나 = develop의 커밋 하나)로 한다.
- develop → main은 **일반 머지**(Create a merge commit)로 한다. develop은 지우지 않고 계속 쓰므로, Squash로 합치면 main과 이력이 갈라져 다음 마감 때 이미 반영한 변경이 충돌로 나올 수 있다.
- 셀프 리뷰 때 고민한 점은 PR 코멘트로 남긴다. 면접에서 설명할 근거가 된다.

---

## 7. 이슈 템플릿

### 기능

```markdown
## 목적
## 작업 내용
- [ ]
## 완료 조건
## 참고 (기획서·화면 ID)
```

### 버그

```markdown
## 현상
## 재현 방법
## 기대 결과
## 원인 / 해결 방안
```

---

## 8. 저장소 설정

| 항목 | 설정 |
| --- | --- |
| 공개 여부 | **공개 (public)**. 무료 플랜에서 비공개 저장소는 브랜치 보호를 쓸 수 없다. |
| 브랜치 보호 | main, develop: PR을 통해서만 머지, 필수 체크 `api-test`·`web-build`(GitHub Actions에서 온 것만, 최신 브랜치 필수는 끔), 관리자도 적용, 대화 해결 필수, 직접 push·force push·삭제 금지 (#11에서 필수 체크 연결) |
| 기본 브랜치 | develop (PR의 기본 대상) |
| 머지 옵션 | Squash Merge와 일반 머지(Merge commit) 허용. 쓰는 곳은 6절. 머지 후 브랜치 자동 삭제 |
| 비밀 정보 | 토스 키, DB 비밀번호 등은 `.env`(커밋 금지)와 GitHub Secrets로만 관리. 저장소 생성 직후 `.gitignore`부터 커밋한다 |
| 승인 인원 | 1인 개발이라 PR 승인(Approve) 필수는 0명으로 둔다. 대신 CI 통과는 필수 |
| 계정 보안 | GitHub 계정 2단계 인증(2FA) 사용 |
| 올리지 않는 것 | 강의 자료·실습 코드, 개인 정보(연락처, 이메일), `.env`, IDE 설정(`.idea/`) |
| 라이선스 | 두지 않는다. 공개 저장소라 누구나 볼 수 있다. |

---

## 9. 로컬 개발환경

### 설치 목록

| 도구 | 버전 | 용도 |
| --- | --- | --- |
| JDK | 21 (Temurin) | 백엔드 |
| IntelliJ IDEA | Community | 백엔드 IDE |
| Node.js | 22 이상 (LTS) | 프론트엔드. `web/package.json`의 `engines` |
| VS Code | 최신 | 프론트엔드·문서 |
| PostgreSQL | 18 | DB (설치형. Docker 도입 전 임시) |
| Git | 최신 |  |
| GitHub CLI (`gh`) | 최신 | 저장소·이슈·PR을 터미널에서 관리 |

### 처음 실행 순서 (백엔드)

> **임시 방안 (#4, 2026-12-10 변경):** Docker 대신 PC에 설치한 PostgreSQL을 쓴다. Docker Compose(`compose.local.yml`)는 나중에 별도 이슈로 바꾼다.

```
1. PostgreSQL 18 설치 (포트 5432, 관리자 계정 postgres의 비밀번호를 정해 둔다)
2. git clone https://github.com/sungy1736/sellement.git && cd sellement
3. psql -U postgres -f deploy/local/create-db.sql
     → postgres 비밀번호, 그다음 새로 만들 sellement 계정 비밀번호를 입력
     → 계정 sellement, DB sellement(UTF8)가 만들어진다. 이미 있으면 건너뛴다
4. cd api && cp .env.example .env
     → DB_PASSWORD에 3에서 정한 비밀번호. 8080을 다른 프로그램이 쓰면 SERVER_PORT도
5. JDK 21로 서버 실행: IntelliJ Gradle 창 → api → Tasks → application → bootRun
     (또는 api 폴더에서 ./gradlew bootRun). 프로필을 안 주면 local
     → 메인 클래스의 ▶로 실행하면 작업 폴더가 저장소 맨 위라 .env를 못 찾는다
       (study/01-boot-project-setup.md 9.7)
     → Flyway가 테이블을 만든다 (#6 이후)
6. http://localhost:8080/actuator/health → {"status":"UP"}
```

### 처음 실행 순서 (프론트엔드)

```
1. 백엔드를 먼저 띄운다 (위 5)
2. cd web && npm install
3. 백엔드가 8080이 아니면: web/.env.example을 web/.env.local로 복사하고 API_PROXY_TARGET 포트를 맞춘다
4. npm run dev → http://localhost:5173 (구매자 /shop, 백오피스 /admin)
     → 첫 화면에 "백엔드 연결됨 (UP)"이 보이면 프록시까지 이어진 것
```

| 명령 (`web/`에서) | 하는 일 |
|---|---|
| `npm run dev` | 개발 서버 (5173). `/api`, `/actuator`는 백엔드로 프록시 |
| `npm run build` | 타입 검사 + 배포용 파일(`web/dist/`) |
| `npm run lint` | oxlint 검사 |
| `npm run format` / `format:check` | Prettier로 정리 / 검사만 |

- `.env.example`에는 키 이름만 적고 값은 비워 커밋한다. 실제 값은 `.env`에만 둔다.
- `psql`이 명령을 못 찾으면 PostgreSQL 설치 폴더의 `bin`을 직접 지정해 실행한다.
- README에 옮기는 시점은 14절을 따른다 (루트 README는 M5에서 실행 방법 요약을 넣는다).

### 마지막 ADMIN이 잠겼을 때

백오피스 계정 잠금은 ADMIN이 API(A-08)로 푼다. 잠기지 않은 ADMIN이 하나도 없으면 DB에 접근할 수 있는 사람이 직접 푼다 (03 ACC-R5). `login_id`는 바꿔 쓴다.

```sql
BEGIN;

UPDATE admin_users
   SET status = 'ACTIVE',
       failed_login_count = 0,
       locked_at = NULL,
       updated_at = now()
 WHERE login_id = 'admin'
   AND role = 'ADMIN'
   AND status = 'LOCKED';
-- "UPDATE 1"이면 COMMIT;  아니면 ROLLBACK; 하고 login_id를 다시 확인한다
```

- 비밀번호와 역할은 바꾸지 않는다 (ACC-R4). 누가 언제 왜 풀었는지는 이슈에 남긴다.

---

## 10. 코딩 규칙

### 백엔드

| 항목 | 규칙 |
|---|---|
| 패키지·계층 | [06-architecture.md](06-architecture.md) 2절을 따른다 |
| 이름 | 클래스 `PascalCase`, 메서드·변수 `camelCase`, 상수 `UPPER_SNAKE` |
| 이름 접미사 | `~Controller`, `~Service`, `~Facade`, `~Repository`(계약), `MyBatis~Repository`(구현), `~Mapper`, `~Request`, `~Response`, `~Event` |
| DTO | Java `record`로 만든다. 도메인 객체를 API 응답으로 직접 내보내지 않는다 |
| 도메인 객체 | setter를 열지 않는다. 상태 변경은 이름 있는 메서드로 (`confirm()`, `cancel(qty)`). MyBatis를 import하지 않는다 |
| DB 접근 | 주문·결제·정산은 Repository 계약을 거치고, 나머지는 Service가 Mapper를 바로 쓴다 (06 2.2) |
| SQL | `resources/mapper/{모듈}/~Mapper.xml`에 쓴다. 자기 모듈 테이블만 읽고 쓴다 (06 MOD-R6). `SELECT *`를 쓰지 않고 컬럼을 적는다 |
| SQL 값 넣기 | `#{}`만 쓴다. `${}`는 허용 목록에서 고른 정렬 컬럼에만 쓴다 (05 1.3) |
| UPDATE | 객체를 바꾼 뒤 저장을 직접 호출하고, **바뀐 행 수를 확인한다** (06 2.2) |
| 주입 | 생성자 주입 (`@RequiredArgsConstructor` 또는 생성자 직접 작성). 필드 주입 금지 |
| 예외 | 업무 예외는 `BusinessException(ErrorCode)`만 던진다 |
| 로그 | 문자열을 더하지 않고 `{}` 자리표시자로 쓴다. 연락처·비밀번호·토스 키는 남기지 않는다 (06 9절, NFR-07). 추적 ID는 필터가 자동으로 붙이니 직접 넣지 않는다 |
| 트랜잭션 | `application` 계층에만 `@Transactional`. 조회는 `readOnly = true` |
| 금액 | `long`. 계산 중간만 `BigDecimal` (03 AMT-R1, R2) |
| 시간 | `LocalDate.now()` 직접 호출 금지, 주입받은 `Clock` 사용 |
| 테스트 DB | Mapper 테스트는 실제 PostgreSQL로 한다. 메모리 DB를 쓰지 않는다. 여러 스레드를 쓰는 테스트는 끝나면 넣은 데이터를 지운다 (06 10절) |
| 테스트 이름 | `@DisplayName("[규칙ID] 설명")` 예: `[AMT-R3] 수수료는 항목별로 반올림한다` |
| 마이그레이션 | 적용된 V 파일(V1~V6)은 고치지 않는다. 바꿀 것은 다음 번호로 추가하고 한글 주석을 단다 (04 9절) |
| 포맷 | `.editorconfig` + IntelliJ 기본 포맷터 (들여쓰기 4칸) |

### 프론트엔드

| 항목 | 규칙 |
|---|---|
| 구조 | [06-architecture.md](06-architecture.md) 8절을 따른다 |
| 이름 | 컴포넌트 `PascalCase.tsx`, 훅 `useCamelCase.ts`, 그 외 `camelCase.ts` |
| 타입 | `any` 금지. API 응답 타입을 정의해 쓴다 |
| 서버 상태 | API 호출은 TanStack Query 훅으로만 한다. 컴포넌트에서 axios 직접 호출 금지 |
| 포맷·린트 | Prettier + oxlint (Vite 템플릿 기본, ESLint 규칙과 호환되고 빠르다). 커밋 전에 `npm run format`, `npm run lint`. PR에서는 CI(web-ci)가 검사한다 |

---

## 11. CI/CD (GitHub Actions)

| 워크플로 | 언제 | 하는 일 |
|---|---|---|
| `api-ci.yml` | develop·main으로 가는 PR. `api/**`가 바뀌었을 때만 job 실행 | PostgreSQL 18 서비스 컨테이너 + JDK 21 → `./gradlew test`. 실패하면 테스트 보고서를 Artifacts로 남긴다 |
| `web-ci.yml` | develop·main으로 가는 PR. `web/**`가 바뀌었을 때만 job 실행 | Node 22 → `npm ci` → `lint` → `format:check` → `build` (타입 검사 포함) |
| `deploy.yml` **[보류]** | main에 태그 `v1.*` push (v2 태그가 v1 서버를 덮지 않게) | API·Web 이미지 빌드 → GHCR push → EC2에 SSH로 `docker compose pull && up -d` |

- 폴더별로 필요한 CI만 돈다. 워크플로는 **모든 PR에서 시작**하고, 첫 job(`changes`, dorny/paths-filter)이 바뀐 폴더를 보고 테스트·빌드 job을 건너뛴다. `docs/**`만 바꾼 PR은 두 job 모두 건너뛴다.
- 워크플로 자체에 경로 조건(`on.pull_request.paths`)을 걸지 않은 이유: 워크플로가 아예 시작되지 않으면 필수 체크가 "기다림"으로 남아 merge할 수 없다. 조건(`if`)으로 건너뛴 job은 "통과"로 친다 (#11에서 확인).
- 브랜치 보호(develop)의 필수 체크: `api-test`, `web-build` (job의 `name`).
- CI의 DB 계정·비밀번호는 워크플로에 적은 테스트용 값이다. job이 끝나면 DB가 사라지니 Secrets에 두지 않는다. CI에는 `api/.env`가 없어서 `DB_URL` 등을 환경변수로 넘긴다.

**배포를 다시 정할 때 확인할 것 [보류]** (2027년 2월 말까지)

| 항목 | 내용 |
|---|---|
| HTTPS | 방법이 정해지기 전에는 배포하지 않는다. HTTP로는 로그인 쿠키가 암호화되지 않는다 |
| 주소와 비용 | 도메인을 쓸지 IP 인증서를 쓸지, 공인 IP 비용 |
| 토스 복귀 주소 | 정한 주소로 결제 화면에서 돌아올 수 있는지 |
| 공개 포트 | 80, 443만. API와 DB는 밖에서 접속할 수 없게 |
| 시연 데이터 | 로컬 시드는 배포 환경에 들어가지 않는다. 계정, 상품, 정산 예시를 넣는 방법이 따로 필요하다 |
| 비밀 값 | 접속 키, GHCR 토큰, 운영 DB 비밀번호는 GitHub Secrets에 둔다 |

---

## 12. 학습 기록

이 프로젝트의 목적 중 하나는 Spring Boot를 영역별로 익히는 것이다. 구현과 학습을 이렇게 묶는다.

### 역할 분담 (M3부터, 2026-12-29 변경)

| 누가 | 만드는 것 |
|---|---|
| 직접 | **회원가입 전체, 수수료 계산, 주문 생성, 재고 차감·중복 결제 방지, 이중 정산 방지** |
| Claude | 나머지 구현, 테스트, 설정, SQL 초안, 화면, 문서 |

직접 쓰는 다섯 가지는 금액과 정합성의 핵심이거나(뒤의 넷), 요청부터 DB까지 한 번 끝까지 써 보는 기능(회원가입)이다. Claude가 쓴 코드도 PR에서 읽고 설명할 수 있어야 머지한다.

### 진행 방식

**직접 쓰는 기능**

```
① 할 일 3줄 요약 + 필요한 문법만 작은 예제로
② Claude가 틀(클래스, 메서드 이름)과 통과해야 할 테스트를 먼저 준비
③ 직접 구현. 막히면 방향 → 이름 → 예시 코드 순으로 힌트
④ Claude가 코드 리뷰, 고치는 것도 직접
⑤ "왜 이렇게 짰나" 3줄 → 학습 노트
```

**Claude가 쓰는 기능**

```
① 할 일 3줄 요약
② 작은 단위로 구현 + 테스트 (한 번에 개념 1~2개)
③ 흐름 따라가기: 값·요청이 어느 파일을 거쳐 어디서 쓰이는지, 실행해서 눈으로 확인
④ 학습 노트 작성
```

### 학습 노트 위치와 양식

`docs/study/{번호}-{영역}.md` 예: `docs/study/09-order-create.md`

```markdown
# 주문 생성 (order 모듈)

## 한 줄 요약
## 개념 (내 말로)
## 이 프로젝트에서 쓴 곳
- api/src/main/java/com/sellement/order/domain/Order.java
## 헷갈렸던 것
## 면접 질문
- Q. 주문 금액을 서버가 계산하는 이유는?
## 강의 참고 (강의명, 섹션)
```

- 강의 내용 자체(자료, 코드)는 올리지 않는다. 내가 이해한 내용과 프로젝트 적용 위치만 쓴다.
- 영역 순서는 [01-planning.md](01-planning.md) 참고 A(Boot 역량 매핑)를 따른다.

---

## 13. 결정 기록 (ADR)

설계 문서에 흩어진 "왜 이렇게 정했나"를 하나씩 기록한다. 면접에서 설계 판단을 설명할 때 바로 꺼내 쓸 수 있다.

**위치:** `docs/adr/{번호}-{제목}.md`

```markdown
# ADR-0003 이중 정산 방지를 DB 유니크 제약으로 한다

- 상태: 확정 (2026-12-09)
- 관련: 04-erd.md settlement_items, 03 ITEM-R5

## 배경
## 고려한 방법
1. 주문 항목에 정산 ID 기록
2. 정산 항목의 order_item_id 유니크 제약
## 결정
## 결과 (좋아지는 점 / 감수하는 점)
```

**ADR 목록**

0001 ~ 0007은 번호만 정해 두었고 아직 쓰지 않았다 (이슈 #1).

| 번호 | 제목 | 출처 |
|---|---|---|
| 0001 | 모듈형 모놀리스로 시작한다 | 01 4절, 06 2절 |
| 0002 | 구매확정 후 취소를 허용하지 않는다 (A안) | 01 결정 사항 9 |
| 0003 | 이중 정산 방지를 DB 유니크 제약으로 한다 | 04 7절 |
| 0004 | 구매자·백오피스 계정을 분리한다 | 02 8절, 04 3.1 |
| 0005 | 결제 승인·취소 때 외부 호출 동안 트랜잭션을 잡지 않는다 | 06 4.1, 4.2 |
| 0006 | 에러 응답을 ProblemDetail로 통일한다 | 05 1.4 |
| 0007 | 시간 규칙을 설정값으로 두고 local에서 줄인다 | 03 6절 |
| [0008](adr/0008-mybatis-for-v1.md) | v1은 MyBatis로 구현한다 (작성함) | 01 결정 사항 13, 06 2.2 |

---

## 14. README 구성

| 위치 | README 내용 |
| --- | --- |
| 루트 `README.md` | 소개, 화면 캡처, 기술 스택, 아키텍처 그림, 핵심 설계 포인트(이중 정산 방지, 결제 트랜잭션, 모듈 경계), 폴더 안내, 실행 방법 요약, 문서 링크 |
| `docs/README.md` | 문서 목록과 읽는 순서, ADR·학습 노트 목록 |
| `api/README.md` | 백엔드 실행 방법(9절), API 문서 링크, 테스트 실행 |
| `web/README.md` | 프론트 실행 방법, 폴더 구조 |

- 루트 README는 M5에서 화면 캡처, 실행 방법, 아직 없는 기능과 함께 완성한다. 그 전에는 소개와 문서 링크만 둔다. 성능 수치는 확장(기획서 6.2의 3번)에서 추가한다.

---

## 15. GitHub 세팅 순서

```
1. GitHub 계정 2단계 인증 켜기                          (직접)
2. 저장소 sellement 생성 (public, 빈 저장소)            (Claude, gh CLI)
3. 로컬 폴더를 d:\env\dev\study\sellement\ 구조로 정리   (Claude)
4. 첫 커밋: .gitignore, README, docs/ → main push → develop 브랜치 생성 (Claude, 승인 후)
5. 라벨·마일스톤·이슈/PR 템플릿 생성                     (Claude, gh CLI)
6. 브랜치 보호·머지 옵션 설정                           (Claude, gh CLI 또는 웹)
7. Projects 칸반 보드 생성                              (직접 또는 Claude)
8. M2 기반 구축 이슈 등록                               (Claude)
```

---

## 16. 정해야 할 것

| # | 항목 | 제안 |
| --- | --- | --- |
| 1 | 저장소 구성 | **확정 (변경):** 모노레포 `sellement` 하나 (docs/, api/, web/). 처음엔 3개 분리였다 |
| 2 | 계정, 서비스 이름 | **확정:** Sellement. 개인 계정 `sungy1736/sellement`, 패키지 `com.sellement` |
| 3 | Git 작업 주체 | **확정:** 작업 단위가 끝나면 Claude가 커밋 메시지를 제안하고, 승인 후 Claude가 커밋·push한다 |
| 4 | 문서 브랜치 | **확정 (변경):** 모노레포라 문서도 코드와 같이 develop 기준 PR로 변경한다 |
| 5 | 라이선스 | **확정:** 두지 않음 |
| 6 | GitHub 계정 | **확정:** Organization 없이 개인 계정 사용 |
| 7 | 역할 분담 | **확정 (변경, 2026-12-29):** 핵심 5가지는 직접, 나머지와 테스트는 Claude (12절). 모두 직접 쓰면 2027-03-15까지 끝내기 어렵다 |
| 8 | 테스트 실행 | **확정 (변경, 2026-12-29):** Claude도 Gradle을 실행한다. 단, IntelliJ와 동시에 돌리지 않는다. `build` 폴더를 함께 써서 테스트가 깨진 적이 있다 |
| 9 | 배포 | **보류 (2026-12-29):** 2027년 2월 말까지 다시 정한다 (11절) |
| 10 | develop → main 머지 방식 | **확정 (변경, 2026-12-31):** Squash Merge만 허용하던 것을 바꿔, develop → main은 일반 머지로 한다 (6절). 저장소 설정에도 반영했다 |
