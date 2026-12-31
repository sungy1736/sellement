# 04. ERD (데이터 설계)

| 항목 | 내용 |
|---|---|
| 상태 | 개정 (2026-12-29): 취소 요청 테이블, 취소 진행 수량, 배치 실행 기한. V1~V6은 이미 적용됐고 V7~V9는 계획이다 (9절) |
| 표시 | **[V7]** **[V8]** **[V9]**: 아직 DB에 없고 해당 기능을 만들 때 추가할 것 / **[v2]**: v1에서 쓰지 않는 것 |
| 기준 | [02-requirements.md](02-requirements.md), [03-business-rules.md](03-business-rules.md) |
| DB | PostgreSQL. 스키마 변경은 Flyway로만 한다 (NFR-10) |

---

## 1. 설계 원칙

**읽기 쉬운 이름이 먼저다.** 테이블 이름만 보고 무엇이 들어 있는지, 컬럼 이름만 보고 타입과 단위를 알 수 있게 한다.

| 규칙 | 내용 | 예 |
|---|---|---|
| 테이블 이름 | 복수형 snake_case, **접두어 없음** (`TB_`, 프로젝트명 등). `order`, `user` 같은 SQL 예약어를 피할 수 있다. DB가 이미 프로젝트 단위로 나뉘어 있고, 짧은 이름이 SQL을 직접 쓰고 읽기 편하기 때문이다. 모듈별 PostgreSQL 스키마 분리는 확장 5(서비스 분리) 때 검토한다 | `orders`, `order_items` |
| 기본 키 | 모든 테이블 `id bigint` (자동 증가). 예외: `holidays`는 날짜 자체가 키 | `id` |
| 외래 키 | `{대상 단수형}_id` | `seller_id`, `order_item_id` |
| 금액 | `bigint`, 원 단위. 이름은 `_amount`로 끝난다 | `payout_amount` |
| 수량 | `int`. 이름은 `quantity`로 끝난다 | `canceled_quantity` |
| 비율 | `numeric(5,4)`. 10%는 `0.1000`으로 저장 | `commission_rate` |
| 날짜 | `date`. 이름은 `_date`로 끝난다 | `settlement_date` |
| 시각 | `timestamptz`. 이름은 `_at`으로 끝난다 | `confirmed_at` |
| 상태 | `varchar(30)`, 영문 대문자 코드 (Java enum 이름 그대로) | `PENDING_CONFIRM` |
| 처리자 | `_by`로 끝나고 백오피스 사용자 ID를 넣는다 | `confirmed_by` |
| 공통 컬럼 | 모든 테이블에 `created_at`, 수정되는 테이블에 `updated_at` (DB 기본값이 없다. Service가 `Clock`으로 구한 시각을 Mapper에 넘긴다) | |
| 주석 (COMMENT) | **모든 테이블과 모든 컬럼**에 한글 주석을 단다. 테이블을 만드는 마이그레이션 파일 안에서 `CREATE TABLE` 바로 뒤에 쓴다. 컬럼을 추가·변경하는 마이그레이션에도 주석을 함께 단다. 내용은 3절 테이블 정의의 설명과 맞춘다. 상태 컬럼은 가능한 값을 적는다 | 아래 예시 |

```sql
CREATE TABLE sellers (
    id          bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name        varchar(100) NOT NULL,
    status      varchar(30)  NOT NULL,
    created_at  timestamptz  NOT NULL
);
COMMENT ON TABLE  sellers            IS '셀러';
COMMENT ON COLUMN sellers.id         IS '셀러 ID';
COMMENT ON COLUMN sellers.name       IS '상호';
COMMENT ON COLUMN sellers.status     IS '셀러 상태 (ACTIVE: 활동, SUSPENDED: 정지)';
COMMENT ON COLUMN sellers.created_at IS '등록 시각';
```

> 위 SQL은 주석 형식 예시다. 실제 컬럼은 3절 정의를 따른다.
>
> `flyway_schema_history`(Flyway가 서버 시작 때 스스로 만드는 실행 이력 테이블)도 포함한다. 우리 파일에 `CREATE TABLE`이 없으므로 `R__comment_flyway_schema_history.sql`(반복 실행 마이그레이션)에 주석만 둔다 (#6).

**모듈과 테이블 관계**

- 테이블은 모듈별로 소유한다. 다른 모듈의 테이블은 **ID 컬럼으로만** 가리킨다.
- DB에는 데이터를 지키기 위해 외래 키 제약을 모두 건다. 대신 Java 도메인 객체는 **같은 모듈 안에서만** 서로를 직접 가지고(`Order`가 `OrderItem` 목록을 가짐), 다른 모듈은 `Long sellerId`처럼 ID 필드로 둔다 (NFR-13).
- 나중에 서비스를 분리(확장 5)할 때는 모듈 사이의 외래 키만 지우면 된다.

**스냅샷 원칙**

주문·정산은 "그때의 값"을 보관한다. 상품명·가격, 주문자 연락처, 수수료율은 나중에 원본이 바뀌어도 기록이 변하지 않도록 복사해 저장한다.

---

## 2. 전체 관계도

```mermaid
erDiagram
    admin_users ||--o{ commission_policies : "등록"
    sellers ||--o{ commission_policies : "수수료 이력"
    sellers ||--o{ products : "판매"
    buyers ||--o{ cart_items : "담기"
    products ||--o{ cart_items : ""
    buyers ||--o{ orders : "주문"
    orders ||--|{ order_items : "항목"
    products ||--o{ order_items : ""
    sellers ||--o{ order_items : ""
    orders ||--o| payments : "결제"
    payments ||--o{ payment_cancel_requests : "취소 요청"
    order_items ||--o{ payment_cancel_requests : ""
    payment_cancel_requests ||--o| payment_cancels : "성공하면"
    payments ||--o{ payment_cancels : "취소 이력"
    order_items ||--o{ payment_cancels : ""
    sellers ||--o{ settlements : "정산"
    settlements ||--|{ settlement_items : "항목"
    order_items ||--o| settlement_items : "정산됨"
    settlement_batch_runs ||--o{ settlements : "생성"
    settlement_batch_runs ||--o{ settlement_batch_errors : "오류"
```

**한눈에 보기: 돈의 흐름 순서대로**

```
buyers ─▶ orders ─ order_items ─▶ payments ─ payment_cancel_requests ─▶ payment_cancels
                       │
                       ▼ (구매확정 후)
  sellers ─▶ settlements ─ settlement_items ◀─ settlement_batch_runs
```

| 모듈 | 테이블 | 한 줄 설명 |
|---|---|---|
| auth | `admin_users` | 백오피스 계정 (ADMIN, OPS) |
| auth | `buyers` | 구매자 계정 |
| seller | `sellers` | 셀러 |
| seller | `commission_policies` | 셀러별 기간별 수수료율 이력 |
| seller | `holidays` | 휴일 (영업일 계산용) |
| catalog | `products` | 상품 (가격, 재고) |
| order | `cart_items` | 구매자별 장바구니 **[v2]** (테이블은 이미 있고 v1에서 쓰지 않는다) |
| order | `orders` | 주문 (결제 단위) |
| order | `order_items` | 주문 항목 (취소·구매확정·정산 단위) |
| payment | `payments` | 결제 원장 (주문당 1건) |
| payment | `payment_cancel_requests` | 취소 요청. 결과를 아직 모르는 것도 포함 **[V8]** |
| payment | `payment_cancels` | 성공한 취소 이력 |
| settlement | `settlements` | 셀러별 일 정산 |
| settlement | `settlement_items` | 정산에 들어간 주문 항목과 계산 결과 |
| settlement | `settlement_batch_runs` | 정산 배치 실행 이력 |
| settlement | `settlement_batch_errors` | 배치에서 정산하지 못한 항목 |

현재 테이블 15개(V1~V6). V8에서 `payment_cancel_requests`를 추가하면 16개가 된다.

---

## 3. 테이블 정의

표기: **PK** 기본 키 · **FK** 외래 키 · **UQ** 유니크 · **NN** NOT NULL

### 3.1 auth

#### admin_users: 백오피스 계정

| 컬럼 | 타입 | 제약 | 설명 |
|---|---|---|---|
| id | bigint | PK | |
| login_id | varchar(50) | NN, UQ | 로그인 아이디 |
| password_hash | varchar(100) | NN | BCrypt 해시 (NFR-05) |
| name | varchar(50) | NN | 이름 |
| role | varchar(30) | NN | `ADMIN`, `OPS` |
| status | varchar(30) | NN | `ACTIVE`, `LOCKED` |
| failed_login_count | int | NN, 기본 0 | 연속 실패 횟수 (ACC-R2) |
| locked_at | timestamptz | | 잠긴 시각. ADMIN이 해제하면 비우고 `failed_login_count`를 0, `status`를 `ACTIVE`로 되돌린다 (ACC-R3, R4) |
| last_login_at | timestamptz | | |
| created_at, updated_at | timestamptz | NN | |

#### buyers: 구매자 계정

| 컬럼 | 타입 | 제약 | 설명 |
|---|---|---|---|
| id | bigint | PK | |
| login_id | varchar(50) | NN, UQ | |
| password_hash | varchar(100) | NN | |
| name | varchar(50) | NN | |
| phone | varchar(20) | NN | 화면·로그에서는 가린다 (NFR-07) |
| failed_login_count | int | NN, 기본 0 | |
| locked_until | timestamptz | | 이 시각까지 잠김. 지나면 자동 해제 (ACC-R3) |
| last_login_at | timestamptz | | |
| created_at, updated_at | timestamptz | NN | |

> 두 계정 테이블을 나눈 이유: 고객과 직원 계정은 가입 경로, 잠금 해제 방식, 권한이 다르다 (FR-AUTH-09). `buyers`는 잠금을 `status` 대신 `locked_until` 시각으로 표현해 자동 해제를 단순하게 만든다.

### 3.2 seller

#### sellers: 셀러

| 컬럼 | 타입 | 제약 | 설명 |
|---|---|---|---|
| id | bigint | PK | |
| name | varchar(100) | NN | 상호 |
| business_number | varchar(20) | NN, UQ | 사업자번호 (가상 데이터) |
| settlement_cycle_days | int | NN, 기본 3, CHECK ≥ 1 | 정산 주기 D+n의 n |
| status | varchar(30) | NN | `ACTIVE`, `SUSPENDED` |
| created_at, updated_at | timestamptz | NN | |

#### commission_policies: 수수료 정책 이력

| 컬럼 | 타입 | 제약 | 설명 |
|---|---|---|---|
| id | bigint | PK | |
| seller_id | bigint | NN, FK → sellers | |
| commission_rate | numeric(5,4) | NN, CHECK 0 ~ 1 | 0.1000 = 10% |
| start_date | date | NN | 적용 시작일 (포함) |
| end_date | date | CHECK ≥ start_date | 적용 종료일 (포함). NULL이면 무기한 |
| created_by | bigint | NN, FK → admin_users | 등록자 |
| created_at | timestamptz | NN | |

- 수정·삭제하지 않고 이력으로 쌓는다 (FR-SEL-06). 그래서 `updated_at`이 없다.
- **기간 겹침 방지 (FR-SEL-05):** 애플리케이션에서 검증하고, DB에서도 PostgreSQL 배제 제약으로 한 번 더 막는다.
  ```sql
  CREATE EXTENSION IF NOT EXISTS btree_gist;
  ALTER TABLE commission_policies ADD CONSTRAINT ex_commission_policies_no_overlap
    EXCLUDE USING gist (seller_id WITH =, daterange(start_date, end_date, '[]') WITH &&);
  ```
- 새 정책을 등록할 때 기존 무기한 정책의 `end_date`를 새 시작일 전날로 닫는다. 이것만 예외적으로 수정을 허용한다.

#### holidays: 휴일

| 컬럼 | 타입 | 제약 | 설명 |
|---|---|---|---|
| holiday_date | date | PK | 휴일 날짜 |
| name | varchar(50) | NN | 예: 성탄절 |
| created_by | bigint | NN, FK → admin_users | |
| created_at | timestamptz | NN | |

### 3.3 catalog

#### products: 상품

| 컬럼 | 타입 | 제약 | 설명 |
|---|---|---|---|
| id | bigint | PK | |
| seller_id | bigint | NN, FK → sellers | |
| name | varchar(200) | NN | |
| price | bigint | NN, CHECK ≥ 0 | 판매가 (원) |
| stock_quantity | int | NN, CHECK ≥ 0 | 재고. 0 미만이 될 수 없음을 DB가 보장한다 |
| status | varchar(30) | NN | `ON_SALE`, `STOPPED` |
| created_at, updated_at | timestamptz | NN | |

> 재고 차감은 조건부 UPDATE로 한다 (03 5절). `UPDATE products SET stock_quantity = stock_quantity - :qty WHERE id = :id AND stock_quantity >= :qty` → 바뀐 행이 0이면 재고 부족.

### 3.4 order

#### cart_items: 장바구니 **[v2]**

V4에서 이미 만들었다. v1에서는 읽지도 쓰지도 않고, 지우지 않고 남겨 둔다.

| 컬럼 | 타입 | 제약 | 설명 |
|---|---|---|---|
| id | bigint | PK | |
| buyer_id | bigint | NN, FK → buyers | |
| product_id | bigint | NN, FK → products | |
| quantity | int | NN, CHECK > 0 | |
| created_at, updated_at | timestamptz | NN | |

- UQ (`buyer_id`, `product_id`): 같은 상품을 또 담으면 수량만 늘린다.
- 장바구니 "헤더" 테이블은 두지 않는다. 구매자당 장바구니가 하나뿐이라 `buyer_id`로 충분하다.

#### orders: 주문

| 컬럼 | 타입 | 제약 | 설명 |
|---|---|---|---|
| id | bigint | PK | |
| order_number | varchar(64) | NN, UQ | 화면·토스에 쓰는 주문번호 (토스 `orderId`). 예: `ORD-20261209-A1B2C3D4` |
| buyer_id | bigint | NN, FK → buyers | |
| orderer_name | varchar(50) | NN | 주문 시점 이름 (스냅샷) |
| orderer_phone | varchar(20) | NN | 주문 시점 연락처 (스냅샷) |
| total_amount | bigint | NN, CHECK > 0 | 주문 금액. 서버가 계산 (ORD-R1) |
| status | varchar(30) | NN | `PENDING_PAYMENT`, `PAYMENT_PROCESSING` **[V7]**, `PAID`, `FAILED`, `EXPIRED`, `CANCELED` |
| ordered_at | timestamptz | NN | 주문 생성 시각 |
| expires_at | timestamptz | NN | 이 시각까지 결제 없으면 만료 (CFG-01). 주문 생성 때 정해 바꾸지 않는다 (ORD-R5) |
| paid_at | timestamptz | | 결제 완료 시각. 자동 구매확정 기준 |
| created_at, updated_at | timestamptz | NN | |

- 상태 이름은 03의 한글 상태와 이렇게 대응한다: 결제대기 `PENDING_PAYMENT`, 결제처리중 `PAYMENT_PROCESSING`, 결제완료 `PAID`, 결제실패 `FAILED`, 만료 `EXPIRED`, 전체취소 `CANCELED`.
- `status`에는 CHECK 제약이 없어서 `PAYMENT_PROCESSING`은 지금 스키마에도 저장된다. V7에서는 컬럼 주석의 상태 목록만 고친다.

> 내부 `id`와 외부용 `order_number`를 나눈 이유: 외부(토스, 화면, 고객 문의)에 순번 ID를 노출하지 않기 위해서다.

#### order_items: 주문 항목

이 프로젝트의 중심 테이블이다. 취소, 구매확정, 정산이 모두 이 단위로 일어난다.

| 컬럼 | 타입 | 제약 | 설명 |
|---|---|---|---|
| id | bigint | PK | |
| order_id | bigint | NN, FK → orders | |
| seller_id | bigint | NN, FK → sellers | 정산 집계용 (상품에서 복사) |
| product_id | bigint | NN, FK → products | |
| product_name | varchar(200) | NN | 주문 시점 상품명 (스냅샷) |
| unit_price | bigint | NN, CHECK ≥ 0 | 주문 시점 단가 (스냅샷) |
| quantity | int | NN, CHECK > 0 | 주문 수량 |
| canceled_quantity | int | NN, 기본 0, CHECK 0 ~ quantity | 취소된 수량 (ITEM-R1) |
| cancel_pending_quantity **[V7]** | int | NN, 기본 0, CHECK 아래 참고 | 취소 진행 수량. 토스의 결과를 기다리는 수량 (ITEM-R6) |
| status | varchar(30) | NN | `ORDERED`, `PENDING_CONFIRM`, `CONFIRMED`, `CANCELED` |
| confirmed_date | date | | 구매확정일. 수수료율·정산 예정일의 기준 |
| expected_settlement_date | date | | 정산 예정일 (ITEM-R4, 확정 시 고정) |
| confirmed_type | varchar(30) | | 누가 확정했나: `BUYER`, `OPS`, `AUTO` |
| confirmed_by | bigint | FK → admin_users | OPS 확정이면 admin_users.id |
| created_at, updated_at | timestamptz | NN | |

- `ORDERED`: 주문은 만들었지만 아직 결제 전인 상태. 결제가 끝나면 `PENDING_CONFIRM`이 된다.
- 금액(판매액, 확정 금액)은 저장하지 않고 `unit_price × 수량`으로 계산한다. 같은 값을 두 군데 두면 어긋날 수 있기 때문이다. 정산 시점의 금액은 `settlement_items`에 스냅샷으로 남는다.
- CHECK: `status = 'CONFIRMED'`이면 `confirmed_date`, `expected_settlement_date`가 NOT NULL.
- **취소 진행 수량 제약 [V7]:** 코드에 버그가 있어도 취소가 끝나지 않은 항목은 DB가 구매확정을 거부한다. 정산은 구매확정된 항목만 다루므로 정산에도 들어가지 못한다.
  ```sql
  ALTER TABLE order_items
    ADD COLUMN cancel_pending_quantity int NOT NULL DEFAULT 0,
    ADD CONSTRAINT ck_order_items_cancel_pending_quantity
      CHECK (cancel_pending_quantity >= 0 AND canceled_quantity + cancel_pending_quantity <= quantity),
    ADD CONSTRAINT ck_order_items_confirmed_no_pending
      CHECK (status <> 'CONFIRMED' OR cancel_pending_quantity = 0);
  ```

### 3.5 payment

#### payments: 결제 원장

| 컬럼 | 타입 | 제약 | 설명 |
|---|---|---|---|
| id | bigint | PK | |
| order_id | bigint | NN, UQ, FK → orders | 주문당 결제 1건 |
| payment_key | varchar(200) | UQ | 토스 결제 키. 승인 요청 전에는 성공 URL에서 받은 값 |
| method | varchar(30) | NN | `CARD` (결정 사항 3) |
| amount | bigint | NN, CHECK > 0 | 결제 금액 |
| canceled_amount | bigint | NN, 기본 0, CHECK 0 ~ amount | 누적 취소액 (PAY-R4) |
| status | varchar(30) | NN | `REQUESTED`, `DONE`, `FAILED`, `UNKNOWN`, `PARTIAL_CANCELED`, `CANCELED` |
| idempotency_key | varchar(100) | NN, UQ | 토스 승인 요청 멱등 키 (PAY-R2) |
| approved_at | timestamptz | | 토스 승인 시각 |
| failure_code | varchar(100) | | 실패 시 토스 에러 코드 |
| failure_message | varchar(500) | | |
| last_checked_at | timestamptz | | 토스에 마지막으로 재확인한 시각 (PAY-R3) |
| created_at, updated_at | timestamptz | NN | |

- 상태 이름은 03의 한글 상태와 이렇게 대응한다: 승인요청중 `REQUESTED`, 승인완료 `DONE`, 승인실패 `FAILED`, 확인필요 `UNKNOWN`, 부분취소 `PARTIAL_CANCELED`, 전체취소 `CANCELED`.
- `DONE`은 토스 API의 상태 이름과 같게 맞췄다.
- 카드 번호 등 카드 정보 컬럼은 없다 (FR-PAY-13).

#### payment_cancel_requests: 취소 요청 **[V8]**

토스에 취소를 요청하기 전에 먼저 저장한다. 결과를 모르는 취소도 여기에 남아 나중에 확인할 수 있다 (03 1.6).

| 컬럼 | 타입 | 제약 | 설명 |
|---|---|---|---|
| id | bigint | PK | 요청 번호. 토스 멱등 키 `cancel-{id}`와 취소 사유 앞의 `[CR-{id}]`를 이 값으로 만든다 (CAN-R7, R8) |
| payment_id | bigint | NN, FK → payments | |
| order_item_id | bigint | NN, FK → order_items | 취소할 항목 |
| idempotency_key | varchar(100) | NN, UQ | 화면이 보낸 요청 키 (CAN-R2) |
| cancel_quantity | int | NN, CHECK > 0 | 취소 수량 |
| cancel_amount | bigint | NN, CHECK > 0 | `unit_price × cancel_quantity`. 서버가 계산 |
| reason | varchar(150) | NN | 사용자가 입력한 사유. 요청 번호를 붙여도 토스 한도 200자를 넘지 않게 150자로 제한 |
| status | varchar(30) | NN | `REQUESTED`, `UNKNOWN`, `SUCCEEDED`, `FAILED` |
| failure_code | varchar(100) | | 거절 시 토스 에러 코드 |
| failure_message | varchar(500) | | |
| requested_by | bigint | NN, FK → admin_users | 요청한 사람 |
| last_checked_at | timestamptz | | 토스에 마지막으로 재확인한 시각 (CAN-R6) |
| created_at, updated_at | timestamptz | NN | |

- 상태 이름은 03의 한글 상태와 이렇게 대응한다: 요청됨 `REQUESTED`, 확인필요 `UNKNOWN`, 성공 `SUCCEEDED`, 실패 `FAILED`.
- **결제당 끝나지 않은 취소 1건 (CAN-R1):** 끝난 요청은 여러 개 있어도 되고, 끝나지 않은 요청만 하나로 제한한다.
  ```sql
  CREATE UNIQUE INDEX uq_payment_cancel_requests_open
    ON payment_cancel_requests (payment_id) WHERE status IN ('REQUESTED', 'UNKNOWN');
  ```
- 토스 멱등 키와 거래 키는 컬럼으로 두지 않는다. 멱등 키는 `id`로 만들 수 있고, 거래 키는 `payment_cancels`에만 둔다. 같은 값을 두 곳에 저장하면 어긋날 수 있다.

#### payment_cancels: 취소 이력

성공한 취소만 저장한다. 대시보드의 취소액은 이 테이블만 더하면 된다.

| 컬럼 | 타입 | 제약 | 설명 |
|---|---|---|---|
| id | bigint | PK | |
| payment_id | bigint | NN, FK → payments | |
| order_item_id | bigint | NN, FK → order_items | 취소한 항목 |
| cancel_request_id **[V8]** | bigint | NN, UQ, FK → payment_cancel_requests | 이 취소를 만든 요청. 요청 하나는 한 번만 반영된다 (CAN-R4) |
| cancel_quantity | int | NN, CHECK > 0 | 취소 수량 |
| cancel_amount | bigint | NN, CHECK > 0 | `unit_price × cancel_quantity` |
| reason | varchar(200) | NN | 취소 사유 (요청의 사유를 복사) |
| pg_transaction_key | varchar(200) | | 토스 취소 거래 키 |
| canceled_by | bigint | NN, FK → admin_users | 처리자. 요청의 `requested_by`를 복사 |
| canceled_at | timestamptz | NN | |
| created_at | timestamptz | NN | |

- **UQ (`payment_id`, `pg_transaction_key`) [V8]:** 토스의 취소 거래 하나를 두 번 기록하지 못하게 한다.
- V8에서 `cancel_request_id`를 바로 NOT NULL로 추가할 수 있다. 취소 기능이 아직 없어서 기존 행이 없기 때문이다.

> 취소는 한 번 기록하면 바꾸지 않는다. 그래서 `updated_at`이 없다.

### 3.6 settlement

#### settlements: 셀러별 일 정산

| 컬럼 | 타입 | 제약 | 설명 |
|---|---|---|---|
| id | bigint | PK | |
| seller_id | bigint | NN, FK → sellers | |
| settlement_date | date | NN | 정산일 (배치 기준일) |
| status | varchar(30) | NN | `CALCULATED`, `CONFIRMED`, `PAID` |
| item_count | int | NN | 포함 항목 수 |
| sales_amount | bigint | NN | 판매액 합계 |
| canceled_amount | bigint | NN | 부분취소액 합계 |
| confirmed_amount | bigint | NN | 확정 금액 합계 |
| commission_amount | bigint | NN | 수수료 합계 |
| payout_amount | bigint | NN | 정산 금액 합계 (셀러에게 줄 돈) |
| batch_run_id | bigint | NN, FK → settlement_batch_runs | 만든 배치 |
| confirmed_at | timestamptz | | |
| confirmed_by | bigint | FK → admin_users | |
| paid_at | timestamptz | | 지급 완료 처리 시각 |
| paid_by | bigint | FK → admin_users | |
| created_at, updated_at | timestamptz | NN | |

- **UQ (`seller_id`, `settlement_date`)**: 셀러·정산일당 정산 하나 (STL-R1).
- 합계 컬럼은 `settlement_items`의 합과 같아야 한다. 목록 화면이 빠르도록 미리 계산해 둔다. 일치 여부는 테스트로 검증한다.

#### settlement_items: 정산 항목

| 컬럼 | 타입 | 제약 | 설명 |
|---|---|---|---|
| id | bigint | PK | |
| settlement_id | bigint | NN, FK → settlements | |
| order_item_id | bigint | NN, **UQ**, FK → order_items | **한 항목은 정산 하나에만 들어간다** |
| order_id | bigint | NN, FK → orders | 화면에서 주문번호를 보여주기 위해 |
| confirmed_date | date | NN | 구매확정일 (스냅샷) |
| unit_price | bigint | NN | 스냅샷 |
| quantity | int | NN | 스냅샷 |
| canceled_quantity | int | NN | 스냅샷 |
| sales_amount | bigint | NN | 단가 × 수량 |
| canceled_amount | bigint | NN | 단가 × 취소 수량 |
| confirmed_amount | bigint | NN | 판매액 − 부분취소액 |
| commission_rate | numeric(5,4) | NN | 적용한 수수료율 (스냅샷) |
| commission_amount | bigint | NN | 항목별 반올림 (AMT-R3) |
| payout_amount | bigint | NN | 확정 금액 − 수수료 |
| created_at | timestamptz | NN | |

> **이중 정산 방지의 핵심은 `order_item_id` 유니크 제약이다.** 배치 로직에 버그가 있어도 같은 항목이 두 정산에 들어가는 순간 DB가 거부한다 (FR-STL-05, ITEM-R5). 배치 대상은 "구매확정됐고 `settlement_items`에 아직 없는 항목"이다.

#### settlement_batch_runs: 배치 실행 이력

| 컬럼 | 타입 | 제약 | 설명 |
|---|---|---|---|
| id | bigint | PK | |
| base_date | date | NN | 실행 기준일 D |
| trigger_type | varchar(30) | NN | `SCHEDULED`, `MANUAL` |
| triggered_by | bigint | FK → admin_users | 수동 실행자 |
| status | varchar(30) | NN | `RUNNING`, `SUCCESS`, `PARTIAL`, `FAILED` |
| target_count | int | NN, 기본 0 | 대상 항목 수 |
| settlement_count | int | NN, 기본 0 | 만든·갱신한 정산 수 |
| error_count | int | NN, 기본 0 | 오류 항목 수 |
| started_at | timestamptz | NN | |
| finished_at | timestamptz | | 종료 시각. 멈춘 배치는 실패로 닫은 시각 |
| lease_until **[V9]** | timestamptz | `RUNNING`이면 필수 (CHECK) | 실행 기한. 지나도 `RUNNING`이면 멈춘 것으로 본다 (BAT-R7) |
| failure_reason **[V9]** | varchar(500) | | 실패 사유 |
| created_at | timestamptz | NN | |

- **동시 실행 방지 (BAT-R6):** `RUNNING`인 행이 하나만 있을 수 있도록 부분 유니크 인덱스를 둔다.
  ```sql
  CREATE UNIQUE INDEX uq_settlement_batch_runs_running
    ON settlement_batch_runs ((status)) WHERE status = 'RUNNING';
  ```
- **실행 기한 [V9]:** 기한이 비어 있는 `RUNNING` 행은 영영 닫을 수 없으므로 DB가 거부한다.
  ```sql
  ALTER TABLE settlement_batch_runs
    ADD COLUMN lease_until timestamptz,
    ADD COLUMN failure_reason varchar(500),
    ADD CONSTRAINT ck_settlement_batch_runs_lease_until
      CHECK (status <> 'RUNNING' OR lease_until IS NOT NULL);
  ```
- 셀러별 트랜잭션은 아래 문장으로 시작한다. 바뀐 행이 0이면 이미 닫힌 배치이므로 멈춘다 (BAT-R8).
  ```sql
  UPDATE settlement_batch_runs SET lease_until = :newLeaseUntil
   WHERE id = :batchRunId AND status = 'RUNNING';
  ```

#### settlement_batch_errors: 배치 오류 항목

| 컬럼 | 타입 | 제약 | 설명 |
|---|---|---|---|
| id | bigint | PK | |
| batch_run_id | bigint | NN, FK → settlement_batch_runs | |
| order_item_id | bigint | NN, FK → order_items | |
| error_type | varchar(50) | NN | `NO_COMMISSION_POLICY` (BAT-R4), `SELLER_FAILED` (BAT-R9) |
| message | varchar(500) | | |
| created_at | timestamptz | NN | |

- 셀러 한 곳의 정산이 통째로 실패하면 그 셀러의 대상 항목마다 한 줄씩 남긴다. `order_item_id`가 필수라서 셀러 단위로는 저장할 수 없다 (BAT-R9).

---

## 4. 인덱스

조회 화면과 배치가 실제로 쓰는 조건에만 만든다. PK·UQ는 자동으로 인덱스가 생기므로 뺐다.

| 테이블 | 인덱스 | 쓰는 곳 |
|---|---|---|
| orders | (`buyer_id`, `ordered_at` DESC) | 내 주문 내역 (BY-07) |
| orders | (`ordered_at`) | 주문 목록 기간 검색 (BO-20) |
| orders | (`status`, `expires_at`) | 미결제 주문 만료 스케줄러 |
| order_items | (`order_id`) | 주문 상세 |
| order_items | (`seller_id`, `status`) | 주문 목록 셀러 검색, 대시보드 |
| order_items | (`expected_settlement_date`) WHERE `status = 'CONFIRMED'` | 정산 배치 대상 조회 |
| order_items | (`status`) WHERE `status = 'PENDING_CONFIRM'` | 자동 구매확정 대상 조회 |
| payments | (`status`) WHERE `status = 'UNKNOWN'` | 확인필요 재확인 스케줄러. 오래된 `REQUESTED`는 이 인덱스에 없다 (8절 4번) |
| payment_cancel_requests **[V8]** | (`payment_id`) WHERE `status IN ('REQUESTED', 'UNKNOWN')` (유니크) | 끝나지 않은 취소 1건 제한, 취소 재확인 |
| payment_cancels | (`order_item_id`) | 주문 상세 취소 이력 |
| commission_policies | (`seller_id`, `start_date`) | 구매확정일 기준 수수료율 조회 |
| settlements | (`settlement_date`, `status`) | 정산 목록 (BO-30), 대시보드 |
| settlement_items | (`settlement_id`) | 정산 상세 |
| products | (`seller_id`, `status`) | 상품 목록 (BY-01) |

외래 키 컬럼에는 PostgreSQL이 인덱스를 자동으로 만들지 않는다. 위 표에 없는 외래 키는 조회 조건에 쓰이지 않는 것이라 일부러 뺐다. 확장 3(성능 개선)에서 실행 계획을 보고 조정한다.

---

## 5. 대표 조회 흐름

| 하는 일 | 테이블 경로 |
|---|---|
| 주문 상세 (BO-21) | `orders` → `order_items` → `payments` → `payment_cancels`, 끝나지 않은 `payment_cancel_requests` |
| 정산 상세 (BO-31) | `settlements` → `settlement_items` (→ `orders`로 주문번호) |
| 자동 구매확정 | `order_items`(PENDING_CONFIRM, `cancel_pending_quantity` = 0) + `orders.paid_at` |
| 미해결 취소가 있는 주문 (BO-20) | `order_items`에서 `cancel_pending_quantity` > 0. payment를 조회하지 않아도 된다 |
| 결제·취소 재확인 | `payments`(UNKNOWN, 5분 지난 REQUESTED), `payment_cancel_requests`(같은 기준) |
| 정산 배치 대상 | `order_items`(CONFIRMED, 정산 예정일 ≤ D) 중 `settlement_items`에 없는 것 → 셀러별 묶기 → `commission_policies`에서 구매확정일 기준 수수료율 |
| 대시보드 승인액 | `payments.amount` (approved_at 기준). 취소액을 빼지 않는다 (DSH-R2) |
| 대시보드 취소액 | `payment_cancels.cancel_amount` (canceled_at 기준) |
| 대시보드 미지급 정산액 | `settlements.payout_amount` (CALCULATED, CONFIRMED) |
| 대시보드 오늘 지급액 | `settlements.payout_amount` (PAID, paid_at 기준) |
| 대시보드 문제 배치 | `settlement_batch_runs` (FAILED, PARTIAL, finished_at 최근 24시간) |

---

## 6. 확장 단계에서 추가할 테이블 (미설계)

| 확장 | 테이블 | 용도 |
|---|---|---|
| 1 | `webhook_events` | 웹훅 수신 이력, 중복 판별 키 (FR-EXT-01, 02) |
| 2 | `pg_api_logs` | 토스 호출 요청·응답·소요 시간 (FR-EXT-05) |
| 2 | `reconciliation_runs`, `reconciliation_mismatches` | 대사 실행·불일치 (FR-EXT-03, 04) |
| 4 | `seller_users` | 셀러 로그인 계정 (FR-EXT-07) |
| 4 | `audit_logs` | 중요 작업 감사 로그 (FR-EXT-08). v1은 테이블 없이 구조화 로그로 남긴다 (NFR-17) |

---

## 7. 설계하면서 바뀐 것

03 업무 규칙과 다르게 정한 부분이다. 03 문서도 같이 고쳤다.

| # | 내용 | 이유 |
|---|---|---|
| 1 | 주문 항목에 `ORDERED`(결제 전) 상태 추가 | 주문 항목은 결제 전에 이미 만들어지는데, 03에는 결제 완료 이후 상태만 있었다 |
| 2 | 이중 정산 방지를 "주문 항목에 정산 ID 기록"에서 "`settlement_items.order_item_id` 유니크"로 변경 | 같은 정보를 두 테이블에 두지 않고, DB 제약 하나로 확실하게 막는다 |
| 3 | 주문 항목에 금액 컬럼을 두지 않음 | 단가 × 수량으로 계산 가능. 중복 저장은 불일치를 만든다 |
| 4 | `order_items.confirmed_by`에 FK → admin_users 추가 (#6) | 표에 FK 표시가 빠져 있었다. "외래 키는 모두 건다"(1절) 원칙에 맞췄다 |
| 5 | 인덱스(4절)는 테이블을 만드는 모듈별 마이그레이션 파일 안에 둔다 (#6) | 테이블과 인덱스를 한 파일에서 볼 수 있다 |
| 6 | `payment_cancel_requests` 추가 (2026-12-29) | `payment_cancels`는 `canceled_at`이 필수라서 결과를 모르는 취소를 저장할 수 없다. 상태 컬럼을 넣는 대신 테이블을 나눠 "한 번 기록하면 바꾸지 않는다"는 원칙을 지킨다 |
| 7 | `order_items.cancel_pending_quantity` 추가 (2026-12-29) | order는 payment를 조회할 수 없다(모듈 의존 방향). 취소가 진행 중인지 order가 스스로 알 수 있어야 한다 |
| 8 | `settlement_batch_runs`에 실행 기한 추가 (2026-12-29) | 배치 도중 서버가 죽으면 `RUNNING` 행이 남아 이후 배치가 모두 막힌다 |
| 9 | JPA 기준 설명을 MyBatis 기준으로 변경 (2026-12-29) | v1은 MyBatis로 구현한다. 테이블 구조는 바뀌지 않는다 |

## 8. 확인할 것

| # | 항목 | 제안 |
|---|---|---|
| 1 | 주문번호 형식 | **확정:** `ORD-yyyyMMdd-영숫자 8자리`. 토스 `orderId` 규칙(영문·숫자·`-`·`_`, 6~64자)을 지킨다 |
| 2 | 수수료 정책 기간 겹침 DB 제약 | **확정:** PostgreSQL 배제 제약까지 건다 (애플리케이션 검증 + DB 이중 방어) |
| 3 | V7~V9의 이름과 컬럼 | **제안:** 해당 기능을 만들 때 실제 코드와 맞춰 확정한다 |
| 4 | 오래된 `REQUESTED` 결제의 인덱스 | **보류:** v1은 데이터가 적어 추가하지 않는다. 성능 개선 때 실행 계획을 보고 정한다 |

## 9. 추가 마이그레이션 계획

V1~V6은 이미 적용됐으므로 고치지 않는다. 바뀌는 내용은 새 번호로 추가하고, 새 테이블과 컬럼에는 같은 파일에서 한글 주석을 단다 (1절).

| 번호 | 내용 | 만드는 때 |
|---|---|---|
| V7 order | `order_items.cancel_pending_quantity`와 CHECK 2개, `orders.status` 주석에 `PAYMENT_PROCESSING` 추가 | 주문 기능 |
| V8 payment | `payment_cancel_requests` 테이블과 부분 유니크 인덱스, `payment_cancels.cancel_request_id`, 거래 키 유니크 | 결제·취소 기능 |
| V9 settlement | `settlement_batch_runs.lease_until`, `failure_reason`, CHECK 1개 | 정산 기능 |

번호는 만드는 순서대로 붙인다. 중간에 다른 마이그레이션이 먼저 생기면 뒤로 밀린다.
