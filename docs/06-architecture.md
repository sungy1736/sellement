# 06. 상세 아키텍처

| 항목 | 내용 |
|---|---|
| 상태 | 초안 (2026-12-09) |
| 기준 | [01-planning.md](01-planning.md) 4절(큰 그림), [03-business-rules.md](03-business-rules.md), [04-erd.md](04-erd.md), [05-api.md](05-api.md) |
| 용도 | "코드를 어디에 어떻게 둘지"를 정한다. 구현하면서 바뀌면 이 문서를 먼저 고친다 |

---

## 1. 실행 구성

```mermaid
flowchart LR
    U[브라우저] -->|:80| NG[Nginx]
    NG -->|/ , /shop/*, /admin/*| WEB[React 빌드 파일]
    NG -->|/api/*| API[Spring Boot :8080]
    API --> DB[(PostgreSQL :5432)]
    API -->|HTTPS| TOSS[토스페이먼츠 테스트 API]
```

| 환경 | 구성 |
|---|---|
| local | Docker Compose로 PostgreSQL만 띄운다. API는 IDE에서 실행, 프론트는 Vite 개발 서버(`/api`를 8080으로 프록시) |
| prod (EC2) | Docker Compose로 Nginx + API + PostgreSQL을 띄운다. 이미지는 GitHub Actions가 GHCR에 올린다 |

- 프론트와 API가 Nginx 뒤에서 **같은 주소**를 쓰므로 CORS 설정이 필요 없다. 세션 쿠키도 그대로 동작한다.

---

## 2. 백엔드 패키지 구조

### 2.1 최상위: 모듈 = 패키지

```
com.sellement
├ SellementApiApplication.java
├ common        공통 (설정, 에러, 보안, 페이징, 시간)
├ auth          로그인, 계정 (admin_users, buyers)
├ seller        셀러, 수수료 정책, 휴일, 영업일 계산
├ catalog       상품, 재고
├ order         장바구니, 주문, 주문 항목, 구매확정
├ payment       결제 승인·취소, PaymentGateway
├ settlement    정산 배치, 정산, 확정·지급
└ dashboard     대시보드 조회 (읽기 전용)
```

### 2.2 모듈 안: 4개 계층

모든 모듈이 같은 모양을 가진다. 어느 모듈을 열어도 같은 자리에 같은 종류의 코드가 있다.

```
com.sellement.order
├ api                   외부(HTTP)와 만나는 곳
│  ├ ShopOrderController.java        /api/shop/orders
│  ├ AdminOrderController.java       /api/admin/orders
│  └ dto/                            요청·응답 DTO (record)
├ application           유스케이스 (트랜잭션 경계)
│  ├ OrderService.java               주문 생성
│  ├ PurchaseConfirmService.java     구매확정
│  ├ AutoConfirmScheduler.java       자동 구매확정 스케줄러
│  └ OrderFacade.java                ★ 다른 모듈에 공개하는 입구
├ domain                업무 규칙과 데이터
│  ├ Order.java, OrderItem.java      엔티티 (상태 변경 메서드 포함)
│  ├ OrderStatus.java, OrderItemStatus.java
│  ├ OrderRepository.java
│  └ OrderNumberGenerator.java
└ infra                 (필요한 모듈만) 외부 시스템 연동
```

| 계층 | 하는 일 | 하지 않는 일 |
|---|---|---|
| `api` | 요청 검증(Bean Validation), DTO ↔ 서비스 호출, HTTP 상태 결정 | 업무 판단, 트랜잭션 |
| `application` | 유스케이스 순서 조립, `@Transactional`, 이벤트 발행 | 계산 규칙 자체 (도메인에 위임) |
| `domain` | 엔티티의 상태 변경 규칙, 계산 (예: `orderItem.cancel(qty)`, `SettlementCalculator`) | 다른 모듈 호출, HTTP |
| `infra` | 외부 API 클라이언트 (토스) | 업무 판단 |

**상태 변경은 엔티티 메서드로만 한다.** setter를 열지 않고 `orderItem.confirm(date, expectedDate)`처럼 이름 있는 메서드로 바꾼다. 규칙 위반이면 메서드 안에서 예외를 던진다. 그래서 "구매확정된 항목은 취소할 수 없다" 같은 규칙이 한 곳에만 있다.

### 2.3 모듈 경계 규칙

| 규칙 | 내용 |
|---|---|
| MOD-R1 | 다른 모듈은 `application.{Module}Facade`와 이벤트만 쓸 수 있다. 다른 모듈의 `domain`, `infra`, `api`는 import하지 않는다 |
| MOD-R2 | Facade는 엔티티가 아니라 DTO(record)를 돌려준다. 다른 모듈이 엔티티를 바꾸는 일을 막는다 |
| MOD-R3 | 엔티티 연관관계(`@ManyToOne` 등)는 같은 모듈 안에서만 쓴다. 다른 모듈은 `Long sellerId`처럼 ID로 가진다 (04 1절) |
| MOD-R4 | 모듈 의존은 한 방향만 허용한다. 순환 의존 금지 |
| MOD-R5 | 위 규칙은 테스트로 자동 검사한다 (2.5) |

### 2.4 모듈 의존 방향

```mermaid
flowchart TB
    payment --> order
    payment --> catalog
    settlement --> order
    settlement --> seller
    order --> catalog
    order --> seller
    catalog --> seller
    dashboard -.->|읽기 전용 조회| DB[(DB)]
    auth
    common
```

| 의존 | 이유 |
|---|---|
| order → catalog | 주문 생성 시 상품 가격·재고 확인 |
| order → seller | 구매확정 시 정산 예정일 계산 (영업일, D+n) |
| catalog → seller | 정지된 셀러의 상품 숨기기 |
| payment → order | 승인 전 주문 금액 확인, 취소 시 항목 잠금·수량 확인 |
| payment → catalog | 승인 시 재고 차감, 취소 시 복구 |
| settlement → order | 정산 대상 구매확정 항목 조회 |
| settlement → seller | 수수료율 조회 |

- **결제 완료 → 주문 상태 변경**은 payment가 order를 직접 부르지 않고 **이벤트**로 알린다 (3절). payment가 order의 상태 규칙을 몰라도 되게 하기 위해서다.
- **dashboard**는 예외적으로 여러 테이블을 SQL로 직접 읽는다 (읽기 전용, `JdbcTemplate`). 집계 조회를 모듈마다 나눠 부르면 느리고 복잡해지기 때문이다. 쓰기는 하지 않는다.
- auth와 common은 다른 업무 모듈에 의존하지 않는다.

### 2.5 경계 자동 검사: Spring Modulith

Spring 공식 프로젝트인 Spring Modulith(2.2, Boot 4.2와 짝)로 검사한다. 테스트 한 줄로 MOD-R1, R4 위반(다른 모듈 내부 import, 순환 의존)을 잡는다. 스프링을 띄우지 않고 클래스의 import 관계만 읽어서 DB 없이 돈다 (`api/src/test/java/com/sellement/ModularityTest.java`).

```java
@Test
void 모듈_경계를_지킨다() {
    ApplicationModules.of(SellementApiApplication.class).verify();
}
```

| 항목 | 내용 |
|---|---|
| 모듈 | `com.sellement` 바로 아래 패키지 하나 = 모듈 하나 |
| 기본 공개 범위 | 모듈의 **맨 위 패키지만** 다른 모듈에 공개된다. 그 아래(`application`, `domain` 등)는 내부로 본다 |
| common | `@ApplicationModule(type = OPEN)`: 열린 모듈. 하위 패키지까지 모든 모듈이 쓴다 (`common/package-info.java`) |
| Facade 공개 | 각 모듈의 `application` 패키지에 `@NamedInterface("application")`를 붙여 공개 창구로 정한다. 다른 모듈이 Facade를 처음 쓸 때(M3) 붙인다. `application` 안의 Facade·DTO만 두고 내부용 서비스는 `application` 아래 다른 패키지에 둘지는 그때 정한다 |
| 의존성 | 검사 도구(`spring-modulith-starter-test`, `-docs`)는 테스트에만. 표시용 어노테이션(`spring-modulith-api`)만 `compileOnly` (실행 때는 필요 없다) |

모듈 구조 문서(다이어그램)도 자동으로 만들어 준다 (`api/build/spring-modulith-docs/`). 면접에서 "모듈형 모놀리스의 경계를 어떻게 지켰나요?"에 대한 근거가 된다.

### 2.6 common 패키지

```
com.sellement.common
├ config        JPA Auditing, Jackson(날짜 형식), 스케줄러, Clock
├ error         ErrorCode(enum), BusinessException, GlobalExceptionHandler(→ ProblemDetail)
├ security      SecurityFilterChain 2개, 로그인 핸들러, 현재 사용자 조회
├ web           PageResponse, TraceIdFilter (요청 추적 ID → MDC)
└ time          BusinessClock (현재 시각 제공, 테스트에서 고정)
```

- **에러 처리:** 모든 업무 예외는 `BusinessException(ErrorCode)` 하나로 던진다. `ErrorCode`에 HTTP 상태와 기본 메시지가 있다 (05 4절 목록과 1:1). `GlobalExceptionHandler`가 ProblemDetail로 바꾼다.
- **시간:** 코드에서 `LocalDate.now()`를 직접 부르지 않고 주입받은 `Clock`을 쓴다. 테스트에서 "오늘"을 고정할 수 있어야 영업일·자동 구매확정을 검증할 수 있다.

---

## 3. 이벤트

| 이벤트 | 발행 | 구독 | 처리 시점 | 하는 일 |
|---|---|---|---|---|
| `PaymentApprovedEvent` | payment | order | 같은 트랜잭션 (`@EventListener`) | 주문 `PAID`, 항목 `PENDING_CONFIRM`, `paid_at` 기록 |
| `PaymentApprovedEvent` | payment | order (장바구니) | 커밋 후 (`@TransactionalEventListener(AFTER_COMMIT)`) | 주문한 상품을 장바구니에서 빼기 (FR-ORD-16) |
| `PaymentFailedEvent` | payment | order | 같은 트랜잭션 | 주문 `FAILED` |

**처리 시점을 나눈 기준**
- **결제와 같이 성공·실패해야 하는 것**(주문 상태)은 같은 트랜잭션에서 처리한다. 결제는 됐는데 주문이 결제대기로 남는 일을 막는다.
- **실패해도 괜찮은 부가 작업**(장바구니 정리)은 커밋 후에 처리한다. 장바구니 정리가 실패해도 결제는 유지된다.
- 이벤트 클래스는 발행하는 모듈의 최상위 패키지에 둔다 (예: `com.sellement.payment.PaymentApprovedEvent`). 다른 모듈이 구독할 수 있도록 공개한 것이다.

---

## 4. 주요 흐름과 트랜잭션

### 4.1 결제 승인 (S-15)

**외부 API를 호출하는 동안 DB 트랜잭션을 잡고 있지 않는다.** 토스가 느리면 DB 커넥션이 묶여 다른 요청까지 멈추기 때문이다. 그래서 트랜잭션을 세 개로 나눈다.

```mermaid
sequenceDiagram
    participant C as PaymentController
    participant S as PaymentConfirmService
    participant O as OrderFacade
    participant K as CatalogFacade
    participant G as PaymentGateway(Toss)
    participant DB as DB

    C->>S: confirm(paymentKey, orderNumber, amount)
    rect rgb(235, 245, 255)
    Note over S,DB: 트랜잭션 1
    S->>O: 주문 조회 (결제대기, 내 주문, 금액 확인)
    S->>K: 재고 조건부 차감
    S->>DB: 결제 REQUESTED 저장
    end
    S->>G: 승인 API 호출 (트랜잭션 밖, 타임아웃)
    rect rgb(235, 255, 235)
    Note over S,DB: 트랜잭션 2
    S->>DB: 결제 DONE / FAILED / UNKNOWN 저장
    S-->>O: PaymentApprovedEvent → 주문 PAID
    end
    opt 승인 실패
        Note over S,DB: 트랜잭션 3: 재고 복구
    end
    S-->>C: 결과
```

| 장애 지점 | 결과 | 복구 |
|---|---|---|
| 트랜잭션 1 실패 | 아무것도 바뀌지 않음 | 없음 |
| 토스 호출 중 타임아웃 | 결제 `UNKNOWN` | 즉시 조회 → 안 되면 10분마다 재확인 스케줄러 (PAY-R3) |
| 토스는 승인했는데 서버가 트랜잭션 2 전에 죽음 | 결제 `REQUESTED`로 남음 | 재확인 스케줄러가 생성 후 5분 지난 `REQUESTED`도 조회해 반영 |

### 4.2 항목 취소 (A-19)

취소는 **같은 항목에 대한 동시 취소를 막아야** 하므로, 항목 행을 잠근 채로 토스 취소를 호출한다. 토스 호출 시간만큼 잠금이 유지되는 대신, 같은 항목에만 영향이 있고 취소는 OPS만 하므로 빈도가 낮다.

```
[트랜잭션]
  1. order_items 행 잠금 (SELECT ... FOR UPDATE)
  2. 상태·취소 가능 수량 확인 (엔티티 메서드)
  3. 토스 부분취소 호출 (타임아웃 10초)
  4. payment_cancels 저장, 항목·결제 상태 갱신, 재고 복구
[커밋]
```

토스 취소가 실패하면 예외로 롤백되어 내부 데이터는 바뀌지 않는다. 토스는 취소했는데 4번에서 실패하는 경우는 확장 2(대사)에서 찾아낸다.

### 4.3 구매확정 (S-14, A-20, 자동)

```
[트랜잭션]
  1. order_items 행 잠금
  2. orderItem.confirm(오늘, 정산예정일)   ← 확정대기가 아니면 예외
     정산예정일 = SellerFacade.calculateSettlementDate(sellerId, 오늘)
[커밋]
```

자동 구매확정 스케줄러는 대상 항목을 **한 건씩 별도 트랜잭션**으로 확정한다. 한 건이 실패(예: 동시에 취소됨)해도 나머지는 진행된다.

### 4.4 정산 배치 (A-29, 스케줄러)

```mermaid
sequenceDiagram
    participant J as SettlementBatchService
    participant O as OrderFacade
    participant S as SellerFacade
    participant DB as DB

    J->>DB: batch_run RUNNING 저장 (부분 유니크 인덱스로 중복 실행 차단)
    J->>O: 정산 대상 항목 조회 (CONFIRMED, 예정일 ≤ D, 정산 항목 없음)
    loop 셀러별
        J->>S: 구매확정일별 수수료율 조회
        J->>J: SettlementCalculator로 항목별 계산
        J->>DB: settlements / settlement_items 저장 (셀러 단위 트랜잭션)
    end
    J->>DB: batch_run SUCCESS / PARTIAL / FAILED, 건수 기록
```

- **셀러 단위로 트랜잭션을 나눈다.** 한 셀러에서 오류가 나도 다른 셀러 정산은 만들어진다.
- 계산은 순수 자바 클래스 `SettlementCalculator`가 한다. DB·스프링 없이 단위 테스트할 수 있다 (03 2.3 예시 = 테스트 케이스).
- 데이터가 많아지면 확장 3에서 청크 처리(Spring Batch 등)로 바꾼다.

---

## 5. 외부 연동: PaymentGateway

```
com.sellement.payment
├ application
│  └ PaymentGateway.java          인터페이스 (approve, cancel, getPayment)
└ infra
   ├ toss/TossPaymentGateway.java  토스 구현 (RestClient)
   ├ toss/TossProperties.java      키, URL, 타임아웃 (@ConfigurationProperties)
   └ fake/FakePaymentGateway.java  가짜 구현 (local 테스트용)
```

| 항목 | 내용 |
|---|---|
| HTTP 클라이언트 | Spring 6의 `RestClient` |
| 인증 | 시크릿 키를 Basic 인증 헤더로 (환경 변수에서 주입) |
| 타임아웃 | 연결 3초, 응답 10초 (설정값) |
| 멱등 키 | 승인 요청에 `Idempotency-Key` 헤더 (PAY-R2) |
| 에러 변환 | 토스 에러 응답 → `PAYMENT_REJECTED`, `PG_CANCEL_REJECTED` / 네트워크 오류·5xx → `PG_UNAVAILABLE` |
| 호출 로그 | AOP로 요청·응답·소요 시간을 로그에 남긴다 (확장 2에서 DB 저장) |

**FakePaymentGateway:** `fake-pg` 프로필에서 토스 대신 쓰는 가짜 구현이다. 항상 승인하거나, 설정에 따라 실패·타임아웃을 흉내 낸다.
- 토스 키 없이도 개발을 시작할 수 있다 (토스 키 발급 확인 전).
- 타임아웃·실패 같은 상황을 일부러 만들어 테스트할 수 있다.
- 인터페이스로 분리한 효과를 직접 보여주는 예시가 된다.

---

## 6. 보안 구성

```
SecurityFilterChain #1  securityMatcher("/api/shop/**")
  - 공개: signup, login, login-id/availability, GET products
  - 나머지: ROLE_BUYER
  - 사용자 조회: BuyerUserDetailsService (buyers 테이블)

SecurityFilterChain #2  securityMatcher("/api/admin/**")
  - 공개: login
  - users, holidays: ROLE_ADMIN
  - 나머지: ROLE_ADMIN 또는 ROLE_OPS
  - 사용자 조회: AdminUserDetailsService (admin_users 테이블)
```

| 항목 | 내용 |
|---|---|
| 로그인 방식 | JSON 로그인 API → 인증 성공 시 세션에 SecurityContext 저장 |
| 비밀번호 | BCrypt |
| 잠금 | 로그인 실패·성공 이벤트를 받아 실패 횟수·잠금 처리 (ACC-R2, R3) |
| CSRF | `CookieCsrfTokenRepository` (`XSRF-TOKEN` 쿠키 → `X-XSRF-TOKEN` 헤더) |
| 인증 실패 응답 | 로그인 페이지로 리다이렉트하지 않고 401 ProblemDetail (API 서버이므로) |
| 남의 주문 | 서비스에서 `buyerId` 조건으로 조회 → 없으면 404 (FR-AUTH-11) |

---

## 7. 설정과 프로필

```
src/main/resources
├ application.yml          공통
├ application-local.yml    로컬 (짧은 시간 설정, SQL 로그)
└ application-{배포}.yml   서버 배포용 (AWS·Docker 구축 때 추가, 환경 변수로 비밀 정보 주입)
db/migration                스키마 (모든 환경)
├ V1__create_auth.sql
├ V2__create_seller.sql
└ ...
db/seed-local               시드 데이터 (local 프로필에서만 Flyway 경로에 추가)
└ R__seed_local_data.sql
```

- 프로필을 지정하지 않으면 `local`로 실행한다 (`spring.profiles.default: local`).
- 개발 단계에서는 `local` 프로필만 쓴다. 서버 배포용 프로필은 AWS·Docker를 구축할 때 만든다 (이름도 그때 정한다).
- `application.yml`에 업무 규칙의 실제 값을 두고, `application-local.yml`은 바꿀 값만 덮어쓴다.
- 업무 설정값은 모듈별 `@ConfigurationProperties` record로 묶어 타입 있는 객체로 쓴다 (03 6절 CFG). 값이 비거나 틀리면 앱이 뜨지 않는다 (`@Validated`).
- 현재 시각은 `Clock` 빈(Asia/Seoul)으로 주입받는다. `now()`를 직접 부르지 않는다.

| 설정 클래스 | prefix | 위치 |
|---|---|---|
| `OrderProperties` | `sellement.order` | `order.application` |
| `AuthProperties` | `sellement.auth` | `auth.application` |
| `SettlementProperties` | `sellement.settlement` | `settlement.application` |
| `ClockConfig` | - | `common.config` |

```yaml
sellement:
  order:
    payment-expiry: 30m          # CFG-01 (local: 3m)
    auto-confirm-after: 7d       # CFG-02 (local: 5m)
    auto-confirm-cron: "0 0 1 * * *"   # CFG-03 (local: 매분)
    expire-cron: "0 */10 * * * *"      # CFG-03 (local: 매분)
  auth:
    max-login-failures: 5        # ACC-R2
    buyer-lock-duration: 30m     # CFG-04 (local: 1m)
  settlement:
    rounding-mode: HALF_UP       # CFG-05
    allow-future-base-date: false  # local: true (FR-STL-12)
    batch-cron: "0 0 2 * * *"    # CFG-03 (local: 매분)
toss:
  secret-key: ${TOSS_SECRET_KEY}   # 저장소에 올리지 않음 (NFR-06)
  base-url: https://api.tosspayments.com
```

---

## 8. 프론트엔드 구조 (`web/`)

하나의 React 앱에서 구매자 화면과 백오피스 화면을 경로로 나눈다. 저장소·빌드·배포가 하나로 끝난다.

```
src
├ app              라우터, 레이아웃 (ShopLayout, AdminLayout), QueryClient
├ shared
│  ├ api           axios 인스턴스 (CSRF 헤더, 401 처리, ProblemDetail → 에러 메시지)
│  ├ components    금액 표시, 상태 태그, 검색 폼 등 공통 컴포넌트
│  └ utils         날짜·금액 포맷
├ shop             /shop/*  구매자 (BY-01 ~ 07)
│  ├ products / cart / orders / payment / auth
└ admin            /admin/* 백오피스 (CM-01, BO-*)
   ├ dashboard / sellers / orders / settlements / batches / holidays / users / auth
```

| 항목 | 선택 |
|---|---|
| 서버 상태 | TanStack Query (조회 캐시, 변경 후 목록 새로고침) |
| HTTP | axios (CSRF 헤더·에러 처리를 인터셉터 한 곳에서) |
| 폼 | react-hook-form + zod (05 검증 규칙과 맞춤) |
| UI | 백오피스는 Ant Design, 구매자 화면도 Ant Design으로 통일 (최소 구성) |
| 차트 | ECharts (대시보드) |
| 타입 | API 응답 타입을 `types.ts`로 직접 정의. 나중에 OpenAPI에서 자동 생성 검토 |
| 라우터 | React Router. `/` → `/shop`, `/shop/*` → `ShopLayout`, `/admin/*` → `AdminLayout` (`web/src/app/router.tsx`) |
| 개발 서버 | Vite 5173. `/api`, `/actuator`를 백엔드로 프록시한다 (같은 주소라 쿠키가 오가고 CORS가 필요 없다). 대상은 `web/.env.local`의 `API_PROXY_TARGET` (기본 8080) |
| 에러 | axios 응답 인터셉터가 ProblemDetail을 `ApiError`(status, code, traceId, fieldErrors, message=detail)로 바꾼다. 401 → 로그인 화면 이동은 M3 auth에서 |
| 검사 | oxlint + Prettier, `tsc` 타입 검사 |

---

## 9. 로깅·운영

| 항목 | 내용 |
|---|---|
| 요청 추적 | `common/web/TraceIdFilter`가 요청마다 ID(UUID 앞 12자리)를 만들어 MDC 키 `traceId`에 넣고, 응답 헤더 `X-Trace-Id`, 로그, 에러 응답(`traceId`)에 남긴다 (NFR-12). 요청이 끝나면 MDC에서 지운다 |
| 필터 순서 | `TraceIdFilter`는 Spring Security 필터(-100)보다 먼저 돈다 (`Ordered.HIGHEST_PRECEDENCE + 1`). 로그인 검사에서 막힌 401에도 ID가 남는다 |
| 로그 형식 | Boot 기본 텍스트 형식에 `logging.pattern.correlation: "[%X{traceId:-}] "`로 추적 ID를 붙인다. 요청 밖 로그(서버 시작, 배치)는 `[]`. 배포용 JSON 한 줄 형식은 배포용 프로필을 만들 때 넣는다 (Boot 구조화 로그) |
| 개인정보 | 연락처·비밀번호·토스 키는 로그에 남기지 않는다 (NFR-07) |
| 상태 확인 | Actuator `/actuator/health`만 공개 |

---

## 10. 테스트 구조

| 종류 | 대상 | 도구 |
|---|---|---|
| 단위 | `SettlementCalculator`, 영업일 계산, 엔티티 상태 변경 메서드 | JUnit5, AssertJ |
| 리포지토리 | 정산 대상 조회, 재고 조건부 차감, 유니크·배제 제약 | `@DataJpaTest` + PostgreSQL (확장: Testcontainers) |
| API | 컨트롤러 검증·권한·에러 응답 | `@WebMvcTest`, Spring Security Test |
| 통합 | 결제 승인 → 이벤트 → 주문 상태, 정산 배치 전체 | `@SpringBootTest` + FakePaymentGateway |
| 모듈 경계 | 모듈 간 import·순환 의존 | Spring Modulith `verify()` |
| 동시성 | 같은 항목 동시 취소, 재고 1개 동시 결제 | 여러 스레드로 동시 요청 |

테스트 이름에 요구사항·규칙 ID를 적는다. 예: `@DisplayName("[AMT-R3] 수수료는 항목별로 반올림한다")`

---

## 11. 설계하면서 찾은 것

| # | 내용 | 처리 |
|---|---|---|
| 1 | 토스가 승인했는데 서버가 결과를 저장하기 전에 죽으면 결제가 `REQUESTED`로 남는다 | **확정:** 재확인 스케줄러가 오래된 `REQUESTED`도 조회해 반영 |
| 2 | 토스 키 발급이 늦어지면 결제 개발을 시작할 수 없다 | **확정:** FakePaymentGateway로 먼저 개발 |
| 3 | 코드에서 현재 시각을 직접 쓰면 날짜 규칙을 테스트할 수 없다 | `Clock` 주입 |
| 4 | Spring Modulith는 모듈의 맨 위 패키지만 공개한다. Facade를 `{module}.application`에 두면 다른 모듈이 쓰는 순간 검사에 걸린다 (#9) | `application` 패키지를 `@NamedInterface`로 공개 (2.5). common은 열린 모듈 |

## 12. 확인할 것

| # | 항목 | 결정 |
|---|---|---|
| 1 | Spring Modulith로 모듈 경계 자동 검사 | **확정:** 검사는 테스트에만. 표시용 어노테이션만 `compileOnly` (#9) |
| 2 | FakePaymentGateway | **확정:** 도입 (`fake-pg` 프로필) |
| 3 | 오래된 `REQUESTED` 결제 재확인 | **확정:** 재확인 스케줄러에 포함 (생성 후 5분 지난 것) |
| 4 | 프론트 앱 구성 | **확정:** 앱 하나에 `/shop`, `/admin` 경로로 분리 |
