# Sellement: Claude Code 작업 안내

이 파일은 Claude Code가 이 저장소에서 작업을 시작할 때 먼저 읽는 안내서다.
프로젝트가 무엇인지, 어디까지 진행했는지, 어떤 방식으로 함께 작업하는지를 담는다.
세부 내용은 `docs/`가 원본이다. 이 파일과 문서가 다르면 **문서를 따르고 이 파일을 고친다.**

---

## 1. 프로젝트 한눈에 보기

**Sellement: 오픈마켓 셀러 정산 시스템.** 구매자가 주문·결제하면 토스페이먼츠(테스트 API)로 승인하고, 구매확정된 주문 항목을 셀러별로 정산(판매액 − 수수료)해 정산 담당자가 확정·지급 처리한다.

```
구매자 → (주문·결제) → Sellement ↔ 토스페이먼츠 테스트 API
                         ↓ 구매확정 후 D+n 영업일
정산 담당자 → (확정·지급 처리) → 셀러
```

- **목적:** Spring Boot·JPA를 영역별로 익히면서, 결제·정산의 금액 정합성(중복 반영 방지, 부분취소 한도, 이중 정산 방지)을 실제로 구현한다.
- **구조:** 모듈형 모놀리스로 시작하고 모듈 경계를 지켜 나중에 서비스 분리가 가능하게 한다.
- **실제 돈은 움직이지 않는다.** 토스 테스트 환경만 쓰고, 셀러 송금은 "지급 완료" 상태 관리까지만 한다.

### 범위

| 포함 (MVP) | 제외 |
|---|---|
| 구매자 화면: 회원가입·로그인, 상품 목록, 장바구니, 주문서, 결제, 결제 결과, 내 주문 | 검색, 리뷰, 소셜 로그인, 상품 옵션, 쿠폰·포인트 |
| 백오피스: 셀러·수수료 정책, 주문, 정산, 배치 이력, 휴일, 사용자, 대시보드 | 배송 관리 (결제 후 일정 기간이 지나면 구매확정) |
| 토스 결제 승인·조회·취소·부분취소 | 다중 PG, 세금계산서·회계 |
| 자동 구매확정 스케줄러, 정산 배치 | Kafka, Kubernetes |
| Docker, AWS EC2 배포, GitHub Actions | 실제 송금(지급대행) |

**확장 (MVP 이후, 순서대로):** 웹훅·멱등성 → 대사(토스 내역과 내부 원장 대조) → 성능 개선 → 셀러 로그인·감사 로그 → (선택) 결제 모듈 서비스 분리

---

## 2. 기술 스택

| 영역 | 선택 |
|---|---|
| 백엔드 | **Spring Boot 4.2**, Java 21 (Temurin), Gradle (Groovy) |
| 백엔드 라이브러리 | Spring Web MVC, Data JPA (Hibernate 7), Security (세션), Validation, Flyway, Actuator, springdoc(Swagger), Lombok, RestClient |
| DB | PostgreSQL 18 |
| 테스트 | JUnit 5, AssertJ, Spring Modulith 2.2(모듈 경계 검사. 검사는 테스트에만, 표시용 어노테이션만 컴파일에) |
| 프론트엔드 | React 19 + TypeScript + Vite 8, Ant Design 6, React Router, TanStack Query, axios, react-hook-form + zod, oxlint + Prettier (ECharts는 대시보드 때) |
| 인프라 (예정) | Docker Compose, Nginx, AWS EC2, GHCR, GitHub Actions |

Spring Boot 3.x로 계획했다가 4.2로 바꿨다 (3.x 무료 지원 종료, Initializr에서 생성 불가). 강의는 3.x 기준이라 다른 점을 학습 문서에 기록한다 (`docs/study/01-boot-project-setup.md` 7절).

---

## 3. 문서 지도

| 문서 | 내용 | 자주 보는 곳 |
|---|---|---|
| `docs/01-planning.md` | 기획서: 배경, 범위, 아키텍처, 공수(MVP 40MD), 일정, 리스크 | 끝의 "결정 사항" 표 |
| `docs/02-requirements.md` | 요구사항 FR-AUTH/SEL/CAT/ORD/PAY/STL/DSH/SYS, FR-EXT, NFR-01~16 | 화면↔요구사항 매핑 |
| `docs/03-business-rules.md` | 상태 다이어그램, 업무 규칙(ORD-R, ITEM-R, PAY-R, STL-R, SEL-R, ACC-R, AMT-R, DAY-R, BAT-R), 계산 예시, 동시성 | 6절 설정값 CFG-01~05 |
| `docs/04-erd.md` | 테이블 15개, 이름 규칙, 인덱스 | 1절 설계 원칙, 3절 테이블 정의 |
| `docs/05-api.md` | API 48개(구매자 S-01~15, 백오피스 A-01~33), ProblemDetail 에러, 에러 코드 | 3절 상세 명세 |
| `docs/06-architecture.md` | 패키지 구조, 모듈 경계 규칙, 이벤트, 트랜잭션 흐름, 보안, 설정·프로필, 프론트 구조, 테스트 | 2절, 4절, 7절 |
| `docs/07-screens.md` | 화면 26개(MVP 19개), 메뉴, 흐름, 와이어프레임 | 3절 화면 목록 |
| `docs/08-dev-process.md` | 저장소, 브랜치, 이슈·라벨·마일스톤, 커밋·PR, 로컬 환경, 코딩 규칙, CI/CD, 학습 기록, ADR | 3절 작업 절차 |
| `docs/study/` | 학습 문서 (목차와 "코드 한 줄씩 읽기" 순서: `docs/study/README.md`). M2 전체 흐름: `docs/study/00-m2-foundation-flow.md` | |

---

## 4. 핵심 설계 (요약)

### 백엔드 구조

```
com.sellement
├ SellementApiApplication.java   시작점 (@SpringBootApplication, @ConfigurationPropertiesScan)
├ common       공통: 설정(Clock 등), 에러, 보안, 페이징
├ auth         로그인, 계정 (admin_users, buyers)
├ seller       셀러, 수수료 정책, 휴일, 영업일 계산
├ catalog      상품, 재고
├ order        장바구니, 주문, 주문 항목, 구매확정
├ payment      결제 승인·취소, PaymentGateway
├ settlement   정산 배치, 정산, 확정·지급
└ dashboard    대시보드 조회 (읽기 전용)
```

- 모듈 안은 `api`(컨트롤러·DTO) / `application`(유스케이스, 트랜잭션, `{Module}Facade`) / `domain`(엔티티·규칙·리포지토리) / `infra`(외부 연동) 4층.
- **모듈 경계:** 다른 모듈은 `Facade`와 이벤트로만 쓴다. 엔티티 연관관계는 같은 모듈 안에서만, 다른 모듈은 `Long sellerId`처럼 ID로. 순환 의존 금지. Spring Modulith 테스트로 검사한다 (06 2.3).
- **상태 변경은 엔티티 메서드로만** (`orderItem.cancel(qty)`처럼). setter를 열지 않는다.
- **결제 승인은 트랜잭션 3개로 나눈다.** 토스 호출 동안 DB 트랜잭션을 잡지 않는다 (06 4.1).
- **결제 연동은 `PaymentGateway` 인터페이스.** 실제 `TossPaymentGateway` + 테스트용 `FakePaymentGateway`(`fake-pg` 프로필, 결제 기능 때 만든다).
- **보안:** 세션 로그인. `SecurityFilterChain` 2개 (`/api/shop/**` 구매자, `/api/admin/**` 백오피스). 계정 테이블도 분리.
- **에러 응답:** ProblemDetail(RFC 9457) + `code` 필드. 성공 응답은 감싸지 않는다.

### 업무 규칙에서 꼭 기억할 것

| 규칙 | 내용 |
|---|---|
| 수수료 | 주문 항목별로 계산 후 원 단위 반올림(HALF_UP). 중간 계산은 BigDecimal. 금액 컬럼은 bigint(원) |
| 수수료율 | 셀러별·기간별 정책. **구매확정일**에 적용 중인 율. 새 정책 시작일은 내일 이후 |
| 정산일 | 구매확정일 기준 D+n 영업일(셀러별, 기본 3). 확정 시점에 고정. 휴일은 테이블로 관리 |
| 구매확정 | 결제 후 7일 자동. 구매확정 후에는 취소 불가 |
| 취소 | 수량 단위 부분취소. 재고는 승인 때 차감, 취소 때 복구 |
| 이중 정산 방지 | `settlement_items.order_item_id` 유니크 |
| 배치 | 동시에 RUNNING 배치는 하나만 (부분 유니크 인덱스). 수수료 기간 겹침은 PostgreSQL 배제 제약 |
| 주문번호 | `ORD-yyyyMMdd-영숫자8자리` |

### 설정값 (03 6절 CFG)

업무 규칙의 실제 값은 `application.yml`, 개발할 때 빨리 확인하려고 줄인 값은 `application-local.yml`.

| 키 | 실제 값 | local |
|---|---|---|
| `sellement.order.payment-expiry` (CFG-01 미결제 만료) | 30m | 3m |
| `sellement.order.auto-confirm-after` (CFG-02 자동 구매확정) | 7d | 5m |
| `sellement.order.auto-confirm-cron` / `expire-cron` (CFG-03) | 매일 01:00 / 10분마다 | 매분 |
| `sellement.settlement.batch-cron` (CFG-03 정산 배치) | 매일 02:00 | 매분 |
| `sellement.auth.max-login-failures` / `buyer-lock-duration` (CFG-04) | 5회 / 30m | 5회 / 1m |
| `sellement.settlement.rounding-mode` (CFG-05) | HALF_UP | HALF_UP |
| `sellement.settlement.allow-future-base-date` | false | true |

### DB 규칙 (04 1절)

- 테이블 복수형 snake_case, 접두어 없음. PK `id bigint`. FK `{대상}_id`. 금액 `_amount`(bigint), 날짜 `_date`, 시각 `_at`(timestamptz), 처리자 `_by`.
- **테이블은 Flyway 마이그레이션으로만 만든다** (`ddl-auto: none`).
- **모든 테이블과 모든 컬럼에 한글 `COMMENT ON`**을 같은 마이그레이션 파일에 단다. 상태 컬럼은 가능한 값도 적는다. Flyway가 만드는 `flyway_schema_history`는 `R__comment_flyway_schema_history.sql`로 주석을 단다.
- 로컬 시드 데이터: `db/seed-local/R__seed_local_data.sql` (local 프로필에서만).

---

## 5. 진행 상황

### GitHub

- 저장소: `sungy1736/sellement` (공개, 모노레포). 기본 브랜치 `develop`.
- 이슈·마일스톤·Projects 보드로 관리한다. 보드: Todo → In Progress → In Review → Done.

### 마일스톤과 이슈

| 마일스톤 | 이슈 | 상태 |
|---|---|---|
| M1 기획·설계 | 기획·설계 문서 01~08 | 완료 |
| | #1 결정 기록(ADR) 0001~0007 작성 | 할 일 |
| | #2 토스페이먼츠 테스트 키 발급 확인 (사용자가 직접 가입) | 할 일 |
| M2 기반 구축 | #3 Spring Boot 프로젝트 생성 | 완료 (PR #12) |
| | #5 설정값 구성 (local) | 완료 (PR #13) |
| | #4 로컬 DB 임시 세팅 (DB 생성 스크립트, 다른 PC 세팅 순서) | 완료 (PR #14) |
| | #6 Flyway 초기 스키마 (테이블 만들기) | 완료 (PR #15) |
| | #7 공통 에러 응답 (ProblemDetail, ErrorCode) | 완료 (PR #16) |
| | #8 요청 추적 ID 필터와 로깅 | 완료 (PR #17) |
| | #9 Spring Modulith 모듈 경계 검사 | 완료 (PR #18) |
| | #10 React 프로젝트 생성 (web/) | 완료 (PR #19) |
| | #11 GitHub Actions PR 빌드·테스트 | 완료 (PR #20, develop·main 필수 체크 연결) |
| | #21 M2 전체 흐름 문서 (`docs/study/00-m2-foundation-flow.md`) | PR 단계 |
| M3 개발 1차 | auth, seller, catalog·order, payment | |
| M4 개발 2차 | settlement, 대시보드 | |
| M5 배포 | EC2, CI/CD, README | |
| M6~ 확장 | 01 6.2 순서 | |

### 지금까지 만든 것 (api/)

| 이슈 | 만든 것 |
|---|---|
| #3 | Spring Boot 4.2 프로젝트, 모듈 패키지 골격(`package-info.java`), `.env`로 DB 연결, 포트를 `SERVER_PORT`로 변경 가능, `.editorconfig`·`.gitattributes`·이슈/PR 템플릿 |
| #5 | `application.yml`(실제 값, 기본 프로필 local), `application-local.yml`(줄인 값, SQL 로그), `OrderProperties`·`AuthProperties`·`SettlementProperties`(record + `@Validated`), `ClockConfig`(Asia/Seoul), 설정값 테스트 |
| #4 | `deploy/local/create-db.sql`(계정·DB 생성, 비밀번호는 실행 때 입력, 다시 실행해도 안전), 08 문서 9절 실행 순서를 설치형 PostgreSQL 기준으로 |
| #6 | Flyway `V1__auth` ~ `V6__settlement`(테이블 15개, 제약·인덱스·한글 주석), `R__comment_flyway_schema_history`, local 시드 `db/seed-local/R__seed_local_data.sql`(계정 admin·ops·buyer, 셀러 3, 상품 6), `SchemaCommentTest`(주석 빠짐 검사) |
| #7 | `common/error`: `ErrorCode`(05 4절 29개), `BusinessException`, `GlobalExceptionHandler`(업무 예외·검증 실패·500 → ProblemDetail + `code`, `traceId`는 MDC에 있을 때만), `common/web/PageResponse`, 목록 size 기본 20·최대 100, local 전용 확인 주소 `/api/dev/**` |
| #8 | `common/web/TraceIdFilter`(요청마다 12자리 ID → MDC `traceId`, 응답 헤더 `X-Trace-Id`, Security보다 먼저), 로그 형식 `logging.pattern.correlation`, `TraceIdFilterTest`. 배포용 JSON 로그는 배포 프로필 때 |
| #9 | Spring Modulith 2.2(BOM, 검사 도구는 테스트에만, 어노테이션만 `compileOnly`), `common`은 열린 모듈, `ModularityTest`(`verify()` + 모듈 구조 문서). Facade 공개용 `@NamedInterface`는 M3에서 |
| #10 | `web/`: Vite 8 + React 19 + TypeScript, Ant Design 6, React Router, TanStack Query, axios(`ApiError`, CSRF 헤더), react-hook-form + zod. `/shop`·`/admin` 레이아웃, 백엔드 연결 확인 화면, Vite 프록시(`web/.env.local`의 `API_PROXY_TARGET`), oxlint + Prettier |
| #11 | `.github/workflows/api-ci.yml`(PostgreSQL 18 서비스 컨테이너 + `./gradlew test`, 필수 체크 `api-test`), `web-ci.yml`(lint·format·build, 필수 체크 `web-build`). 모든 PR에서 시작하고 바뀐 폴더만 job 실행(dorny/paths-filter) |

### 계획에서 바뀐 것 (이유)

| 바뀐 것 | 이유 |
|---|---|
| 서버 배포용 프로필(prod)은 지금 만들지 않는다 | 개발은 local로만 한다. AWS·Docker를 구축할 때 배포용 프로필을 만든다 |
| `fake-pg` 프로필은 결제 기능 때 만든다 | 쓰는 곳이 생길 때 만든다 |
| Docker Compose 대신 설치된 PostgreSQL을 쓴다 (#4 임시 방안) | Docker는 나중에 별도 이슈로 바꾼다. `docs/08-dev-process.md` 9절을 설치형 PostgreSQL 순서로 고쳤다 (#4) |
| 배치 실행 시각 키를 모듈별로 (`order.*-cron`, `settlement.batch-cron`) | 설정값은 쓰는 모듈이 갖는다. `expire-cron`은 구현 중 빠진 것을 찾아 추가 |
| 학습: 퀴즈 → 코드 한 줄씩 + 흐름 따라가기 | 개념을 한꺼번에 많이 다루면 따라가기 어려웠다 |
| 학습: Java·Spring 원리는 기술 문서 `docs/study/tech/`로 따로 (#7부터) | 기능 문서에 원리까지 넣으니 너무 길어졌다 |
| 구현: Claude가 짜기 → 사용자가 짜고 Claude가 돕기 (M3부터, 6절) | 읽기만 해서는 실무에서 혼자 짤 수 없다. 문법 예제 → 단계별 빈칸 채우기 → 리뷰로 바꿨다 (#8 때 정함) |
| 테스트·서버 실행은 사용자가 IntelliJ에서 직접 (#6부터) | Claude의 Gradle과 IntelliJ가 build 폴더를 함께 써서 충돌했다. 서버는 Gradle 창 → bootRun |

---

## 6. 함께 작업하는 방식

### 진행

- **확인 후 진행.** 지시를 받으면 먼저 관련 파일을 읽고, 무엇을 바꾸고 어떤 명령을 실행할지 짧게 계획을 말한 뒤 확인을 받고 진행한다. 읽기와 단순 확인은 묻지 않아도 된다.
- **커밋·push·PR 생성·이슈 수정은 승인 후에만** 한다. merge는 사용자가 GitHub 웹에서 직접 한다.
- 설계에서 막히면 추천안과 이유 한 줄을 제시하고 진행한다. 구현하면서 설계와 안 맞는 곳(구멍)을 찾으면 해당 문서를 고치고 무엇을 왜 바꿨는지 알린다.
- 앞서 정한 내용을 바꿀 때는 무엇이 바뀌었고 왜인지 함께 말한다.

### 학습

- 한 번에 개념 1~2개만 다룬다. 실제로 쓰일 때 설명한다 (미리 몰아서 설명하지 않는다).
- 순서: ① 할 일 3줄 요약 → ② 작은 단위로 구현 → ③ **코드 한 줄씩 설명** → ④ 값·요청이 어느 파일을 거쳐 어디서 쓰이는지 **흐름 따라가기** + 실행해서 눈으로 확인 → ⑤ 직접 작은 수정 해 보기 → ⑥ 학습 문서 작성
- 퀴즈는 요청할 때만 낸다. 학습 문서에는 사용자가 답을 적는 칸을 두지 않는다 (퀴즈 해설 표는 `#`, 정답, 설명만. 면접 질문은 질문만).
- **설명은 학습 문서에 남긴다.**
  - 영역 하나 = 문서 하나: `docs/study/{번호}-{영역}.md`. 이미 있는 영역이면 그 문서의 해당 절에 넣는다. 새 영역이면 새 번호 문서를 만든다.
  - 형식: 한 줄 요약 / 코드와 줄마다 주석 / 이미 본 효과와 연결한 표 / 기억할 것 2개 / 눈으로 확인 (IntelliJ, 브라우저, DB)
  - 작업 순서대로 쌓지 않고 **최종 모습 기준**으로 쓴다. 같은 코드는 한 번만. 문서 맨 위 정보는 `>` 여러 줄 대신 표로.
  - Java·Spring 원리(문법 → 스프링 내부 → Boot 자동 설정)는 `docs/study/tech/{주제}.md`에 쓰고 기능 문서에서 링크한다.
  - `docs/study/README.md`의 문서 목록과 "코드 한 줄씩 읽기" 순서 표를 함께 갱신한다.
  - 관련 기능과 같은 PR로 커밋한다.
### 구현 방식: 사용자가 짜고 Claude가 돕는다 (M3부터)

목표는 실무에서 혼자 짤 수 있게 되는 것이다. Claude가 짠 코드를 읽는 것만으로는 부족하다.

| 순서 | 내용 |
|---|---|
| 1. 문법 예제 | 이슈를 시작할 때 그 이슈에 필요한 문법만 프로젝트와 상관없는 작은 예제(5~10줄)로 보여 준다. 강의에서 들을 섹션이 있으면 알려 준다 (다음 이슈 직전에 그 부분만) |
| 2. 사용자가 구현 | 아래 단계에 맞춰 Claude가 틀을 주고 사용자가 짠다. 예제는 복사하지 않고 참고만 한다 |
| 3. 막히면 힌트 | ① 방향 → ② 쓸 클래스·메서드 이름 → ③ 예시 코드. 필요한 만큼만 준다. 에러가 나면 바로 고치지 않고 어디를 볼지(로그 줄, 디버거 위치)부터 알려 준다 |
| 4. 리뷰 | 사용자가 "완료"라고 하면 Claude가 파일을 읽고 실무 코드 리뷰처럼 코멘트한다. 고치는 것도 사용자가 한다. 동작하면 Claude와 다른 방식이어도 인정한다 |
| 5. 왜 3줄 | 이슈를 마칠 때 "왜 이렇게 짰나"를 사용자가 3줄로 쓴다. Claude는 다듬기만 하고 학습 문서에 넣는다 |

**도움을 줄여 가는 단계** (막힘이 줄면 올리고, 어려우면 내린다)

| 단계 | Claude가 주는 것 | 사용자가 하는 것 |
|---|---|---|
| 1. 빈칸 채우기 | 클래스 뼈대, 메서드 이름·매개변수, 메서드 안의 `// TODO` 주석 | 메서드 몸통 |
| 2. 이름만 받기 | 만들 클래스·메서드 이름과 한 줄 설명 | 구조와 몸통 |
| 3. 요구사항만 받기 | 문서의 규칙 번호와 완료 조건(통과할 테스트) | 설계부터 전부 |

- **사용자가 짜는 것(핵심):** 엔티티와 상태 변경 메서드, 서비스와 트랜잭션, 수수료·정산 계산, 테스트(처음엔 Claude가 하나를 보여 준다).
- **Claude가 짜는 것(주변):** 설정 파일, Flyway SQL 초안, 시드 데이터, CI·Docker·배포, 반복되는 DTO, 문서 정리. 프론트엔드는 시작할 때 다시 정한다.
- M2 기반 구축(#9 모듈 경계 검사 ~ #11 GitHub Actions)은 지금처럼 Claude가 짜고 설명한다.
- 속도는 느려진다. 원래 계획한 공수(MVP 40MD)에 맞춘다.

### 확인과 실행

- 확인 방법은 IntelliJ 기준으로 알려 준다 (테스트는 `src/test` 파일의 ▶, 결과는 Run 창). **Claude는 Gradle을 실행하지 않는다.** 절차만 자세히 알려 주고 사용자가 실행한다. 기능 확인은 local 전용 `/api/dev/**` 주소를 직접 호출하는 수동 테스트로 한다.

### 대화

- 한국어로, 짧고 쉽게. 헷갈려 하면 단계를 나눠 다시 설명한다.
- 이슈는 번호만 말하지 않고 이름을 붙인다. 예: "#6 테이블 만들기"
- 다음 할 일을 말할 때는 지금 어디까지 왔는지 한 줄로 먼저 알려 준다.

### 문서

- 문서, README, 이슈, PR에서 이 프로젝트를 "취업용 작품집"을 뜻하는 단어로 부르지 않는다. 그냥 "프로젝트"라고 쓴다.
- 개인정보(이메일, 전화번호), 작업하는 PC에 대한 설명, 강의 자료를 저장소에 올리지 않는다.
- 설계 문서마다 끝에 "결정 사항"이나 "설계하면서 찾은 것"이 있다. 결정이 바뀌면 거기에 이유와 함께 남긴다.

---

## 7. Git 규칙 (`docs/08-dev-process.md`)

- 브랜치: `main`, `develop`(둘 다 보호: PR로만 merge, 직접 push 금지) + `feature/{이슈번호}-{요약}` (develop에서 만든다)
- 작업 절차: 이슈 → 브랜치 → 커밋 → push → develop으로 PR(본문 `Closes #번호`) → 사용자가 웹에서 확인 후 squash merge → 브랜치 자동 삭제
- 커밋: Conventional Commits, `type: 내용 (#이슈번호)`. type은 `feat`, `fix`, `docs`, `refactor`, `test`, `chore`. 코드와 문서는 커밋을 나눈다.
- **커밋 작성자 이메일은 GitHub noreply 주소**를 쓴다. 새 PC에서 clone하면 커밋 전에 저장소 단위로 설정한다: `git config user.email "62998693+sungy1736@users.noreply.github.com"` (개인 이메일이 공개 저장소에 남지 않게)
- 라벨: `type: *`, `area: backend|frontend|infra|docs`, `priority: high`
- PR 템플릿: 관련 이슈 / 작업 내용 / 변경 사항·설계 판단 / 테스트 / 스크린샷
- `gh` CLI로 이슈·PR을 다룬다.

---

## 8. 로컬 실행

- 비밀 값(DB 비밀번호, 토스 키)은 `api/.env`에만 둔다. 커밋하지 않는다. 견본은 `api/.env.example` (`DB_URL`, `DB_USERNAME`, `DB_PASSWORD`, 선택 `SERVER_PORT`).
- `application.yml`이 `spring.config.import: optional:file:.env[.properties]`로 `.env`를 읽는다.
- **시스템 환경변수는 설정하지 않는다.** 터미널에서 Gradle을 돌릴 때는 그 명령에서만 `JAVA_HOME`을 지정한다.
  ```bash
  # api 폴더에서
  export JAVA_HOME="<JDK 21 경로>" && ./gradlew test
  export JAVA_HOME="<JDK 21 경로>" && ./gradlew bootRun
  ```
  IntelliJ는 Project SDK와 Gradle JVM을 JDK 21로 지정해 쓴다.
- 포트는 `.env`의 `SERVER_PORT`로 바꾼다 (기본 8080). **이미 포트를 쓰는 다른 프로그램을 강제로 끄지 않는다.**
- 프로필을 지정하지 않으면 `local`로 실행된다.
- 확인: `GET /actuator/health` → `{"status":"UP"}`. 로그인 설정 전이라 다른 주소는 401이 정상이다.
- 테스트는 실제 DB에 연결한다 (`contextLoads`). 설정값 테스트(`SellementPropertiesTest`)는 DB 없이 돈다.
