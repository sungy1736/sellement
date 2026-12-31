# 06. 상세 아키텍처

| 항목 | 내용 |
|---|---|
| 상태 | 개정 (2026-12-31): MyBatis 구조, 승인·취소 트랜잭션, 주문 조회 모듈, 배치 실행 기한 |
| 표시 | 표시가 없으면 v1. **[v2]**는 v1에서 만들지 않는 것, **[보류]**는 2027년 2월 말까지 다시 정할 것 |
| 기준 | [01-planning.md](01-planning.md) 4절(큰 그림), [03-business-rules.md](03-business-rules.md), [04-erd.md](04-erd.md), [05-api.md](05-api.md) |
| 용도 | "코드를 어디에 어떻게 둘지"를 정한다. 구현하면서 바뀌면 이 문서를 먼저 고친다 |

---

## 1. 실행 구성

**local (지금 쓰는 구성)**

```mermaid
flowchart LR
    U[브라우저] -->|:5173| V[Vite 개발 서버]
    V -->|/api/* 프록시| API[Spring Boot :8080]
    API --> DB[(PostgreSQL :5432)]
    API -->|HTTPS| TOSS[토스페이먼츠 테스트 API]
```

| 환경 | 구성 |
|---|---|
| local | PC에 설치한 PostgreSQL 18을 쓴다. API는 IDE에서 실행하고(포트는 `SERVER_PORT`로 바꿀 수 있다), 프론트는 Vite 개발 서버가 `/api`를 API로 프록시한다 |
| 배포 **[보류]** | EC2에서 Docker Compose로 Nginx + API + PostgreSQL을 띄우는 안. HTTPS 방법과 함께 다시 정한다 (NFR-15) |

- 브라우저에서 보면 프론트와 API가 **같은 주소**이므로(local은 Vite, 배포는 Nginx가 이어 준다) CORS 설정이 필요 없다. 세션 쿠키도 그대로 동작한다.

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
├ order         주문, 주문 항목, 구매확정 (장바구니는 [v2])
├ payment       결제 승인·취소, 재확인, PaymentGateway
├ settlement    정산 배치, 정산, 확정·지급
├ orderquery    주문 목록·상세 조회 (읽기 전용, 주문 기능 때 추가)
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
├ domain                업무 규칙과 데이터 (순수 Java. MyBatis를 모른다)
│  ├ Order.java, OrderItem.java      도메인 객체 (상태 변경 메서드 포함)
│  ├ OrderStatus.java, OrderItemStatus.java
│  ├ OrderRepository.java            저장·조회 계약 (인터페이스)
│  └ OrderNumberGenerator.java
└ infra                 DB와 외부 시스템 연동
   ├ MyBatisOrderRepository.java     OrderRepository 구현
   └ OrderMapper.java                MyBatis Mapper (인터페이스)

src/main/resources/mapper/order/OrderMapper.xml    SQL
```

| 계층 | 하는 일 | 하지 않는 일 |
|---|---|---|
| `api` | 요청 검증(Bean Validation), DTO ↔ 서비스 호출, HTTP 상태 결정 | 업무 판단, 트랜잭션 |
| `application` | 유스케이스 순서 조립, `@Transactional`, 이벤트 발행 | 계산 규칙 자체 (도메인에 위임) |
| `domain` | 상태 변경 규칙, 계산 (예: `orderItem.confirm(...)`, `SettlementCalculator`) | 다른 모듈 호출, HTTP, SQL |
| `infra` | MyBatis Mapper와 SQL, 외부 API 클라이언트 (토스) | 업무 판단 |

**DB를 쓰는 방법은 모듈에 따라 두 가지다.**

| 방법 | 모듈 | 흐름 | 이유 |
|---|---|---|---|
| Repository 계약 | order, payment, settlement | Service → `OrderRepository`(domain) ← `MyBatisOrderRepository`(infra) → Mapper | 규칙이 많아 DB 없이 테스트할 가치가 있고, v2에서 JPA 구현체로 바꿔 비교한다 |
| Mapper 직접 | auth, seller, catalog, orderquery, dashboard | Service → Mapper(infra) | 단순 조회·저장이 대부분이라 한 단계를 더 두면 파일만 늘어난다 |

**상태는 이름 있는 메서드로만 바꾼다.** setter를 열지 않고 `orderItem.confirm(date, expectedDate)`처럼 바꾼다. 규칙 위반이면 메서드 안에서 예외를 던진다. 그래서 "구매확정된 항목은 취소할 수 없다" 같은 규칙이 한 곳에만 있다.

**MyBatis에서 지킬 것**

| 규칙 | 이유 |
|---|---|
| 객체를 바꾼 뒤 `repository.update(...)`를 **직접 호출한다** | JPA와 달리 바뀐 값을 자동으로 저장하지 않는다. 빠뜨려도 에러가 나지 않는다 |
| UPDATE에 이전 상태를 조건으로 넣고 **바뀐 행 수를 확인한다** (`WHERE id = ? AND status = ?`) | 0이면 다른 요청이 먼저 바꾼 것이다. 성공으로 넘기지 않는다 |
| 값은 `#{}`로만 넣는다. `${}`는 허용 목록에서 고른 정렬 컬럼에만 쓴다 | `${}`는 문자열을 그대로 붙여 SQL 삽입 공격에 뚫린다 (05 1.3) |
| 잠글 때는 `FOR UPDATE` 전용 조회를 쓰고, 그 결과로 다시 판단한다 | 잠금 전에 읽은 값은 기다리는 동안 바뀌었을 수 있다. MyBatis는 같은 트랜잭션에서 같은 조회를 다시 하면 DB에 가지 않고 이전 결과를 줄 수 있다 (1차 캐시) |
| `created_at`, `updated_at`은 Service가 `Clock` 값으로 넣는다 | 자동으로 넣어 주는 기능이 없다 (04 1절) |

### 2.3 모듈 경계 규칙

| 규칙 | 내용 |
|---|---|
| MOD-R1 | 다른 모듈은 `application.{Module}Facade`와 이벤트만 쓸 수 있다. 다른 모듈의 `domain`, `infra`, `api`는 import하지 않는다 |
| MOD-R2 | Facade는 도메인 객체가 아니라 DTO(record)를 돌려준다. 다른 모듈이 도메인 객체를 바꾸는 일을 막는다 |
| MOD-R3 | 도메인 객체를 직접 가지는 것은 같은 모듈 안에서만 한다. 다른 모듈은 `Long sellerId`처럼 ID로 가진다 (04 1절) |
| MOD-R4 | 모듈 의존은 한 방향만 허용한다. 순환 의존 금지 |
| MOD-R5 | 위 규칙은 테스트로 자동 검사한다 (2.5) |
| MOD-R6 | SQL도 자기 모듈의 테이블만 읽고 쓴다. 예외는 2.4의 "다른 모듈 테이블을 읽는 곳" 3개뿐이고, 모두 읽기만 한다. SQL은 자동 검사가 되지 않으므로 리뷰에서 확인한다 |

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
    orderquery -.->|읽기 전용 조회| DB
    auth
    common
```

| 의존 | 이유 |
|---|---|
| order → catalog | 주문 생성 시 상품 가격·재고 확인 |
| order → seller | 구매확정 시 정산 예정일 계산 (영업일, D+n) |
| catalog → seller | 정지된 셀러의 상품 숨기기 |
| payment → order | 결제 시작(주문 잠금·금액·만료 확인), 취소 예약·완료·해제 |
| payment → catalog | 승인 준비 때 재고 차감, 승인 실패 확정·취소 성공 때 복구 |
| settlement → order | 정산 항목에 보여줄 주문번호 조회 (정산 대상은 아래 예외로 직접 읽는다) |
| settlement → seller | 수수료율 조회 |

- **승인 결과 → 주문 상태 변경**은 payment가 order를 직접 부르지 않고 **이벤트**로 알린다 (3절).
- **order는 payment를 모른다.** 취소가 진행 중인지는 order가 가진 `cancel_pending_quantity`로, 승인이 진행 중인지는 주문 상태 `PAYMENT_PROCESSING`으로 판단한다.
- auth와 common은 다른 업무 모듈에 의존하지 않는다.
- 목록에 다른 모듈의 이름(셀러 이름 등)이 필요하면 ID 목록을 모아 Facade를 **한 번** 부른다. 행마다 부르지 않는다.

**다른 모듈 테이블을 읽는 곳 (예외, 읽기 전용)**

| 곳 | 읽는 것 | 이유 |
|---|---|---|
| `dashboard` | 결제, 취소, 정산, 배치 | 집계를 모듈마다 나눠 부르면 느리고 복잡하다. 숫자들의 기준 시각도 맞춰야 한다 |
| `orderquery` | 주문, 항목, 결제, 취소, 셀러 이름, 처리자 이름 | 주문 목록·상세(S-12, S-13, A-17, A-18)는 결제 정보까지 함께 보여주고 결제 상태로도 검색한다. order는 payment를 부를 수 없으므로 조회만 따로 둔다 |
| `settlement`의 정산 대상 조회 1개 | `order_items` | "구매확정됐고 아직 정산 항목이 없는 것"은 두 테이블을 함께 봐야 찾을 수 있다. 나눠 조회하면 지난 구매확정 항목을 매번 모두 읽어야 한다 |

`orderquery`와 `dashboard`는 다른 업무 모듈의 코드를 import하지 않고 자기 Mapper로 SQL만 실행한다. 그래서 의존 방향에 영향을 주지 않는다.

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
├ config        ClockConfig (Asia/Seoul), 스케줄러 설정 (예정)
├ error         ErrorCode(enum), BusinessException, GlobalExceptionHandler(→ ProblemDetail)
├ event         모듈끼리 주고받는 이벤트 (예정, 3절)
├ security      SecurityFilterChain 2개, 현재 사용자 조회 (예정)
└ web           PageResponse, TraceIdFilter (요청 추적 ID → MDC)
```

- **로그인 처리는 auth에 둔다.** common은 경로별 권한 규칙만 가진다. common이 auth의 계정 조회 코드를 import하면 순환 의존이 된다.
- **에러 처리:** 모든 업무 예외는 `BusinessException(ErrorCode)` 하나로 던진다. `ErrorCode`에 HTTP 상태와 기본 메시지가 있다 (05 4절 목록과 1:1). `GlobalExceptionHandler`가 ProblemDetail로 바꾼다.
- **시간:** 코드에서 `LocalDate.now()`를 직접 부르지 않고 주입받은 `Clock`을 쓴다. 테스트에서 "오늘"을 고정할 수 있어야 영업일·자동 구매확정을 검증할 수 있다.

---

## 3. 이벤트

| 이벤트 | 발행 | 구독 | 처리 시점 | 하는 일 |
|---|---|---|---|---|
| `PaymentApprovedEvent` | payment | order | 같은 트랜잭션 (`@EventListener`) | 주문 `PAID`, 항목 `PENDING_CONFIRM`, `paid_at` 기록 |
| `PaymentFailedEvent` | payment | order | 같은 트랜잭션 (재고 복구도 포함) | 주문 `FAILED` |
| `PaymentApprovedEvent` **[v2]** | payment | order (장바구니) | 커밋 후 (`@TransactionalEventListener(AFTER_COMMIT)`) | 주문한 상품을 장바구니에서 빼기 (FR-ORD-16) |

**처리 시점을 나눈 기준**
- **결제와 같이 성공·실패해야 하는 것**(주문 상태)은 같은 트랜잭션에서 처리한다. 결제는 됐는데 주문이 결제처리중으로 남는 일을 막는다. order가 예외를 던지면 결제 결과 저장도 함께 취소되고, 재확인 스케줄러가 다시 처리한다.
- **실패해도 괜찮은 부가 작업**(장바구니 정리)은 커밋 후에 처리한다.

**이벤트 클래스는 `common.event`에 둔다.** payment에 두면 구독하는 order가 payment를 import하게 된다. payment도 order를 쓰고 있으므로 순환 의존(MOD-R4 위반)이 된다. 이벤트에는 ID, 금액, 시각만 담는다.

---

## 4. 주요 흐름과 트랜잭션

### 4.1 결제 승인 (S-15)

**외부 API를 호출하는 동안 DB 트랜잭션을 잡고 있지 않는다.** 토스가 느리면 DB 커넥션이 묶여 다른 요청까지 멈추기 때문이다. 그래서 `준비 저장 → 토스 호출 → 결과 저장`으로 나눈다. 취소(4.2)도 같다.

```mermaid
sequenceDiagram
    participant S as PaymentConfirmService
    participant T as PaymentTxService
    participant O as OrderFacade
    participant K as CatalogFacade
    participant G as PaymentGateway(Toss)

    rect rgb(235, 245, 255)
    Note over S,K: 트랜잭션 1: 승인 준비
    S->>T: prepare
    T->>O: 주문 행 잠금 → 시각 확인 → PAYMENT_PROCESSING
    T->>T: 결제 REQUESTED 저장
    T->>K: 재고 조건부 차감 (상품 ID 순)
    end
    S->>G: 승인 API 호출 (트랜잭션 밖, 타임아웃)
    opt 결과를 모름
        S->>G: 조회 API로 한 번 확인
    end
    rect rgb(235, 255, 235)
    Note over S,K: 트랜잭션 2: 결과 저장
    S->>T: 성공 / 거절 / 모름
    T->>T: 결제 DONE / FAILED / UNKNOWN
    T-->>O: 이벤트 → 주문 PAID 또는 FAILED
    T->>K: 거절이면 재고 복구
    end
```

- **재고 부족·금액 불일치:** 트랜잭션 1을 모두 되돌린다. 이어서 짧은 트랜잭션에서 주문을 다시 잠그고, 아직 `PENDING_PAYMENT`일 때만 `FAILED`로 바꾼다. 한 트랜잭션에서 하면 예외와 함께 `FAILED` 저장도 사라진다 (ORD-R7).
- **결과 저장은 한 곳에만 둔다.** 원래 응답, 재확인 스케줄러, 수동 재조회(A-34)가 같은 메서드를 쓴다. 결제가 `REQUESTED`·`UNKNOWN`일 때만 바꾸고, 이미 끝났으면 아무것도 하지 않는다 (PAY-R6). 그래서 재고가 두 번 복구되지 않는다.
- **트랜잭션 메서드는 다른 클래스에 둔다** (`PaymentTxService`). 같은 클래스 안에서 부르면 `@Transactional`이 적용되지 않는다.
- **트랜잭션 2의 잠금 순서:** 결제 → 주문 → 주문 항목(ID 순) → 상품(ID 순) (03 5절).

| 장애 지점 | 결과 | 복구 |
|---|---|---|
| 트랜잭션 1 실패 | 아무것도 바뀌지 않음 | 없음 |
| 트랜잭션 1 직후 서버가 죽음 (토스 호출 전) | 결제 `REQUESTED`, 재고 차감된 상태 | 재확인 스케줄러가 5분 지난 `REQUESTED`를 조회해 확정 |
| 토스 호출 중 타임아웃 | 결제 `UNKNOWN`, 재고 그대로 | 즉시 조회 → 안 되면 10분마다 재확인 (PAY-R3) |
| 토스는 승인했는데 트랜잭션 2 전에 서버가 죽음 | 결제 `REQUESTED` | 재확인 스케줄러가 조회해 `DONE`으로 반영 |
| 트랜잭션 2 도중 실패 | 전부 되돌아가 결제는 `REQUESTED` 또는 `UNKNOWN` | 재확인 스케줄러가 처음부터 다시 반영 |

### 4.2 항목 취소 (A-19)

승인과 같은 구조다. 토스 호출 동안 잠금을 잡지 않는 대신, **취소 요청 기록과 취소 진행 수량**으로 다른 취소와 구매확정을 막는다.

```
[트랜잭션 1: 취소 준비]
  1. payments 행 잠금
  2. 같은 요청 키가 있으면 내용 비교 → 같으면 기존 결과, 다르면 409
  3. 끝나지 않은 취소가 있으면 409 (CAN-R1)
  4. payment_cancel_requests를 REQUESTED로 저장
  5. OrderFacade.reserveCancel: 주문 → 항목 잠금, 상태·수량 확인, 취소 진행 수량 증가
[커밋]
[토스 부분취소 호출]  멱등 키 cancel-{요청 ID}, 사유 앞에 [CR-{요청 ID}]
[트랜잭션 2: 결과 저장]  결제 → 주문 → 항목 → 상품 순으로 잠금
  성공: 취소 이력, 누적 취소액, 항목 수량, 재고, 주문 상태, 요청 SUCCEEDED
  거절: 요청 FAILED, 취소 진행 수량 해제
  모름: 요청 UNKNOWN (나머지는 그대로)
[커밋]
```

- 같은 키의 첫 요청 두 개가 서로 다른 결제로 동시에 오면 유니크 제약에 걸린다. 되돌린 뒤 저장된 요청을 다시 읽어 2번 기준으로 응답한다.
- 토스는 취소했는데 트랜잭션 2가 실패해도 요청 기록이 남는다. 재확인 스케줄러가 조회 결과의 취소 사유에서 요청 번호를 찾아 반영한다 (CAN-R7).

### 4.3 구매확정 (S-14, A-20, 자동)

```
[트랜잭션]
  1. order_items 행 잠금
  2. orderItem.confirm(오늘, 정산예정일)   ← 확정대기가 아니거나 취소 진행 중이면 예외
     정산예정일 = SellerFacade.calculateSettlementDate(sellerId, 오늘)
  3. orderRepository.update(orderItem)     ← 직접 저장
[커밋]
```

자동 구매확정 스케줄러는 대상 항목을 **한 건씩 별도 트랜잭션**으로 확정한다. 한 건이 실패(예: 동시에 취소됨)해도 나머지는 진행된다. 취소 진행 중인 항목은 대상에서 빼고 다음 실행에서 다시 본다 (ITEM-R3).

### 4.4 정산 배치 (A-29, 스케줄러)

```mermaid
sequenceDiagram
    participant J as SettlementBatchService
    participant S as SellerFacade
    participant DB as DB

    J->>DB: 기한이 지난 RUNNING을 FAILED로 닫기 (BAT-R7)
    J->>DB: batch_run RUNNING + 실행 기한 저장 (부분 유니크 인덱스로 중복 실행 차단)
    J->>DB: 정산 대상 항목 조회 (CONFIRMED, 예정일 ≤ D, 정산 항목 없음)
    loop 셀러별 트랜잭션
        J->>DB: 내 배치가 RUNNING이면 기한 연장. 바뀐 행이 0이면 중단
        J->>S: 구매확정일별 수수료율 조회
        J->>J: SettlementCalculator로 항목별 계산
        J->>DB: settlements / settlement_items 저장
    end
    J->>DB: batch_run SUCCESS / PARTIAL / FAILED, 건수 기록 (아직 RUNNING일 때만)
```

- **셀러 단위로 트랜잭션을 나눈다.** 한 셀러에서 오류가 나도 다른 셀러 정산은 만들어진다. 오류 기록은 되돌려진 셀러 트랜잭션과 별도의 짧은 트랜잭션에서 저장한다 (BAT-R9).
- **기한 연장이 셀러 트랜잭션의 첫 문장이다.** 이 UPDATE가 배치 행을 잠그므로, 셀러 하나를 처리하는 동안 다른 작업이 이 배치를 닫을 수 없다. 이미 닫힌 배치가 뒤늦게 깨어나면 여기서 멈춘다 (BAT-R8).
- 셀러 트랜잭션에는 실행 기한보다 짧은 제한 시간을 둔다. 끝나지 않는 트랜잭션이 배치 행을 계속 잠그면 기한이 지나도 닫을 수 없기 때문이다.
- 같은 셀러·정산일의 정산이 이미 있으면 그 행을 잠그고 상태를 다시 본다. `계산됨`일 때만 항목을 더한다 (BAT-R3). 그 사이 OPS가 확정하는 경우를 막는다.
- 계산은 순수 자바 클래스 `SettlementCalculator`가 한다. DB·스프링 없이 단위 테스트할 수 있다 (03 2.3 예시 = 테스트 케이스).
- 데이터가 많아지면 확장 3에서 청크 처리(Spring Batch 등)로 바꾼다.

### 4.5 결제·취소 재확인 (스케줄러, A-34)

```
대상 조회: UNKNOWN 전부 + 생성 후 5분(CFG-07) 지난 REQUESTED (결제, 취소 요청)
한 건씩:
  1. 토스 조회 API 호출 (트랜잭션 밖)
  2. 4.1·4.2의 "결과 저장"과 같은 메서드 호출 (트랜잭션 1개)
  3. 그래도 모르면 last_checked_at만 갱신
```

- 한 건이 실패해도 나머지는 계속한다. 취소를 다시 호출하는 조건은 CAN-R8을 따른다.
- A-34는 이 과정을 한 건에 대해 바로 실행하고, 요청자와 결과를 로그로 남긴다 (9절).

---

## 5. 외부 연동: PaymentGateway

```
com.sellement.payment
├ application
│  └ PaymentGateway.java          인터페이스 (approve, cancel, getPayment)
└ infra
   ├ (Mapper, Repository 구현체)
   ├ toss/TossPaymentGateway.java  토스 구현 (RestClient)
   ├ toss/TossProperties.java      키, URL, 타임아웃 (@ConfigurationProperties)
   └ fake/FakePaymentGateway.java  가짜 구현 (local 테스트용)
```

| 항목 | 내용 |
|---|---|
| HTTP 클라이언트 | Spring의 `RestClient` |
| 인증 | 시크릿 키를 Basic 인증 헤더로 (환경 변수에서 주입) |
| 타임아웃 | 연결 3초, 응답 10초 (설정값) |
| 멱등 키 | 승인과 취소 모두 `Idempotency-Key` 헤더. 승인은 주문번호 기반(PAY-R2), 취소는 `cancel-{요청 ID}`(CAN-R8) |
| 결과 구분 | 승인·취소 결과는 **성공 / 거절 / 모름** 세 가지로 돌려준다. 토스가 명확히 거절한 것만 거절이다. 타임아웃, 네트워크 오류, 5xx, "이전 요청 처리 중"은 모두 모름이다 |
| 에러 변환 | 거절 → `PAYMENT_REJECTED`, `PG_CANCEL_REJECTED`. 모름 → 에러가 아니라 `UNKNOWN`으로 저장하고 응답 (05 S-15, A-19). 수동 재조회에서 조회가 실패했을 때만 `PG_UNAVAILABLE` |
| 조회 상태 해석 | 03 1.3절의 토스 조회 결과 표를 따른다 |
| 호출 로그 | AOP로 요청·응답·소요 시간을 로그에 남긴다 (확장 2에서 DB 저장) |

**FakePaymentGateway:** `fake-pg` 프로필에서 토스 대신 쓰는 가짜 구현이다. 항상 승인하거나, 설정에 따라 거절, 응답 지연, **"토스는 처리했는데 응답을 받지 못함"**을 흉내 낸다. 처리한 내역을 기억해 두어 조회 API도 실제처럼 답한다. 결제 기능 때 만든다.
- 토스 키 없이도 개발을 시작할 수 있다 (토스 키 발급 확인 전).
- 타임아웃·실패 같은 상황을 일부러 만들어 테스트할 수 있다.
- 인터페이스로 분리한 효과를 직접 보여주는 예시가 된다.
- 가짜 구현만으로 결제 완료를 판단하지 않는다. 토스 테스트 환경에서도 승인·취소·조회를 확인한다.

---

## 6. 보안 구성

```
SecurityFilterChain #1  securityMatcher("/api/shop/**")
  - 공개: signup, login, login-id/availability, GET products
  - 나머지: ROLE_BUYER
  - 사용자 조회: BuyerUserDetailsService (buyers 테이블)

SecurityFilterChain #2  securityMatcher("/api/admin/**")
  - 공개: login
  - users/unlock: ROLE_ADMIN   ([v2] users, holidays)
  - 나머지: ROLE_ADMIN 또는 ROLE_OPS
  - 사용자 조회: AdminUserDetailsService (admin_users 테이블)
```

| 항목 | 내용 |
|---|---|
| 로그인 방식 | JSON 로그인 API → 인증 성공 시 세션에 SecurityContext 저장 |
| 비밀번호 | BCrypt |
| 잠금 | 로그인 실패·성공 때 실패 횟수·잠금 처리 (ACC-R2, R3). 실패 횟수는 401 응답과 별개로 **커밋되어야** 한다. 같은 트랜잭션에서 예외를 던지면 횟수도 되돌아간다 |
| CSRF | `CookieCsrfTokenRepository` (`XSRF-TOKEN` 쿠키 → `X-XSRF-TOKEN` 헤더) |
| 인증 실패 응답 | 로그인 페이지로 리다이렉트하지 않고 401 ProblemDetail (API 서버이므로) |
| 남의 주문 | 서비스에서 `buyerId` 조건으로 조회 → 없으면 404 (FR-AUTH-11) |

---

## 7. 설정과 프로필

```
src/main/resources
├ application.yml          공통
├ application-local.yml    로컬 (짧은 시간 설정, SQL 로그)
├ application-{배포}.yml   [보류] 서버 배포용 (환경 변수로 비밀 정보 주입)
└ mapper/{모듈}/*.xml      MyBatis SQL (MyBatis 전환 때 추가)
db/migration                스키마 (모든 환경)
├ V1__auth.sql ~ V6__settlement.sql              적용됨. 고치지 않는다
├ R__comment_flyway_schema_history.sql
└ V7 ~ V9                                        계획 (04 9절)
db/seed-local               시드 데이터 (local 프로필에서만 Flyway 경로에 추가)
└ R__seed_local_data.sql
```

- 프로필을 지정하지 않으면 `local`로 실행한다 (`spring.profiles.default: local`).
- 개발 단계에서는 `local` 프로필만 쓴다. 서버 배포용 프로필은 AWS·Docker를 구축할 때 만든다 (이름도 그때 정한다).
- `application.yml`에 업무 규칙의 실제 값을 두고, `application-local.yml`은 바꿀 값만 덮어쓴다.
- 업무 설정값은 모듈별 `@ConfigurationProperties` record로 묶어 타입 있는 객체로 쓴다 (03 6절 CFG). 값이 비거나 틀리면 앱이 뜨지 않는다 (`@Validated`).
- 현재 시각은 `Clock` 빈(Asia/Seoul)으로 주입받는다. `now()`를 직접 부르지 않는다. SQL에서도 `now()`로 만료를 판단하지 않는다. PostgreSQL의 `now()`는 트랜잭션을 시작한 시각이라, 잠금을 기다린 뒤에도 바뀌지 않는다 (ORD-R6).

**MyBatis 전환 때 바꿀 것** (지금 코드에는 아직 JPA 설정이 남아 있다)

| 파일 | 변경 |
|---|---|
| `build.gradle` | `starter-data-jpa`와 테스트 스타터를 MyBatis 스타터로 교체. 페이징에 쓰는 `Pageable`·`Page`는 Spring Data Commons만 남긴다 |
| `application.yml` | `spring.jpa` 제거. Mapper XML 위치, snake_case → camelCase 변환 설정 추가 |
| `application-local.yml` | Hibernate SQL 로그를 Mapper 로그로 교체 |

MyBatis 스타터와 Boot 4.2의 조합, `Pageable` 파라미터 자동 설정이 그대로 되는지는 **아직 확인하지 않았다.** 전환 작업의 첫 단계에서 확인한다.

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
  # 아래는 해당 기능을 만들 때 추가한다 (이름은 제안)
  payment:
    recheck-cron: "0 */10 * * * *"     # CFG-06 (local: 매분)
    recheck-after: 5m                  # CFG-07 (local: 1m)
    cancel-retry-limit: 14d            # CFG-09
  # settlement.stale-check-cron          CFG-06 (local: 매분)
  # settlement.batch-lease: 5m           CFG-08
toss:                                # 결제 기능 때 추가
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
│  ├ products / orders / payment / auth   ([v2] cart)
└ admin            /admin/* 백오피스 (CM-01, BO-*)
   ├ dashboard / sellers / orders / settlements / batches / auth   ([v2] holidays, users)
```

| 항목 | 선택 |
|---|---|
| 서버 상태 | TanStack Query (조회 캐시, 변경 후 목록 새로고침) |
| HTTP | axios (CSRF 헤더·에러 처리를 인터셉터 한 곳에서) |
| 폼 | react-hook-form + zod (05 검증 규칙과 맞춤) |
| 요청 키 | 취소 창을 열 때 UUID를 하나 만들어 `Idempotency-Key`로 보낸다. 네트워크 오류로 다시 보낼 때도 같은 키를 쓰고, 거절된 뒤 새로 취소할 때만 새 키를 만든다 (CAN-R2) |
| 고른 상품 | 상품 목록에서 고른 상품·수량은 브라우저에만 둔다 (FR-ORD-01). 서버 장바구니는 [v2] |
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
| 감사 기록 | 계정 잠금 해제(A-08)와 수동 재조회(A-34)는 요청자, 대상, 결과, 추적 ID를 정해진 필드의 구조화 로그로 남긴다 (NFR-17). 테이블은 **[v2]** |
| 개인정보 | 연락처·비밀번호·토스 키는 로그에 남기지 않는다 (NFR-07) |
| 상태 확인 | Actuator `/actuator/health`만 공개 |

---

## 10. 테스트 구조

| 종류 | 대상 | 도구 |
|---|---|---|
| 단위 | `SettlementCalculator`, 영업일 계산, 도메인 객체의 상태 변경 메서드 | JUnit5, AssertJ |
| Mapper | SQL과 매핑, 정산 대상 조회, 재고 조건부 차감, 유니크·배제·CHECK 제약 | `@MybatisTest` + 실제 PostgreSQL. 메모리 DB로 바꾸지 않고 Flyway로 만든 테이블을 쓴다 |
| API | 컨트롤러 검증·권한·에러 응답 | `@WebMvcTest`, Spring Security Test |
| 통합 | 결제 승인 → 이벤트 → 주문 상태, 정산 배치 전체 | `@SpringBootTest` + FakePaymentGateway |
| 장애 | 응답 유실 후 재확인, 토스 성공 후 저장 실패, 배치 중단 후 재실행 | FakePaymentGateway로 상황 재현. 재고·금액이 한 번만 바뀌었는지 DB 값으로 확인 |
| 모듈 경계 | 모듈 간 import·순환 의존 | Spring Modulith `verify()` |
| 동시성 | 같은 결제 동시 취소, 취소와 구매확정 경쟁, 재고 1개 동시 결제, 승인과 만료 경쟁 | 여러 스레드로 동시 요청. 테스트에 `@Transactional`을 붙이지 않는다 (스레드마다 DB 연결이 달라 서로의 데이터를 못 본다). 끝나면 데이터를 지운다 |

테스트 이름에 요구사항·규칙 ID를 적는다. 예: `@DisplayName("[AMT-R3] 수수료는 항목별로 반올림한다")`

---

## 11. 설계하면서 찾은 것

| # | 내용 | 처리 |
|---|---|---|
| 1 | 토스가 승인했는데 서버가 결과를 저장하기 전에 죽으면 결제가 `REQUESTED`로 남는다 | **확정:** 재확인 스케줄러가 오래된 `REQUESTED`도 조회해 반영 |
| 2 | 토스 키 발급이 늦어지면 결제 개발을 시작할 수 없다 | **확정:** FakePaymentGateway로 먼저 개발 |
| 3 | 코드에서 현재 시각을 직접 쓰면 날짜 규칙을 테스트할 수 없다 | `Clock` 주입 |
| 4 | Spring Modulith는 모듈의 맨 위 패키지만 공개한다. Facade를 `{module}.application`에 두면 다른 모듈이 쓰는 순간 검사에 걸린다 (#9) | `application` 패키지를 `@NamedInterface`로 공개 (2.5). common은 열린 모듈 |
| 5 | 승인 실패 저장과 재고 복구를 나누면, 그 사이 서버가 죽을 때 재고가 줄어든 채 남는다 (2026-12-31) | **확정:** 한 트랜잭션으로 묶음 (4.1) |
| 6 | 항목을 잠근 채 토스 취소를 호출하면 토스가 느릴 때 DB 연결이 묶이고, 토스 성공 후 저장이 실패하면 흔적이 없다 (2026-12-31) | **확정:** 취소도 `준비 → 호출 → 결과`로 나눔 (4.2) |
| 7 | 이벤트 클래스를 payment에 두면 payment ↔ order 순환 의존이 된다 (2026-12-31) | **제안:** `common.event`에 둠 (3절) |
| 8 | 주문 목록·상세는 결제 정보가 필요한데 order는 payment를 조회할 수 없다 (2026-12-31) | **제안:** 읽기 전용 모듈 `orderquery` 추가 (2.4) |
| 9 | "아직 정산 안 된 구매확정 항목"은 order와 settlement 테이블을 함께 봐야 한다 (2026-12-31) | **제안:** settlement의 조회 1개만 예외로 허용 (2.4) |

## 12. 확인할 것

| # | 항목 | 결정 |
|---|---|---|
| 1 | Spring Modulith로 모듈 경계 자동 검사 | **확정:** 검사는 테스트에만. 표시용 어노테이션만 `compileOnly` (#9) |
| 2 | FakePaymentGateway | **확정:** 도입 (`fake-pg` 프로필) |
| 3 | 오래된 `REQUESTED` 결제 재확인 | **확정:** 재확인 스케줄러에 포함 (생성 후 5분 지난 것) |
| 4 | 프론트 앱 구성 | **확정:** 앱 하나에 `/shop`, `/admin` 경로로 분리 |
| 5 | v1 데이터 접근 | **확정:** MyBatis. 주문·결제·정산만 Repository 계약을 두고 나머지는 Mapper 직접 사용. JPA는 v2에서 비교 |
| 6 | MyBatis 스타터와 Boot 4.2 호환 | **확인 필요:** 전환 작업 첫 단계에서 확인 |
| 7 | 배포 구성과 HTTPS | **보류:** 2027년 2월 말까지 다시 정함 |
