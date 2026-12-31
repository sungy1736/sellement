# 00. M2 기반 구축 전체 흐름

| 항목 | 내용 |
|---|---|
| 범위 | M2 기반 구축: #3 프로젝트 생성 ~ #11 CI |
| 목적 | **어느 파일에 무엇을 썼고, 실행하면 어떤 순서로 무엇이 일어나는지**를 한 곳에서 따라간다 |
| 자세한 설명 | 각 절 끝의 "더 보기" 링크 (영역별 학습 문서 01~08, 기술 문서 `tech/`) |

## 이 문서를 읽는 법

M2에서 만든 것은 "업무 기능"이 아니라 **업무 기능이 올라갈 바닥**이다. 바닥은 여덟 개의 흐름으로 나뉜다. 위에서부터 차례로 읽고, 각 절의 "직접 보기"를 IntelliJ·브라우저에서 해 보면 전체가 이어진다.

| 절 | 흐름 | 한 줄 |
|---|---|---|
| 1 | 한 장 지도 | 저장소의 모든 파일이 어디 있고 무슨 역할인지 |
| 2 | 처음 세팅 | 빈 PC에서 서버가 뜰 때까지 |
| 3 | 서버가 켜지기까지 | `bootRun`을 누르면 일어나는 일 13단계 |
| 4 | 요청 하나의 여행 | 브라우저 → 필터 → 컨트롤러 → 예외 → 응답 |
| 5 | 설정값의 흐름 | yml 한 줄이 자바 객체가 되기까지 |
| 6 | DB의 흐름 | SQL 파일이 테이블이 되기까지 |
| 7 | 테스트의 흐름 | 테스트 6종이 각각 무엇을 지키나 |
| 8 | 프론트의 흐름 | 화면 → 프록시 → 백엔드 |
| 9 | 코드가 develop에 들어가기까지 | 브랜치 → PR → CI → merge |
| 10 | 이슈별로 만든 파일 | #3~#11 |
| 11 | 직접 따라가 보기 | 추천 순서 |
| 12 | 아직 없는 것 | M3에서 생기는 것 |

---

## 1. 한 장 지도

```
sellement/                              (모노레포: 문서·백엔드·프론트를 폴더로 나눈다)
├ CLAUDE.md                             Claude 작업 안내 (진행 상황, 함께 일하는 방식)
├ README.md                             저장소 첫 화면
├ .editorconfig                         들여쓰기·줄바꿈 규칙 (Java 4칸, 나머지 2칸, LF)         #3
├ .gitattributes                        줄바꿈을 LF로 통일 (Windows에서도)                       #3
├ .gitignore                            .env, build/, node_modules/ 등 커밋 금지 목록             #3
├ .github/
│  ├ ISSUE_TEMPLATE/ (feature, bug)     이슈 양식                                                #3
│  ├ pull_request_template.md           PR 양식 (관련 이슈 / 작업 내용 / 설계 판단 / 테스트)       #3
│  └ workflows/
│     ├ api-ci.yml                      PR마다 백엔드 테스트 (PostgreSQL 컨테이너)               #11
│     └ web-ci.yml                      PR마다 프론트 검사·빌드                                  #11
├ deploy/local/create-db.sql            내 PC에 DB 계정·DB 만들기                                #4
├ docs/                                 설계 문서 01~08, 학습 문서 study/
├ api/                                  ── 백엔드 (Spring Boot 4.2, Java 21) ──
│  ├ build.gradle                       라이브러리 목록, Java 21, Modulith BOM                  #3 #9
│  ├ settings.gradle                    프로젝트 이름 sellement-api                              #3
│  ├ gradlew, gradlew.bat, gradle/      Gradle을 설치 없이 쓰게 하는 실행기(wrapper)               #3
│  ├ .env.example                       .env 견본 (DB_URL, DB_USERNAME, DB_PASSWORD, SERVER_PORT) #3
│  ├ .env                               실제 비밀 값 (커밋 안 함, 내 PC에만)
│  └ src/
│     ├ main/java/com/sellement/
│     │  ├ SellementApiApplication.java 시작점 (main)                                           #3
│     │  ├ common/                      공통 모듈 (열린 모듈)                                    #9
│     │  │  ├ config/ClockConfig.java          현재 시각 Clock 빈 (Asia/Seoul)                   #5
│     │  │  ├ error/ErrorCode.java             에러 코드 29개 (상태 + 기본 메시지)               #7
│     │  │  ├ error/BusinessException.java     업무 예외 하나                                    #7
│     │  │  ├ error/GlobalExceptionHandler.java 모든 예외 → ProblemDetail                       #7
│     │  │  ├ error/ErrorPreviewController.java local 전용 에러 확인 주소                       #7
│     │  │  ├ web/PageResponse.java            목록 응답 틀                                      #7
│     │  │  ├ web/PagePreviewController.java   local 전용 목록 확인 주소                         #7
│     │  │  └ web/TraceIdFilter.java           요청마다 추적 ID                                  #8
│     │  ├ auth/application/AuthProperties.java          로그인 설정값                          #5
│     │  ├ order/application/OrderProperties.java        주문 설정값                            #5
│     │  ├ settlement/application/SettlementProperties.java 정산 설정값                         #5
│     │  └ auth, seller, catalog, order, payment, settlement, dashboard /package-info.java
│     │                                 모듈 자리 (아직 비어 있음, M3부터 채운다)                  #3
│     ├ main/resources/
│     │  ├ application.yml              공통 설정 + 업무 규칙의 실제 값                          #3 #5 #7 #8
│     │  ├ application-local.yml        local 프로필: 줄인 시간 값, SQL 로그, 시드 경로           #5 #6
│     │  ├ db/migration/V1~V6__*.sql    테이블 15개 (모듈별 파일)                                #6
│     │  ├ db/migration/R__comment_flyway_schema_history.sql  Flyway 기록표 주석                 #6
│     │  └ db/seed-local/R__seed_local_data.sql               local 시드 (계정, 셀러, 상품)      #6
│     └ test/java/com/sellement/
│        ├ SellementApiApplicationTests.java   서버 전체가 뜨나 (DB 필요)                       #3
│        ├ SchemaCommentTest.java              모든 테이블·컬럼에 주석이 있나 (DB 필요)          #6
│        ├ ModularityTest.java                 모듈 경계를 지키나 (DB 없음)                     #9
│        ├ common/config/SellementPropertiesTest.java  설정값이 맞게 들어가나 (DB 없음)         #5
│        ├ common/error/BusinessExceptionTest.java     에러 코드·예외 (스프링 없음)             #7
│        └ common/web/TraceIdFilterTest.java           추적 ID 필터 (스프링 없음)               #8
└ web/                                  ── 프론트엔드 (React 19, Vite 8) ──                     #10
   ├ package.json, package-lock.json    라이브러리 목록과 정확한 버전, npm 명령
   ├ vite.config.ts                     개발 서버와 /api·/actuator 프록시
   ├ .env.example → .env.local          프록시 대상 (API_PROXY_TARGET, 커밋 안 함)
   ├ .oxlintrc.json, .prettierrc.json   코드 검사, 코드 모양
   ├ tsconfig*.json                     TypeScript 설정
   ├ index.html                         브라우저가 처음 받는 HTML (<div id="root">)
   └ src/
      ├ main.tsx                        시작점
      ├ app/ (App, router, queryClient, layouts/, NotFoundPage)
      ├ shared/api/ (http.ts, types.ts, useServerHealth.ts)
      ├ shared/components/ServerStatus.tsx
      ├ shop/home/ShopHomePage.tsx
      └ admin/dashboard/AdminHomePage.tsx
```

---

## 2. 처음 세팅: 빈 PC에서 서버가 뜰 때까지

| 순서 | 하는 일 | 파일·명령 | 결과 |
|---|---|---|---|
| 1 | PostgreSQL 18 설치 | (설치 프로그램) | `postgres` 관리자 계정, 포트 5432 |
| 2 | 저장소 받기 | `git clone` | 모든 파일. `.env`는 없다 (커밋 안 했으니까) |
| 3 | DB 계정·DB 만들기 | `psql -U postgres -f deploy/local/create-db.sql` | 계정 `sellement`, DB `sellement`(UTF8). 비밀번호는 실행할 때 입력해서 파일에 안 남는다. 이미 있으면 건너뛴다 |
| 4 | 비밀 값 파일 만들기 | `api/.env.example` → `api/.env`로 복사 | `DB_PASSWORD`에 3의 비밀번호. 이 PC는 8080을 다른 프로그램이 써서 `SERVER_PORT=8081` |
| 5 | 서버 실행 | IntelliJ Gradle 창 → `bootRun` | 3절의 13단계가 일어난다. 테이블은 Flyway가 만든다 |
| 6 | 확인 | `http://localhost:8081/actuator/health` | `{"status":"UP"}` |
| 7 | 프론트 | `web/`에서 `npm install` → `.env.local`에 8081 → `npm run dev` | `http://localhost:5173` "백엔드 연결됨 (UP)" |

**왜 `main` ▶이 아니라 `bootRun`인가:** IntelliJ에서 `main`의 ▶로 실행하면 작업 폴더가 저장소 맨 위가 되어 `api/.env`를 못 찾는다. `bootRun`은 `api/` 폴더에서 실행된다.

더 보기: [01 문서](01-boot-project-setup.md) 9.2절(.env), 9.6절(create-db.sql), 9.7절(bootRun)

---

## 3. 서버가 켜지기까지 (`bootRun`을 누르면)

```
Gradle bootRun → main() → SpringApplication.run()
  → ① 설정 읽기 → ② 빈 찾기 → ③ 자동 설정 → ④ DB 연결 → ⑤ Flyway → ⑥ JPA → ⑦ 보안 → ⑧ MVC → ⑨ Tomcat 시작
```

| 단계 | 무엇이 | 어디서 (파일·줄) | 로그에서 보이는 것 |
|---|---|---|---|
| 1 | Gradle이 컴파일하고 `main`을 부른다 | `api/build.gradle`의 `org.springframework.boot` 플러그인 | `> Task :bootRun` |
| 2 | `SpringApplication.run(SellementApiApplication.class)` | `SellementApiApplication.java` | 스프링 로고 |
| 3 | 프로필 결정: 지정이 없으니 local | `application.yml` `spring.profiles.default: local` | `No active profile set, falling back to 1 default profile: "local"` |
| 4 | 설정 파일 읽기: `application.yml` → `application-local.yml`이 덮어씀 → `.env` 값 추가 | `spring.config.import: optional:file:.env[.properties]` | |
| 5 | 빈 찾기: `com.sellement` 아래의 `@Component`, `@Configuration`, `@RestController`, `@RestControllerAdvice` | `@SpringBootApplication` 안의 `@ComponentScan` | |
| 6 | 설정 객체 만들기: `sellement.order.*` → `OrderProperties` 등 3개, `@Validated`로 검사 | `@ConfigurationPropertiesScan` | 값이 비면 여기서 **실행 실패** |
| 7 | `Clock` 빈 (Asia/Seoul) | `ClockConfig.clock()` | |
| 8 | DB 연결 풀 (HikariCP): `${DB_URL}`, `${DB_USERNAME}`, `${DB_PASSWORD}` | `application.yml` `spring.datasource` ← `.env` | `HikariPool-1 - Start completed.` |
| 9 | **Flyway**: 아직 실행 안 한 SQL 파일을 순서대로 실행 | `db/migration` + (local) `db/seed-local` | `Successfully applied N migrations` 또는 `Schema "public" is up to date` |
| 10 | JPA(Hibernate) 준비. 테이블은 안 건드린다 (`ddl-auto: none`), `open-in-view: false` | `application.yml` `spring.jpa` | `Initialized JPA EntityManagerFactory` |
| 11 | 보안: 아직 우리 설정이 없어서 Boot가 임시 사용자 `user`를 만든다. 모든 주소에 로그인 필요 (health만 열림) | Spring Security 자동 설정 | `Using generated security password: …` |
| 12 | MVC: 컨트롤러 2개(local만), 예외 처리기, 목록 기본 크기 20·최대 100, 필터 등록 (`TraceIdFilter`가 Security보다 앞) | `@Profile("local")`, `spring.data.web.pageable` | |
| 13 | Tomcat 시작 | `server.port: ${SERVER_PORT:8080}` ← `.env`의 8081 | `Tomcat started on port 8081`, `Started SellementApiApplication` |

**어디서 멈추면 무엇이 문제인가**

| 멈춘 곳 | 흔한 원인 |
|---|---|
| 6 | yml의 `sellement.*` 값이 비었다 (`SellementPropertiesTest`가 이 경우를 검사) |
| 8 | `.env`를 못 찾았다(▶로 실행), DB가 꺼져 있다, 비밀번호가 다르다 |
| 9 | 이미 실행한 V 파일을 고쳤다 (체크섬 불일치). V 파일은 고치지 말고 새 번호로 추가한다 |
| 13 | 포트를 다른 프로그램이 쓰고 있다 → `.env`의 `SERVER_PORT` |

**직접 보기:** `bootRun` 후 Run 창을 위에서부터 읽으며 위 표의 로그 줄을 찾는다.

더 보기: [01 문서](01-boot-project-setup.md) 6절(시작점), [02 문서](02-config-profiles.md)(프로필), [빈과 DI](tech/spring-bean-di.md)(자동 설정이 물러나는 조건)

---

## 4. 요청 하나의 여행

예: 브라우저에서 `http://localhost:5173/api/dev/errors/OUT_OF_STOCK` (로그인한 상태)

```
브라우저
  │ GET /api/dev/errors/OUT_OF_STOCK
  ▼
① Vite 개발 서버 (5173)        vite.config.ts proxy: '/api' → http://localhost:8081
  ▼
② Tomcat (8081)
  ▼
③ 필터 체인
  ├ 문자 인코딩 필터 (Boot)
  ├ TraceIdFilter               traceId "a1b2c3d4e5f6" 생성 → MDC, 응답 헤더 X-Trace-Id
  └ Spring Security             로그인 안 했으면 여기서 401로 끝
  ▼
④ DispatcherServlet
  ├ HandlerMapping              "/api/dev/errors/{code}" → ErrorPreviewController.throwError
  └ HandlerAdapter              글자 "OUT_OF_STOCK" → ErrorCode.OUT_OF_STOCK 으로 바꿔 넣는다
  ▼
⑤ ErrorPreviewController.throwError    throw new BusinessException(ErrorCode.OUT_OF_STOCK)
  ▼ (예외가 거꾸로 올라온다)
⑥ ExceptionHandlerExceptionResolver    "BusinessException을 받는 @ExceptionHandler가 누구지?"
  ▼
⑦ GlobalExceptionHandler.handleBusiness → createProblem
     status 409, detail "재고가 부족합니다.", instance "/api/dev/errors/OUT_OF_STOCK",
     code "OUT_OF_STOCK", traceId(MDC에서) "a1b2c3d4e5f6"
  ▼
⑧ JSON으로 바꿔 응답 (application/problem+json)
  ▼
⑨ TraceIdFilter finally         MDC에서 traceId를 지운다 (스레드 재사용 대비)
  ▼
⑩ Vite → 브라우저               (프론트 코드가 불렀다면) axios 인터셉터가 ApiError로 바꾼다
```

| 같은 길, 다른 결과 | 주소 | ⑤에서 | ⑦에서 | 응답 |
|---|---|---|---|---|
| 업무 예외 | `/api/dev/errors/OUT_OF_STOCK` | `BusinessException` | `handleBusiness` | 409, `code: OUT_OF_STOCK` |
| 입력값 검증 실패 | `/api/dev/errors/validation?name=&quantity=0` | 컨트롤러에 들어가기 전 `@Valid` 실패 | `handleMethodArgumentNotValid` | 400, `errors` 2개 |
| 예상 못 한 오류 | `/api/dev/errors/unexpected` | `IllegalStateException` | `handleUnexpected` → `log.error` (로그에 `[a1b2c3d4e5f6]`) | 500, 정해진 문구만 (원인은 로그에만) |
| 목록 | `/api/dev/page?page=1&size=3` | `Pageable`을 받아 `PageResponse` 반환 | (예외 없음) | 200, `content`, `page`, `size`, `totalElements`, `totalPages` |
| 로그인 안 함 | 아무 주소 | (③ Security에서 끝) | | 401, 헤더 `X-Trace-Id`는 있다 |

**같은 ID가 세 곳에:** 응답 본문 `traceId` = 응답 헤더 `X-Trace-Id` = 로그 줄의 `[ID]`. 문의가 오면 이 값으로 로그를 찾는다.

**직접 보기:** `TraceIdFilter`의 `filterChain.doFilter` 줄, `ErrorPreviewController.throwError`, `GlobalExceptionHandler.createProblem`에 중단점 → `bootRun` 우클릭 Debug → 주소 호출 → Frames 창에서 ③→④→⑤→⑥→⑦ 순서를 본다.

더 보기: [04 문서](04-error-response.md)(에러 응답), [05 문서](05-trace-logging.md)(추적 ID), [Spring MVC 흐름](tech/spring-mvc-flow.md), [서블릿 필터와 MDC](tech/servlet-filter-mdc.md)

---

## 5. 설정값의 흐름: yml 한 줄이 자바 객체가 되기까지

```
application.yml                         sellement.order.payment-expiry: 30m
   ▼ (local 프로필이면)
application-local.yml                   sellement.order.payment-expiry: 3m     ← 덮어쓴다
   ▼ @ConfigurationPropertiesScan
OrderProperties(record)                 paymentExpiry = Duration.ofMinutes(3)
   ▼ @Validated (@NotNull)              비었으면 서버가 안 뜬다
빈으로 등록
   ▼ 생성자 주입 (M3부터)
미결제 주문 만료 스케줄러가 order.paymentExpiry()를 쓴다
```

| 키 (`sellement.*`) | 실제 값 (`application.yml`) | local | 받는 record | 쓸 곳 (M3~) |
|---|---|---|---|---|
| `order.payment-expiry` | 30m | 3m | `OrderProperties` | 미결제 주문 만료 |
| `order.auto-confirm-after` | 7d | 5m | `OrderProperties` | 자동 구매확정 |
| `order.auto-confirm-cron`, `expire-cron` | 매일 01:00 / 10분마다 | 매분 | `OrderProperties` | 스케줄러 실행 시각 |
| `auth.max-login-failures` | 5 | (같음) | `AuthProperties` | 로그인 잠금 |
| `auth.buyer-lock-duration` | 30m | 1m | `AuthProperties` | 구매자 잠금 해제 |
| `settlement.rounding-mode` | HALF_UP | (같음) | `SettlementProperties` | 수수료 반올림 |
| `settlement.allow-future-base-date` | false | true | `SettlementProperties` | 미래 날짜 정산 배치 |
| `settlement.batch-cron` | 매일 02:00 | 매분 | `SettlementProperties` | 정산 배치 |

**업무 설정이 아닌 설정 (`application.yml`)**

| 키 | 값 | 이유 |
|---|---|---|
| `spring.profiles.default` | local | 아무것도 지정 안 하면 local |
| `spring.config.import` | `optional:file:.env[.properties]` | 비밀 값을 시스템 환경변수 없이 파일에서 |
| `spring.datasource.*` | `${DB_URL}` 등 | `.env`(내 PC) 또는 환경변수(CI)에서 |
| `spring.jpa.hibernate.ddl-auto` | none | 테이블은 Flyway만 만든다 |
| `spring.jpa.open-in-view` | false | DB 연결을 응답 끝까지 붙잡지 않는다 |
| `spring.data.web.pageable` | 기본 20, 최대 100 | 목록 API의 size |
| `server.port` | `${SERVER_PORT:8080}` | `.env`에 없으면 8080 |
| `logging.pattern.correlation` | `[%X{traceId:-}] ` | 로그 한 줄마다 추적 ID |
| (local) `spring.flyway.locations` | `db/migration`, `db/seed-local` | local에서만 시드 데이터 |
| (local) `logging.level.org.hibernate.SQL` | debug | 실행되는 SQL을 로그로 |

**`Clock`:** 코드에서 `LocalDateTime.now()`를 직접 부르지 않고 `ClockConfig`가 만든 `Clock`을 주입받는다. 테스트에서 시각을 고정해 "7일 뒤" 같은 규칙을 검사하기 위해서다.

더 보기: [02 문서](02-config-profiles.md), [제네릭과 record](tech/java-generics-record.md)

---

## 6. DB의 흐름: SQL 파일이 테이블이 되기까지

```
deploy/local/create-db.sql (사람이 한 번)    계정 sellement, DB sellement
   ▼
서버 시작 → Flyway
   ├ flyway_schema_history 표를 본다: "어디까지 실행했지?"
   ├ V1__auth.sql ~ V6__settlement.sql    처음이면 순서대로, 이미 했으면 건너뜀
   ├ R__comment_flyway_schema_history.sql  R 파일: 내용이 바뀌면 다시 실행
   └ (local만) R__seed_local_data.sql      계정·셀러·상품
   ▼
테이블 15개 + 제약 + 인덱스 + 한글 주석
```

| 파일 | 모듈 | 테이블 | 눈여겨볼 제약 |
|---|---|---|---|
| `V1__auth.sql` | auth | `admin_users`, `buyers` | 로그인 아이디 유니크 |
| `V2__seller.sql` | seller | `sellers`, `commission_policies`, `holidays` | **배제 제약:** 같은 셀러의 수수료 기간이 겹치면 DB가 거부 (`btree_gist` 확장) |
| `V3__catalog.sql` | catalog | `products` | |
| `V4__order.sql` | order | `cart_items`, `orders`, `order_items` | **부분 인덱스:** 정산 대상(`CONFIRMED`), 자동 구매확정 대상(`PENDING_CONFIRM`)만 |
| `V5__payment.sql` | payment | `payments`, `payment_cancels` | 확인필요(`UNKNOWN`) 결제만 인덱스 |
| `V6__settlement.sql` | settlement | `settlement_batch_runs`, `settlements`, `settlement_items`, `settlement_batch_errors` | **이중 정산 방지:** `settlement_items.order_item_id` 유니크. **배치 동시 실행 방지:** `RUNNING`인 배치는 하나만 (부분 유니크 인덱스) |

**규칙 3가지**
1. 테이블은 Flyway로만 만든다. Hibernate는 테이블을 건드리지 않는다 (`ddl-auto: none`).
2. 모든 테이블·컬럼에 한글 `COMMENT ON`. 상태 컬럼은 가능한 값까지 적는다 (`SchemaCommentTest`가 검사).
3. 이미 실행한 V 파일은 고치지 않는다. 바꿀 게 있으면 `V7__…`를 새로 만든다.

**시드 계정 (내 PC DB 전용):** 백오피스 `admin`·`ops`, 구매자 `buyer`. 비밀번호는 BCrypt 해시로 저장되어 있다. 로그인은 M3 보안 설정 후 가능.

**직접 보기:** IntelliJ Database 창(또는 `psql`)에서 `sellement` DB → `flyway_schema_history` 표를 열어 실행 기록을 본다. 테이블에 마우스를 올리면 한글 주석이 보인다.

더 보기: [03 문서](03-flyway-schema.md), 설계 문서 [04-erd.md](../04-erd.md)

---

## 7. 테스트의 흐름: 테스트 6종이 각각 무엇을 지키나

| 테스트 | 지키는 것 | 무엇을 띄우나 | DB |
|---|---|---|---|
| `BusinessExceptionTest` | 에러 코드의 상태·메시지, 예외 생성 | 없음 (순수 Java) | 불필요 |
| `TraceIdFilterTest` | 추적 ID가 MDC·헤더에 같게, 끝나면 지움, 예외에도 지움 | 필터 객체 하나 + 가짜 요청 | 불필요 |
| `ModularityTest` | 다른 모듈 내부를 안 씀, 순환 의존 없음 + 모듈 그림 생성 | 클래스 파일만 읽음 (Modulith) | 불필요 |
| `SellementPropertiesTest` | yml 값이 record에 맞게, local이 덮어씀, 필수값이 비면 실패 | 설정 클래스만 | 불필요 |
| `SellementApiApplicationTests` (`contextLoads`) | 서버 전체가 뜬다 (3절 1~12단계) | 스프링 전체 | **필요** |
| `SchemaCommentTest` | 모든 테이블·컬럼에 주석 | 스프링 전체 (Flyway까지 실행된 DB) | **필요** |

| 어디서 돌리나 | 어떻게 | DB |
|---|---|---|
| 내 PC | IntelliJ `src/test/java` 우클릭 → Run, 또는 파일별 ▶ | 설치한 PostgreSQL (`.env`) |
| CI | PR마다 `./gradlew test` (9절) | CI가 띄운 PostgreSQL 18 컨테이너 |

더 보기: [테스트의 종류](tech/testing.md), [06 문서](06-module-boundary.md)(모듈 경계), [08 문서](08-ci.md)(CI)

---

## 8. 프론트의 흐름: 화면 → 프록시 → 백엔드

```
index.html <div id="root">
   ▼
main.tsx            Ant Design 기본 스타일 + <App />
   ▼
app/App.tsx         ConfigProvider(한국어) → AntApp → QueryClientProvider → RouterProvider
   ▼
app/router.tsx      /       → /shop 으로 이동
                    /shop   → ShopLayout(위 메뉴)  → <Outlet/> 자리에 ShopHomePage
                    /admin  → AdminLayout(왼쪽 메뉴) → <Outlet/> 자리에 AdminHomePage
                    그 외   → NotFoundPage
   ▼
ShopHomePage → ServerStatus → useServerHealth()  (TanStack Query 훅)
   ▼
shared/api/http.ts  axios: GET /actuator/health  (실패하면 인터셉터가 ApiError로)
   ▼
vite.config.ts      proxy '/actuator' → API_PROXY_TARGET (web/.env.local, 기본 8080)
   ▼
백엔드 4절의 ①~⑨  → {"status":"UP"} → 초록색 "백엔드 연결됨 (UP)"
```

| 백엔드에서 본 것 | 프론트에서 같은 생각 |
|---|---|
| `GlobalExceptionHandler` 한 곳에서 모든 예외 → ProblemDetail | axios 인터셉터 한 곳에서 모든 실패 → `ApiError` |
| ProblemDetail의 `code`, `traceId`, `errors`, `detail` | `error.code`, `error.traceId`, `error.fieldErrors`, `error.message` |
| `@Profile("local")`로 확인용 주소 | `ServerStatus`로 확인용 화면 |

**프록시를 쓰는 이유:** 브라우저 입장에서 화면(5173)과 API(5173/api)가 같은 사이트라서 세션·CSRF 쿠키가 그대로 오가고, 백엔드에 CORS 설정이 필요 없다. 배포 때는 Nginx가 같은 일을 한다.

더 보기: [07 문서](07-web-setup.md), `web/README.md`

---

## 9. 코드가 develop에 들어가기까지

```
① git switch develop → git pull               최신 develop
② git switch -c feature/{번호}-{요약}         작업 브랜치
③ 코드 수정 → git add (골라서) → git commit   코드와 문서는 커밋을 나눈다
④ git push -u origin feature/…
⑤ gh pr create --base develop                 본문에 Closes #번호
⑥ GitHub Actions (자동)
   ├ api-ci: changes → (api/가 바뀌었으면) api-test
   │         PostgreSQL 18 컨테이너 + JDK 21 → ./gradlew test   (7절의 테스트 6종 전부)
   └ web-ci: changes → (web/이 바뀌었으면) web-build
             Node 22 → npm ci → lint → format:check → build
⑦ 브랜치 보호: api-test, web-build가 통과(또는 건너뜀)해야 merge 버튼이 열린다
⑧ 사용자가 웹에서 Squash and merge → 이슈 자동 닫힘, 원격 브랜치 자동 삭제
⑨ git switch develop → git pull → git branch -D feature/…
```

| 보호 규칙 (develop, main) | 값 |
|---|---|
| PR로만 merge | 켬 |
| 필수 체크 | `api-test`, `web-build` (GitHub Actions에서 온 것만) |
| 관리자도 적용 | 켬 (저장소 주인도 CI가 실패하면 merge 불가) |
| 대화(리뷰 댓글) 해결 필수 | 켬 |
| force push, 브랜치 삭제 | 금지 |

더 보기: [Git과 PR](tech/git-pr-flow.md), [08 문서](08-ci.md), 설계 문서 [08-dev-process.md](../08-dev-process.md) 2·3·5·6·11절

---

## 10. 이슈별로 만든 파일

| 이슈 | 만든·바꾼 파일 | 핵심 | 학습 문서 |
|---|---|---|---|
| #3 프로젝트 생성 | `api/` 골격, `build.gradle`, `SellementApiApplication`, 모듈 `package-info.java` 8개, `.env.example`, `.editorconfig`, `.gitattributes`, `.gitignore`, 이슈·PR 양식 | Boot 4.2, `.env`로 DB 연결, 포트를 `SERVER_PORT`로 | [01](01-boot-project-setup.md) |
| #5 설정값 구성 | `application.yml`, `application-local.yml`, `OrderProperties`, `AuthProperties`, `SettlementProperties`, `ClockConfig`, `SellementPropertiesTest` | 업무 규칙 값은 yml, local은 줄인 값, record + `@Validated` | [02](02-config-profiles.md) |
| #4 로컬 DB 세팅 | `deploy/local/create-db.sql`, 개발 프로세스 문서 9절 | 비밀번호는 실행 때 입력, 다시 실행해도 안전 | [01](01-boot-project-setup.md) 9.6 |
| #6 Flyway 초기 스키마 | `V1`~`V6`, `R__comment_flyway_schema_history`, `R__seed_local_data`, `SchemaCommentTest` | 테이블 15개, DB 제약으로 돈 지키기, 주석 검사 | [03](03-flyway-schema.md) |
| #7 공통 에러 응답 | `ErrorCode`, `BusinessException`, `GlobalExceptionHandler`, `PageResponse`, 확인용 컨트롤러 2개, `BusinessExceptionTest` | 모든 에러 → ProblemDetail + `code` | [04](04-error-response.md) |
| #8 요청 추적 ID | `TraceIdFilter`, `logging.pattern.correlation`, `TraceIdFilterTest` | 로그·헤더·에러 응답에 같은 ID | [05](05-trace-logging.md) |
| #9 모듈 경계 검사 | `build.gradle`(Modulith), `common/package-info.java`(열린 모듈), `ModularityTest` | 모듈 규칙을 테스트로 | [06](06-module-boundary.md) |
| #10 React 프로젝트 | `web/` 전체 | 라우터·레이아웃, axios `ApiError`, 프록시 | [07](07-web-setup.md) |
| #11 CI | `.github/workflows/api-ci.yml`, `web-ci.yml`, 브랜치 보호 필수 체크 | PR마다 자동 검사 | [08](08-ci.md) |

---

## 11. 직접 따라가 보기 (추천 순서)

| 순서 | 할 일 | 보는 것 |
|---|---|---|
| 1 | `api/build.gradle`을 연다 | 어떤 라이브러리를 쓰는지 (`implementation` = 실행에 필요, `testImplementation` = 테스트에만) |
| 2 | `application.yml` → `application-local.yml` → `api/.env` 순서로 연다 | 5절 표의 값들이 어디 있는지 |
| 3 | `bootRun` → Run 창을 위에서부터 읽기 | 3절 13단계의 로그 |
| 4 | Database 창에서 `flyway_schema_history`, `commission_policies` 주석 | 6절 |
| 5 | 브라우저: `/actuator/health` → `/api/dev/errors/OUT_OF_STOCK`(로그인 `user`) → `/unexpected` | 4절 표. F12 Network에서 `X-Trace-Id`, Run 창에서 같은 ID 검색 |
| 6 | 4절의 중단점 3곳 + Debug | 요청이 필터 → 컨트롤러 → 처리기로 가는 Frames |
| 7 | `src/test/java` 우클릭 → Run | 7절 테스트 6종 통과 |
| 8 | `npm run dev` → `/shop`, `/admin`, `/abc` | 8절. 백엔드를 끄면 "연결 실패" |
| 9 | GitHub → Actions 탭 → 최근 실행 | 9절 ⑥의 단계별 로그 |
| 10 | 직접 작은 수정: `application-local.yml`의 `payment-expiry`를 `4m`으로 → `SellementPropertiesTest` ▶ | 실패한다 (테스트는 3m을 기대). 값과 테스트가 이어져 있다는 것. 확인 후 되돌린다 |

---

## 12. 아직 없는 것 (M3부터 생긴다)

| 없는 것 | 지금은 | 언제 |
|---|---|---|
| 우리 보안 설정 (`SecurityFilterChain` 2개, JSON 로그인) | Boot 임시 사용자 `user` | M3 auth |
| 401 → 로그인 화면 이동 (프론트) | `ApiError(401)`만 | M3 auth |
| 엔티티, 리포지토리, 서비스, Facade | 모듈 폴더에 `package-info.java`만 | M3 각 모듈 |
| Facade 공개 창구 (`@NamedInterface("application")`) | 규칙만 문서에 | 다른 모듈이 Facade를 처음 쓸 때 |
| 업무 화면 | 확인용 첫 화면만 | M3 |
| 배포용 프로필, JSON 로그, Docker, Nginx | local만 | M5 배포 |
