# 05. API 명세

| 항목 | 내용 |
|---|---|
| 상태 | 개정 (2026-12-31): 상품·수량으로 바로 주문, 취소 요청 키, 재조회 API, 대시보드 응답 |
| 표시 | 표시가 없으면 v1. **[v2]**는 v1에서 만들지 않는 API다. 번호는 바꾸지 않고 그대로 둔다 |
| 기준 | [02-requirements.md](02-requirements.md), [03-business-rules.md](03-business-rules.md), [04-erd.md](04-erd.md) |
| 용도 | 설계 기준과 규칙을 남긴다. 구현 후에는 springdoc-openapi(Swagger UI)가 최신 명세가 된다 (NFR-09) |

---

## 1. 공통 규칙

### 1.1 경로

| 구분 | 경로 | 인증 | 대상 |
|---|---|---|---|
| 구매자 | `/api/shop/**` | 구매자 세션 (일부 공개) | 구매자 Web |
| 백오피스 | `/api/admin/**` | 백오피스 세션 | 백오피스 Web |
| 외부 수신 | `/api/webhooks/**` | 서명 검증 (확장 1, **[v2]**) | 토스 |
| 운영 | `/actuator/health` | 공개 | 상태 확인 |

- Spring Security 설정을 `/api/shop/**`용과 `/api/admin/**`용 두 개로 나눈다 (FR-AUTH-09).
- 리소스 이름은 복수형 kebab-case: `/commission-policies`, `/settlement-batches`.
- 조회는 `GET`, 생성은 `POST`, 일부 수정은 `PATCH`, 삭제는 `DELETE`.
- 상태를 바꾸는 업무 동작(확정, 취소, 지급 등)은 `POST /{리소스}/{id}/{동작}` 형태로 쓴다. 예: `POST /api/admin/settlements/12/confirm`. 동작의 의미가 URL에 드러나서 읽기 쉽다.

### 1.2 인증·보안

| 항목 | 규칙 |
|---|---|
| 로그인 | JSON으로 아이디·비밀번호를 보내고, 성공하면 세션 쿠키(`HttpOnly`)를 받는다 |
| 인증 실패 | 401 `UNAUTHORIZED` |
| 권한 부족 | 403 `FORBIDDEN` (예: OPS가 사용자 관리 API 호출) |
| CSRF | 쿠키 방식 CSRF 토큰. 서버가 `XSRF-TOKEN` 쿠키를 주고, 프론트는 상태를 바꾸는 요청에 `X-XSRF-TOKEN` 헤더로 보낸다 (NFR-05) |

### 1.3 요청·응답 형식

| 항목 | 규칙 | 예 |
|---|---|---|
| 형식 | JSON, UTF-8 | |
| 필드 이름 | camelCase | `orderNumber`, `payoutAmount` |
| 금액 | 정수(원) | `20000` |
| 비율 | 소수 문자열 (정밀도 유지) | `"0.1000"` |
| 날짜 | `yyyy-MM-dd` | `"2026-12-09"` |
| 시각 | ISO-8601, 한국 시간 오프셋 포함 | `"2026-12-09T10:12:30+09:00"` |
| 상태값 | DB와 같은 영문 대문자 코드 | `"PENDING_CONFIRM"` |
| 개인정보 | 연락처는 가려서 응답 (NFR-07) | `"010-****-5678"` |

**성공 응답:** 감싸는 객체 없이 결과를 그대로 돌려준다. 생성은 201, 취소 결과를 아직 모르면 202(A-19), 나머지는 200.

**요청 키:** 취소(A-19)는 `Idempotency-Key` 헤더가 필수다. 화면이 취소 한 번마다 UUID 하나를 만들고, 다시 보낼 때도 같은 값을 쓴다 (CAN-R2).

**목록 응답 (페이징):** Spring Data `Pageable` 파라미터를 받고, 아래 형식으로 돌려준다.

```
GET /api/admin/orders?page=0&size=20&sort=orderedAt,desc
```
```json
{
  "content": [ { "...": "..." } ],
  "page": 0,
  "size": 20,
  "totalElements": 135,
  "totalPages": 7
}
```

`size` 최대값은 100이다. `page`는 0부터 센다.

`sort`는 API마다 정해 둔 필드만 받고, 그 외 값은 400으로 거부한다. MyBatis에서는 정렬 컬럼 이름을 SQL에 직접 넣어야 해서, 받은 값을 그대로 쓰면 SQL 삽입 공격에 뚫린다.

### 1.4 에러 응답

Spring Boot(3.x부터)의 표준 에러 형식인 **ProblemDetail (RFC 9457)**을 쓰고, 업무 에러 코드를 `code`에 담는다.

```json
{
  "title": "Conflict",
  "status": 409,
  "detail": "취소 가능한 수량(1개)을 넘었습니다.",
  "instance": "/api/admin/orders/31/items/77/cancel",
  "code": "CANCEL_QUANTITY_EXCEEDED",
  "traceId": "8f2c1a9e4b7d"
}
```

입력값 검증 실패(400)는 필드별 오류를 함께 준다.

```json
{
  "status": 400,
  "title": "Bad Request",
  "detail": "입력값을 확인해 주세요.",
  "code": "VALIDATION_FAILED",
  "errors": [
    { "field": "quantity", "message": "1 이상이어야 합니다." }
  ],
  "traceId": "8f2c1a9e4b7d"
}
```

- 프론트는 `code`로 분기하고, `detail`을 사용자에게 보여준다.
- `traceId`는 로그의 요청 추적 ID와 같다 (NFR-12). 문의가 오면 이 값으로 로그를 찾는다.
- 같은 값을 모든 응답(성공·401 포함)의 헤더 `X-Trace-Id`에도 넣는다. 에러 본문이 없는 응답도 이 헤더로 로그를 찾는다 (#8).
- `type`은 넣지 않는다. 값이 없는 필드는 응답에서 빠지고, RFC 9457에서 `type`이 없으면 `about:blank`로 간주한다 (#7 구현 중 확인).

---

## 2. API 목록

표기: 권한 **공개** 로그인 불필요 · **BUYER** 구매자 · **OPS** ADMIN과 OPS · **ADMIN** ADMIN만

### 2.1 구매자 API (`/api/shop`): 15개 중 v1 11개

| # | 메서드 | 경로 | 설명 | 권한 | 요구사항 | 화면 |
|---|---|---|---|---|---|---|
| S-01 | POST | `/api/shop/auth/signup` | 회원가입 | 공개 | FR-AUTH-07 | BY-05 |
| S-02 | GET | `/api/shop/auth/login-id/availability?loginId=` | 아이디 중복 확인 | 공개 | FR-AUTH-07 | BY-05 |
| S-03 | POST | `/api/shop/auth/login` | 로그인 | 공개 | FR-AUTH-08 | BY-06 |
| S-04 | POST | `/api/shop/auth/logout` | 로그아웃 | BUYER | FR-AUTH-08 | 공통 |
| S-05 | GET | `/api/shop/auth/me` | 내 정보 (로그인 여부 확인) | BUYER | FR-AUTH-08 | 공통 |
| S-06 | GET | `/api/shop/products` | 판매 중 상품 목록 | 공개 | FR-CAT-02, FR-SEL-03 | BY-01 |
| S-07 | GET | `/api/shop/cart` | **[v2]** 장바구니 조회 | BUYER | FR-ORD-11, 12 | BY-04 |
| S-08 | POST | `/api/shop/cart/items` | **[v2]** 장바구니 담기 (같은 상품이면 수량 합산) | BUYER | FR-ORD-01 | BY-01 |
| S-09 | PATCH | `/api/shop/cart/items/{cartItemId}` | **[v2]** 수량 변경 | BUYER | FR-ORD-11 | BY-04 |
| S-10 | DELETE | `/api/shop/cart/items/{cartItemId}` | **[v2]** 장바구니에서 빼기 | BUYER | FR-ORD-11 | BY-04 |
| S-11 | POST | `/api/shop/orders` | 주문 생성 (상품·수량 목록) | BUYER | FR-ORD-01 ~ 03, 13, 17 | BY-02 |
| S-12 | GET | `/api/shop/orders` | 내 주문 목록 | BUYER | FR-ORD-14 | BY-07 |
| S-13 | GET | `/api/shop/orders/{orderNumber}` | 내 주문 상세 | BUYER | FR-ORD-14 | BY-07 |
| S-14 | POST | `/api/shop/orders/{orderNumber}/items/{orderItemId}/confirm` | 구매확정 | BUYER | FR-ORD-15, 19 | BY-07 |
| S-15 | POST | `/api/shop/payments/confirm` | 결제 승인 | BUYER | FR-PAY-02 ~ 07, 14 | BY-03 |

- 구매자 API는 외부에 노출되는 주문 식별자로 `orderNumber`를 쓴다. 내부 `id`는 쓰지 않는다.
- 다른 구매자의 주문을 요청하면 (v2의 장바구니도 같다) 403이 아니라 404를 준다. 존재 여부도 알려주지 않기 위해서다 (FR-AUTH-11).
- 결제 실패·사용자 취소는 토스가 프론트의 실패 URL로 보내므로 서버 API가 없다. 주문은 결제대기로 남았다가 만료된다 (CFG-01).

### 2.2 백오피스 API (`/api/admin`): 34개 중 v1 23개

**인증·사용자**

| # | 메서드 | 경로 | 설명 | 권한 | 요구사항 | 화면 |
|---|---|---|---|---|---|---|
| A-01 | POST | `/api/admin/auth/login` | 로그인 | 공개 | FR-AUTH-01, 02 | CM-01 |
| A-02 | POST | `/api/admin/auth/logout` | 로그아웃 | OPS | FR-AUTH-03 | 공통 |
| A-03 | GET | `/api/admin/auth/me` | 내 정보·역할 (메뉴 표시용) | OPS | FR-AUTH-04 | 공통 |
| A-04 | GET | `/api/admin/users` | **[v2]** 사용자 목록 | ADMIN | FR-AUTH-05 | BO-50 |
| A-05 | POST | `/api/admin/users` | **[v2]** 사용자 등록 | ADMIN | FR-AUTH-05 | BO-50 |
| A-06 | PATCH | `/api/admin/users/{userId}` | **[v2]** 이름·역할 변경 | ADMIN | FR-AUTH-05 | BO-50 |
| A-07 | POST | `/api/admin/users/{userId}/lock` | **[v2]** 계정 잠금 | ADMIN | FR-AUTH-06 | BO-50 |
| A-08 | POST | `/api/admin/users/unlock` | 로그인 아이디로 잠금 해제 (실패 횟수 초기화) | ADMIN | FR-AUTH-06 | - (화면 없음) |

**셀러·수수료 정책**

| # | 메서드 | 경로 | 설명 | 권한 | 요구사항 | 화면 |
|---|---|---|---|---|---|---|
| A-09 | GET | `/api/admin/sellers` | 셀러 목록 (`name`, `status`) | OPS | FR-SEL-01 | BO-10 |
| A-10 | GET | `/api/admin/sellers/{sellerId}` | 셀러 상세 (현재 수수료율 포함) | OPS | FR-SEL-02 | BO-11 |
| A-11 | POST | `/api/admin/sellers` | **[v2]** 셀러 등록 (첫 수수료 정책 포함) | OPS | FR-SEL-02, SEL-R1 | BO-11 |
| A-12 | PATCH | `/api/admin/sellers/{sellerId}` | 정산 주기 수정. **[v2]** 이름·사업자 정보 수정 | OPS | FR-SEL-02 | BO-11 |
| A-13 | POST | `/api/admin/sellers/{sellerId}/suspend` | **[v2]** 셀러 정지 | OPS | FR-SEL-03 | BO-11 |
| A-14 | POST | `/api/admin/sellers/{sellerId}/activate` | **[v2]** 정지 해제 | OPS | FR-SEL-03 | BO-11 |
| A-15 | GET | `/api/admin/sellers/{sellerId}/commission-policies` | 수수료 정책 이력 | OPS | FR-SEL-06 | BO-12 |
| A-16 | POST | `/api/admin/sellers/{sellerId}/commission-policies` | 새 수수료 정책 등록 | OPS | FR-SEL-04, 05 | BO-12 |

**주문·취소·구매확정**

| # | 메서드 | 경로 | 설명 | 권한 | 요구사항 | 화면 |
|---|---|---|---|---|---|---|
| A-17 | GET | `/api/admin/orders` | 주문 목록 (`from`, `to`, `sellerId`, `orderStatus`, `paymentStatus`, `orderNumber`, `hasOpenCancel`) | OPS | FR-ORD-04 | BO-20 |
| A-18 | GET | `/api/admin/orders/{orderId}` | 주문 상세 (항목, 결제, 취소 이력, 끝나지 않은 취소 요청) | OPS | FR-ORD-05 | BO-21 |
| A-19 | POST | `/api/admin/orders/{orderId}/items/{orderItemId}/cancel` | 항목 수량 단위 취소 | OPS | FR-PAY-08 ~ 11, 15 | BO-21 |
| A-20 | POST | `/api/admin/orders/{orderId}/items/{orderItemId}/confirm` | 구매확정 (수동) | OPS | FR-ORD-07, 19 | BO-21 |
| A-34 | POST | `/api/admin/payments/{paymentId}/recheck` | 결과를 모르는 승인·취소를 토스에서 다시 조회 | OPS | FR-PAY-16 | BO-21 |

- `hasOpenCancel=true`이면 끝나지 않은 취소가 있는 주문만 나온다.
- 승인 결과를 모르는 주문은 `orderStatus=PAYMENT_PROCESSING`으로 찾는다. 방금 승인을 시작한 주문도 잠깐 함께 나온다.

**정산·배치**

| # | 메서드 | 경로 | 설명 | 권한 | 요구사항 | 화면 |
|---|---|---|---|---|---|---|
| A-21 | GET | `/api/admin/settlements` | 정산 목록 (`from`, `to`, `sellerId`, `status`) | OPS | FR-STL-06 | BO-30 |
| A-22 | GET | `/api/admin/settlements/{settlementId}` | 정산 상세 요약 | OPS | FR-STL-07 | BO-31 |
| A-23 | GET | `/api/admin/settlements/{settlementId}/items` | 정산 항목 목록 (페이징) | OPS | FR-STL-07 | BO-31 |
| A-24 | POST | `/api/admin/settlements/{settlementId}/confirm` | 정산 확정 | OPS | FR-STL-08, 09 | BO-31 |
| A-25 | POST | `/api/admin/settlements/confirm` | **[v2]** 정산 일괄 확정 (건별 결과) | OPS | FR-STL-08, STL-R4 | BO-30 |
| A-26 | POST | `/api/admin/settlements/{settlementId}/pay` | 지급 완료 처리 | OPS | FR-STL-10 | BO-31 |
| A-27 | GET | `/api/admin/settlement-batches` | 배치 실행 이력 | OPS | FR-STL-11 | BO-32 |
| A-28 | GET | `/api/admin/settlement-batches/{batchRunId}` | 배치 상세 (오류 항목, 실패 사유 포함) | OPS | FR-STL-11, 13, BAT-R4 | BO-32 |
| A-29 | POST | `/api/admin/settlement-batches` | 배치 수동 실행 (기준일 지정) | OPS | FR-STL-12 | BO-32 |

**휴일 [v2]**

| # | 메서드 | 경로 | 설명 | 권한 | 요구사항 | 화면 |
|---|---|---|---|---|---|---|
| A-30 | GET | `/api/admin/holidays?year=` | **[v2]** 연도별 휴일 목록 | ADMIN | FR-SYS-01 | BO-40 |
| A-31 | POST | `/api/admin/holidays` | **[v2]** 휴일 등록 | ADMIN | FR-SYS-01 | BO-40 |
| A-32 | DELETE | `/api/admin/holidays/{date}` | **[v2]** 휴일 삭제 | ADMIN | FR-SYS-02 | BO-40 |

**대시보드**

| # | 메서드 | 경로 | 설명 | 권한 | 요구사항 | 화면 |
|---|---|---|---|---|---|---|
| A-33 | GET | `/api/admin/dashboard` | 지표 카드, 7일 추이, 확인 필요 건수를 한 번에 | OPS | FR-DSH-01, 02, 04 | BO-01 |

> 대시보드는 화면 하나가 한 번에 쓰므로 API 하나로 묶었다. 차트별로 느려지면 나눈다.

**합계: v1 34개** (구매자 11, 백오피스 23). v2로 미룬 것은 15개(구매자 4, 백오피스 11)다.

---

## 3. 상세 명세 (주요 API)

모든 API를 여기서 다 풀지 않는다. 업무 규칙이 있거나 실수하기 쉬운 API만 적고, 나머지는 2절 목록과 Swagger로 충분하다.

### S-01 회원가입

`POST /api/shop/auth/signup` · 공개 · 201

```json
// 요청
{ "loginId": "buyer01", "password": "pass1234", "name": "홍길동", "phone": "010-1234-5678" }
// 응답
{ "buyerId": 5, "loginId": "buyer01", "name": "홍길동" }
```

| 검증 | 에러 |
|---|---|
| 아이디 4~20자 영문 소문자·숫자 | 400 `VALIDATION_FAILED` |
| 비밀번호 8자 이상, 영문+숫자 (ACC-R1) | 400 `VALIDATION_FAILED` |
| 연락처 형식 `010-0000-0000` | 400 `VALIDATION_FAILED` |
| 아이디 중복 | 409 `DUPLICATE_LOGIN_ID` |

### S-03 / A-01 로그인

`POST /api/shop/auth/login` · `POST /api/admin/auth/login` · 공개 · 200

```json
// 요청
{ "loginId": "ops01", "password": "pass1234" }
// 응답 (백오피스)
{ "userId": 2, "name": "김정산", "role": "OPS" }
```

| 상황 | 결과 |
|---|---|
| 성공 | 세션 쿠키 발급, 실패 횟수 0으로 초기화 |
| 아이디·비밀번호 틀림 | 401 `LOGIN_FAILED`. 아이디가 없는 경우와 비밀번호가 틀린 경우를 구분하지 않는다 |
| 5회째 실패 | 계정 잠금 후 401 `ACCOUNT_LOCKED` |
| 잠긴 계정 | 401 `ACCOUNT_LOCKED`. 구매자는 `detail`에 해제 시각을 알려준다 |

### S-06 상품 목록

`GET /api/shop/products?sellerId=&page=0&size=20` · 공개 · 200

```json
{
  "content": [
    { "productId": 10, "name": "무선 키보드", "price": 39000, "stockQuantity": 12,
      "sellerId": 1, "sellerName": "셀러1" }
  ],
  "page": 0, "size": 20, "totalElements": 42, "totalPages": 3
}
```

판매 중(`ON_SALE`)이고 셀러가 정상(`ACTIVE`)인 상품만 나온다.

### S-08 장바구니 담기 **[v2]**

`POST /api/shop/cart/items` · BUYER · 201

```json
// 요청
{ "productId": 10, "quantity": 2 }
// 응답
{ "cartItemId": 7, "productId": 10, "quantity": 3 }
```

- 이미 담긴 상품이면 수량을 더한다 (응답 `quantity`는 합산 결과).
- 판매 중이 아닌 상품: 409 `PRODUCT_NOT_ON_SALE`
- 담는 시점에는 재고를 잡지 않는다 (FR-ORD-13). 재고보다 많이 담는 것만 막는다: 409 `OUT_OF_STOCK`

### S-11 주문 생성

`POST /api/shop/orders` · BUYER · 201

```json
// 요청
{ "items": [ { "productId": 10, "quantity": 2 }, { "productId": 21, "quantity": 1 } ] }
// 응답
{
  "orderNumber": "ORD-20261209-A1B2C3D4",
  "orderName": "무선 키보드 외 1건",
  "totalAmount": 93000,
  "ordererName": "홍길동",
  "ordererPhone": "010-****-5678",
  "expiresAt": "2026-12-09T10:42:00+09:00",
  "items": [
    { "productName": "무선 키보드", "unitPrice": 39000, "quantity": 2, "sellerName": "셀러1" },
    { "productName": "마우스 패드", "unitPrice": 15000, "quantity": 1, "sellerName": "셀러2" }
  ]
}
```

- 금액은 서버가 현재 상품 가격으로 계산한다. 요청에 금액 필드가 없다 (FR-ORD-03).
- 프론트는 응답의 `totalAmount`를 화면에 보여주고, `orderNumber`, `orderName`, `totalAmount`로 토스 결제창을 연다. 상품 목록을 본 뒤 가격이 바뀌었어도 구매자는 이 금액을 보고 결제한다.
- 한 상품이라도 주문할 수 없으면 주문 전체를 만들지 않는다. 이때 재고를 잡아 두지는 않는다 (FR-ORD-13).

| 상황 | 에러 |
|---|---|
| 상품이 하나도 없음, 같은 상품이 두 번 들어 있음, 수량이 1 이상의 정수가 아님 | 400 `VALIDATION_FAILED` (FR-ORD-17) |
| 없는 상품, 판매 중지, 셀러 정지, 재고 부족 상품이 있음 | 409 `ORDER_ITEM_UNAVAILABLE`. `errors`에 상품별 사유를 담는다 |

```json
{
  "status": 409, "code": "ORDER_ITEM_UNAVAILABLE",
  "detail": "주문할 수 없는 상품이 있습니다.",
  "errors": [ { "productId": 21, "reason": "OUT_OF_STOCK", "availableQuantity": 0 } ]
}
```

`reason`은 `NOT_AVAILABLE`(없는 상품, 판매 중지, 셀러 정지)과 `OUT_OF_STOCK` 두 가지다. `availableQuantity`는 재고 부족일 때만 넣는다.

### S-15 결제 승인

`POST /api/shop/payments/confirm` · BUYER · 200

토스가 성공 URL로 보낸 값을 프론트가 그대로 서버에 전달한다.

```json
// 요청
{ "paymentKey": "tgen_20261209...", "orderId": "ORD-20261209-A1B2C3D4", "amount": 93000 }
// 응답
{ "orderNumber": "ORD-20261209-A1B2C3D4", "orderStatus": "PAID", "paymentStatus": "DONE",
  "amount": 93000, "approvedAt": "2026-12-09T10:13:05+09:00" }
```

**서버 처리 순서** (03 1.3, 5절 동시성. 트랜잭션 구분은 [06-architecture.md](06-architecture.md) 4.1)

1. **승인 준비 (트랜잭션 1):** 주문 행을 잠그고 현재 시각을 구한다. 내 주문이고, `PENDING_PAYMENT`이고, 만료 시각 전이고, 금액이 맞는지 확인한다. 결제를 `REQUESTED`로 저장하고, 재고를 차감하고, 주문을 `PAYMENT_PROCESSING`으로 바꾼다.
2. **토스 승인 호출 (트랜잭션 없음):** `Idempotency-Key`를 넣는다. 응답을 받지 못하면 조회 API로 한 번 확인한다.
3. **결과 저장 (트랜잭션 2):** 성공이면 결제 `DONE`, 주문 `PAID`. 거절이면 결제 `FAILED`, 주문 `FAILED`, 재고 복구. 모르면 결제만 `UNKNOWN`으로 바꾸고 나머지는 그대로 둔다.

| 상황 | 응답 |
|---|---|
| 승인 성공 | 200, `paymentStatus: "DONE"` |
| 이미 승인된 주문 (새로고침) | 200, 기존 결과 |
| 다른 요청이 승인을 처리하는 중 | 200, `orderStatus: "PAYMENT_PROCESSING"`, 현재 `paymentStatus`. 토스를 다시 호출하지 않는다 |
| 타임아웃·토스 장애로 결과를 모름 | 200, `paymentStatus: "UNKNOWN"`. 프론트는 "결제 확인 중" 화면을 보여주고 S-13으로 다시 조회한다 |
| 금액 불일치 | 400 `AMOUNT_MISMATCH` (승인 호출 안 함, 주문 `FAILED`) |
| 재고 부족 | 409 `OUT_OF_STOCK` (승인 호출 안 함, 주문 `FAILED`, ORD-R7) |
| 결제할 수 없는 주문 (만료·실패) | 409 `ORDER_NOT_PAYABLE` |
| 토스가 승인 거절 | 400 `PAYMENT_REJECTED`. `detail`에 토스 메시지, `pgCode`에 토스 에러 코드 |

> 결과를 모를 때 502를 주지 않는다. 구매자가 실패로 알고 다시 주문하면 두 번 결제될 수 있기 때문이다. `approvedAt`은 승인되기 전에는 응답에서 빠진다.

### S-13 내 주문 상세

`GET /api/shop/orders/{orderNumber}` · BUYER · 200

```json
{
  "orderNumber": "ORD-20261209-A1B2C3D4",
  "status": "PAID",
  "totalAmount": 93000,
  "paidAt": "2026-12-09T10:13:05+09:00",
  "payment": { "status": "PARTIAL_CANCELED", "amount": 93000, "canceledAmount": 15000 },
  "items": [
    { "orderItemId": 77, "productName": "무선 키보드", "unitPrice": 39000,
      "quantity": 2, "canceledQuantity": 0, "cancelPendingQuantity": 0,
      "status": "PENDING_CONFIRM", "confirmable": true },
    { "orderItemId": 78, "productName": "마우스 패드", "unitPrice": 15000,
      "quantity": 1, "canceledQuantity": 1, "cancelPendingQuantity": 0,
      "status": "CANCELED", "confirmable": false }
  ]
}
```

- `confirmable`은 서버가 계산해 준다. 프론트가 상태 규칙을 따로 구현하지 않게 하기 위해서다. 확정대기이고 `cancelPendingQuantity`가 0일 때만 `true`다 (ITEM-R3).
- 승인을 시작하지 않은 주문은 `payment`가 응답에서 빠진다.

### S-14 / A-20 구매확정

`POST /api/shop/orders/{orderNumber}/items/{orderItemId}/confirm` (구매자)
`POST /api/admin/orders/{orderId}/items/{orderItemId}/confirm` (OPS) · 200

요청 본문 없음.

```json
// 응답
{ "orderItemId": 77, "status": "CONFIRMED",
  "confirmedDate": "2026-12-09", "expectedSettlementDate": "2026-12-14" }
```

| 상황 | 에러 |
|---|---|
| 확정대기가 아님 (이미 확정, 취소됨) | 409 `ITEM_NOT_CONFIRMABLE` |
| 동시에 취소가 먼저 처리됨 | 409 `ITEM_NOT_CONFIRMABLE` (상태 재확인 결과) |
| 그 항목에 끝나지 않은 취소가 있음 | 409 `CANCEL_IN_PROGRESS` (ITEM-R3) |

### A-18 주문 상세 (백오피스)

`GET /api/admin/orders/{orderId}` · OPS · 200

```json
{
  "orderId": 31,
  "orderNumber": "ORD-20261209-A1B2C3D4",
  "status": "PAID",
  "orderer": { "buyerId": 5, "name": "홍길동", "phone": "010-****-5678" },
  "totalAmount": 93000,
  "orderedAt": "2026-12-09T10:12:00+09:00",
  "paidAt": "2026-12-09T10:13:05+09:00",
  "payment": {
    "paymentId": 25, "paymentKey": "tgen_20261209...", "status": "PARTIAL_CANCELED", "method": "CARD",
    "amount": 93000, "canceledAmount": 15000, "balanceAmount": 78000,
    "approvedAt": "2026-12-09T10:13:05+09:00", "lastCheckedAt": null
  },
  "items": [
    { "orderItemId": 77, "sellerId": 1, "sellerName": "셀러1", "productName": "무선 키보드",
      "unitPrice": 39000, "quantity": 2, "canceledQuantity": 0, "cancelPendingQuantity": 1,
      "status": "PENDING_CONFIRM", "cancelableQuantity": 1, "confirmable": false }
  ],
  "cancels": [
    { "cancelId": 3, "orderItemId": 78, "productName": "마우스 패드", "cancelQuantity": 1,
      "cancelAmount": 15000, "reason": "고객 요청", "canceledBy": "김정산",
      "canceledAt": "2026-12-09T11:00:00+09:00" }
  ],
  "openCancelRequests": [
    { "cancelRequestId": 12, "orderItemId": 77, "productName": "무선 키보드", "cancelQuantity": 1,
      "cancelAmount": 39000, "reason": "고객 요청", "status": "UNKNOWN", "requestedBy": "김정산",
      "requestedAt": "2026-12-09T11:20:00+09:00", "lastCheckedAt": "2026-12-09T11:30:00+09:00" }
  ]
}
```

- `cancels`는 성공한 취소, `openCancelRequests`는 아직 결과를 모르는 취소다. 한 결제에 끝나지 않은 취소는 1건뿐이므로 최대 1개다 (CAN-R1).
- 끝나지 않은 취소가 있으면 `cancelableQuantity`가 남아 있어도 새 취소는 거부된다. 화면은 취소 버튼을 막고 재조회(A-34) 버튼을 보여준다.

### A-19 항목 취소

`POST /api/admin/orders/{orderId}/items/{orderItemId}/cancel` · OPS · 200 또는 202

```json
// 요청 헤더: Idempotency-Key: 3f0c8f0e-6a54-4d0b-9a57-0d6c1f6a2b11
{ "quantity": 1, "reason": "고객 요청" }
// 응답 200 (취소 완료)
{ "cancelRequestId": 12, "status": "SUCCEEDED", "cancelId": 4, "orderItemId": 77,
  "cancelQuantity": 1, "cancelAmount": 39000,
  "itemStatus": "PENDING_CONFIRM", "paymentStatus": "PARTIAL_CANCELED", "balanceAmount": 39000 }
// 응답 202 (결과를 아직 모름)
{ "cancelRequestId": 12, "status": "UNKNOWN", "orderItemId": 77,
  "cancelQuantity": 1, "cancelAmount": 39000 }
```

**서버 처리 순서** (03 1.6)

1. **취소 준비 (트랜잭션 1):** 결제 행을 잠그고 같은 요청 키가 있는지 먼저 본다. 없으면 끝나지 않은 취소, 항목 상태, 취소 가능 수량을 확인하고, 취소 요청을 `REQUESTED`로 저장하면서 취소 진행 수량을 늘린다.
2. **토스 부분취소 호출 (트랜잭션 없음):** `cancelAmount = 단가 × 수량`, 취소 사유 앞에 `[CR-12]`를 붙이고, 멱등 키는 `cancel-12`를 쓴다.
3. **결과 저장 (트랜잭션 2):** 성공이면 취소 이력, 결제, 항목, 재고, 주문을 한 번에 반영한다. 거절이면 요청을 `FAILED`로 바꾸고 취소 진행 수량을 푼다. 모르면 `UNKNOWN`으로 둔다.

| 상황 | 응답 |
|---|---|
| 취소 성공 | 200 |
| 타임아웃·토스 장애·"이전 요청 처리 중" 응답 | 202, `status: "UNKNOWN"`. 스케줄러가 다시 확인한다 |
| 같은 키, 같은 내용으로 다시 보냄 | 기존 결과를 그대로 준다. 성공이면 200, 아직 모르면 202, 거절이면 400 `PG_CANCEL_REJECTED` |
| 요청 키가 없거나 100자를 넘음, 사유가 비었거나 150자를 넘음, 수량이 1보다 작음 | 400 `VALIDATION_FAILED` |
| 같은 키인데 주문·항목·수량·사유·처리자 중 하나라도 다름 | 409 `IDEMPOTENCY_KEY_REUSED` |
| 같은 결제에 끝나지 않은 다른 취소가 있음 (다른 항목이어도) | 409 `CANCEL_IN_PROGRESS` |
| 구매확정됐거나 이미 취소된 항목 | 409 `ITEM_NOT_CANCELABLE` |
| 취소 가능 수량보다 많이 취소 | 400 `CANCEL_QUANTITY_EXCEEDED` |
| 토스가 취소 거절 | 400 `PG_CANCEL_REJECTED`. `pgCode`에 토스 에러 코드. 다시 취소하려면 새 키를 쓴다 |

### A-34 결제·취소 재조회

`POST /api/admin/payments/{paymentId}/recheck` · OPS · 200

스케줄러가 10분마다 하는 재확인(CFG-06)을 지금 바로 한 번 실행한다. 운영자가 결과를 직접 입력하는 기능은 없다.

```json
// 요청: 승인 재조회
{ "type": "PAYMENT" }
// 요청: 취소 재조회
{ "type": "CANCEL", "cancelRequestId": 12 }
// 응답
{ "paymentId": 25, "type": "CANCEL", "cancelRequestId": 12,
  "resolved": true, "status": "SUCCEEDED", "lastCheckedAt": "2026-12-09T11:35:00+09:00" }
```

- `status`는 `PAYMENT`이면 결제 상태, `CANCEL`이면 취소 요청 상태다. `resolved`가 `false`이면 아직 결과를 모른다는 뜻이다.
- 이미 끝난 건을 다시 조회하면 토스를 호출하지 않고 저장된 결과를 준다. 두 번 눌러도 한 번만 반영된다 (PAY-R6, CAN-R4).

| 상황 | 에러 |
|---|---|
| `CANCEL`인데 `cancelRequestId`가 없음 | 400 `VALIDATION_FAILED` |
| 없는 결제, 또는 그 결제의 취소 요청이 아님 | 404 `NOT_FOUND` |
| 토스 조회 실패 | 502 `PG_UNAVAILABLE`. 상태는 바꾸지 않는다 |

### A-08 백오피스 계정 잠금 해제

`POST /api/admin/users/unlock` · ADMIN · 200

```json
// 요청
{ "loginId": "ops" }
// 응답
{ "loginId": "ops", "status": "ACTIVE" }
```

- 잠금과 실패 횟수만 초기화한다. 역할과 비밀번호는 바꾸지 않는다 (ACC-R4). 잠기지 않은 계정이면 실패 횟수만 0이 된다.
- v1에는 사용자 목록이 없어 `userId`를 알 방법이 없다. 그래서 로그인 아이디로 지정한다.
- 없는 아이디: 404 `NOT_FOUND`. 마지막 ADMIN이 잠긴 경우는 이 API로 풀 수 없다 (ACC-R5).

### A-12 셀러 정산 주기 수정

`PATCH /api/admin/sellers/{sellerId}` · OPS · 200

```json
// 요청
{ "settlementCycleDays": 5 }
// 응답
{ "sellerId": 1, "name": "셀러1", "status": "ACTIVE", "settlementCycleDays": 5 }
```

- v1은 정산 주기만 바꾼다. 1보다 작으면 400 `VALIDATION_FAILED`.
- 이미 구매확정된 항목의 정산 예정일은 바뀌지 않는다 (SEL-R4).

### A-11 셀러 등록 **[v2]**

`POST /api/admin/sellers` · OPS · 201

```json
// 요청
{
  "name": "셀러1",
  "businessNumber": "123-45-67890",
  "settlementCycleDays": 3,
  "initialCommission": { "commissionRate": "0.1000", "startDate": "2026-12-10" }
}
// 응답
{ "sellerId": 1, "name": "셀러1", "status": "ACTIVE", "settlementCycleDays": 3 }
```

| 상황 | 에러 |
|---|---|
| 첫 수수료 정책 누락 | 400 `VALIDATION_FAILED` (SEL-R1) |
| 사업자번호 중복 | 409 `DUPLICATE_BUSINESS_NUMBER` |

### A-16 수수료 정책 등록

`POST /api/admin/sellers/{sellerId}/commission-policies` · OPS · 201

```json
// 요청
{ "commissionRate": "0.0800", "startDate": "2027-01-01", "endDate": null }
// 응답
{ "policyId": 9, "commissionRate": "0.0800", "startDate": "2027-01-01", "endDate": null,
  "closedPreviousPolicy": { "policyId": 4, "endDate": "2026-12-31" } }
```

- 기존 무기한 정책이 있으면 `endDate`를 새 시작일 전날로 자동으로 닫고, 그 결과를 응답에 알려준다.
- 시작일은 **내일 이후**만 허용한다 (SEL-R3). 오늘이나 과거로 등록하면 이미 구매확정된 항목의 수수료율이 소급해서 바뀌기 때문이다.

| 상황 | 에러 |
|---|---|
| 기간 겹침 (닫을 수 없는 기존 정책과 겹침) | 409 `COMMISSION_PERIOD_OVERLAP` |
| 시작일이 오늘 이전 | 400 `INVALID_COMMISSION_START_DATE` |
| 수수료율이 0 ~ 1 밖 | 400 `VALIDATION_FAILED` |

### A-22 정산 상세

`GET /api/admin/settlements/{settlementId}` · OPS · 200

```json
{
  "settlementId": 12,
  "seller": { "sellerId": 1, "name": "셀러1" },
  "settlementDate": "2026-12-14",
  "status": "CALCULATED",
  "itemCount": 25,
  "salesAmount": 500000,
  "canceledAmount": 20000,
  "confirmedAmount": 480000,
  "commissionAmount": 48000,
  "payoutAmount": 432000,
  "batchRunId": 40,
  "confirmedAt": null, "confirmedBy": null,
  "paidAt": null, "paidBy": null
}
```

정산 항목은 개수가 많을 수 있어 A-23으로 따로 페이징 조회한다.

### A-24 / A-26 정산 확정 · 지급 완료

`POST /api/admin/settlements/{settlementId}/confirm` · `.../pay` · OPS · 200 · 요청 본문 없음

```json
{ "settlementId": 12, "status": "CONFIRMED", "confirmedAt": "2026-12-14T09:30:00+09:00" }
```

| 상황 | 에러 |
|---|---|
| 확정: 계산됨 상태가 아님 | 409 `SETTLEMENT_NOT_CONFIRMABLE` |
| 지급: 확정 상태가 아님 | 409 `SETTLEMENT_NOT_PAYABLE` |

### A-25 정산 일괄 확정 **[v2]**

`POST /api/admin/settlements/confirm` · OPS · 200

```json
// 요청
{ "settlementIds": [12, 13, 14] }
// 응답
{
  "requestedCount": 3, "successCount": 2, "failureCount": 1,
  "results": [
    { "settlementId": 12, "success": true },
    { "settlementId": 13, "success": true },
    { "settlementId": 14, "success": false, "code": "SETTLEMENT_NOT_CONFIRMABLE" }
  ]
}
```

일부가 실패해도 200이다. 건별 결과를 보고 화면이 실패 건을 표시한다 (STL-R4). 한 번에 최대 100건.

### A-29 정산 배치 수동 실행

`POST /api/admin/settlement-batches` · OPS · 201

```json
// 요청
{ "baseDate": "2026-12-14" }
// 응답
{
  "batchRunId": 41, "baseDate": "2026-12-14", "triggerType": "MANUAL", "status": "SUCCESS",
  "targetCount": 25, "settlementCount": 3, "errorCount": 0,
  "startedAt": "2026-12-09T15:00:00+09:00", "finishedAt": "2026-12-09T15:00:02+09:00"
}
```

- 실행이 끝날 때까지 기다렸다가 결과를 돌려준다. v1 데이터 양에서는 몇 초 안에 끝난다. 오래 걸리게 되면 확장 3에서 비동기로 바꾼다.
- `status`는 `SUCCESS`, `PARTIAL`(일부 항목을 정산하지 못함), `FAILED`(배치 자체가 멈춤) 중 하나다. `FAILED`면 `failureReason`을 함께 준다. A-27, A-28도 같다.
- 실행 기한이 지난 `RUNNING` 배치가 남아 있으면 먼저 실패로 닫고 새로 실행한다 (BAT-R7).

| 상황 | 에러 |
|---|---|
| 실행 기한이 지나지 않은 배치가 실행 중 | 409 `BATCH_ALREADY_RUNNING` (BAT-R6) |
| 미래 날짜 (local 외 프로필) | 400 `FUTURE_BASE_DATE_NOT_ALLOWED` |

### A-32 휴일 삭제 **[v2]**

`DELETE /api/admin/holidays/2026-12-25` · ADMIN · 204

| 상황 | 에러 |
|---|---|
| 지난 휴일이고 정산 예정일 계산에 쓰였음 | 409 `HOLIDAY_IN_USE` (FR-SYS-02) |
| 없는 날짜 | 404 `NOT_FOUND` |

### A-33 대시보드

`GET /api/admin/dashboard` · OPS · 200

```json
{
  "asOf": "2026-12-09T15:00:00+09:00",
  "timeZone": "Asia/Seoul",
  "currency": "KRW",
  "cards": {
    "approvedToday": 180000,
    "canceledToday": 50000,
    "unpaidSettlement": 3420000,
    "paidToday": 92000
  },
  "daily": [
    { "date": "2026-12-03", "approved": 830000, "canceled": 20000 },
    { "date": "2026-12-04", "approved": 0, "canceled": 0 }
  ],
  "alerts": {
    "reviewPayments": 1,
    "reviewCancelRequests": 2,
    "problemBatchRuns24h": 0
  }
}
```

(`daily`는 실제로 항상 7개다. 예시는 2개만 적었다)

| 필드 | 뜻 | 기준 |
|---|---|---|
| `asOf` | 기준 시각. 모든 숫자를 이 시각으로 계산한다 | DSH-R1 |
| `approvedToday` | 오늘 승인액. 나중에 취소되어도 줄지 않는다 | DSH-R2 |
| `canceledToday` | 오늘 취소액 | DSH-R3 |
| `unpaidSettlement` | 미지급 정산액 | DSH-R4 |
| `paidToday` | 오늘 지급액 | DSH-R5 |
| `daily` | 오늘을 포함한 7일의 승인·취소. 날짜 오름차순, 거래가 없는 날은 0 | DSH-R6 |
| `reviewPayments` | 확인이 필요한 결제 건수 | DSH-R7 |
| `reviewCancelRequests` | 확인이 필요한 취소 요청 건수 | DSH-R7 |
| `problemBatchRuns24h` | 최근 24시간의 실패·부분 성공 배치 건수 | DSH-R8 |

- 결제와 취소 건수는 합치지 않는다. 합치면 무엇을 확인해야 하는지 알 수 없다.
- 날짜를 지정하는 `baseDate`는 없앴다. 항상 지금을 기준으로 한다.
- **[v2]** 셀러 매출 상위 5와 정산 상태별 건수 (FR-DSH-03).

---

## 4. 에러 코드 목록

| 코드 | HTTP | 의미 | 주로 나는 곳 |
|---|---|---|---|
| `VALIDATION_FAILED` | 400 | 입력값 검증 실패 (`errors`에 필드별 사유) | 전체 |
| `UNAUTHORIZED` | 401 | 로그인 필요 | 전체 |
| `FORBIDDEN` | 403 | 권한 없음 | 백오피스 |
| `NOT_FOUND` | 404 | 대상 없음 (남의 주문 포함) | 전체 |
| `INTERNAL_ERROR` | 500 | 예상하지 못한 오류 (`traceId`로 로그 확인) | 전체 |
| `LOGIN_FAILED` | 401 | 아이디·비밀번호 틀림 | S-03, A-01 |
| `ACCOUNT_LOCKED` | 401 | 계정 잠김 | S-03, A-01 |
| `DUPLICATE_LOGIN_ID` | 409 | 아이디 중복 | S-01 (v2: A-05) |
| `DUPLICATE_BUSINESS_NUMBER` | 409 | **[v2]** 사업자번호 중복 | A-11 |
| `COMMISSION_PERIOD_OVERLAP` | 409 | 수수료 정책 기간 겹침 | A-16 |
| `INVALID_COMMISSION_START_DATE` | 400 | 수수료 정책 시작일이 오늘 이전 | A-16 |
| `PRODUCT_NOT_ON_SALE` | 409 | **[v2]** 판매 중이 아닌 상품 | S-08 |
| `OUT_OF_STOCK` | 409 | 승인 시점에 재고 부족 | S-15 (v2: S-08) |
| `CART_ITEM_NOT_FOUND` | 404 | **[v2]** 장바구니에 없는 항목 | S-09, S-10 |
| `CART_ITEM_CHANGED` | 409 | **[v2]** 장바구니로 주문할 때 상품 상태가 바뀜 | (v2 장바구니 주문) |
| `ORDER_ITEM_UNAVAILABLE` **[추가]** | 409 | 주문할 수 없는 상품이 있음 (`errors`에 상품별 사유) | S-11 |
| `ORDER_NOT_PAYABLE` | 409 | 결제할 수 없는 주문 (만료·실패) | S-15 |
| `AMOUNT_MISMATCH` | 400 | 결제 금액이 주문 금액과 다름 | S-15 |
| `PAYMENT_REJECTED` | 400 | 토스가 승인 거절 | S-15 |
| `PG_CANCEL_REJECTED` | 400 | 토스가 취소 거절 | A-19 |
| `PG_UNAVAILABLE` | 502 | 토스 조회 실패. 승인·취소에서는 쓰지 않고 `UNKNOWN`으로 응답한다 | A-34 |
| `ITEM_NOT_CONFIRMABLE` | 409 | 구매확정할 수 없는 항목 | S-14, A-20 |
| `ITEM_NOT_CANCELABLE` | 409 | 취소할 수 없는 항목 | A-19 |
| `CANCEL_QUANTITY_EXCEEDED` | 400 | 취소 가능 수량보다 많이 취소 | A-19 |
| `CANCEL_IN_PROGRESS` **[추가]** | 409 | 끝나지 않은 취소가 있음 | A-19, S-14, A-20 |
| `IDEMPOTENCY_KEY_REUSED` **[추가]** | 409 | 같은 요청 키를 다른 내용에 씀 | A-19 |
| `SETTLEMENT_NOT_CONFIRMABLE` | 409 | 확정할 수 없는 정산 | A-24 (v2: A-25) |
| `SETTLEMENT_NOT_PAYABLE` | 409 | 지급 처리할 수 없는 정산 | A-26 |
| `BATCH_ALREADY_RUNNING` | 409 | 배치 실행 중 | A-29 |
| `FUTURE_BASE_DATE_NOT_ALLOWED` | 400 | 운영에서 미래 기준일 실행 | A-29 |
| `HOLIDAY_IN_USE` | 409 | **[v2]** 계산에 쓰인 지난 휴일 삭제 | A-32 |
| `DUPLICATE_HOLIDAY` | 409 | **[v2]** 이미 등록된 휴일 | A-31 |

전체 32개다. 29개는 이미 `ErrorCode`에 있고, **[추가]** 3개는 해당 기능을 만들 때 넣는다.

**HTTP 상태 사용 기준**
- 202: 요청은 받았지만 결과를 아직 모름 (취소)
- 400: 요청 자체가 잘못됨 (값, 금액, 수량)
- 404: 대상이 없거나 볼 권한이 없음
- 409: 요청은 맞지만 **지금 상태**에서는 할 수 없음 (이미 확정됨, 재고 없음, 취소 진행 중, 실행 중)
- 502: 외부(토스) 문제

---

## 5. 확장 단계 API (v2, 미설계)

| 확장 | 메서드 | 경로 | 설명 |
|---|---|---|---|
| 1 | POST | `/api/webhooks/toss` | 웹훅 수신 (서명 검증, 10초 안에 200) |
| 1 | GET | `/api/admin/webhook-events` | 웹훅 수신 이력 (BO-71) |
| 2 | POST | `/api/admin/reconciliations` | 대사 실행 |
| 2 | GET | `/api/admin/reconciliations/{id}/mismatches` | 불일치 목록 (BO-60) |
| 2 | POST | `/api/admin/reconciliation-mismatches/{id}/resolve` | 불일치 처리 (BO-61) |
| 2 | GET | `/api/admin/pg-logs` | 외부 연동 로그 (BO-70) |
| 4 | GET | `/api/seller/orders`, `/api/seller/settlements` | 셀러 본인 조회 (SE-01, 02) |

---

## 6. 설계하면서 찾은 것

| # | 내용 | 처리 |
|---|---|---|
| 1 | 수수료 정책을 오늘이나 과거 날짜로 등록하면, 아직 정산 안 된 구매확정 항목의 수수료율이 소급해서 바뀐다 | **확정:** 시작일은 내일 이후만 허용 (03 SEL-R3) |
| 2 | 셀러의 정산 주기(D+n)를 바꾸면 이미 확정된 항목은? | 이미 계산된 정산 예정일은 그대로 두고, 이후 구매확정부터 새 주기를 적용한다 (DAY-R3와 같은 원칙) |
| 3 | 결제 승인 중 재고를 차감했는데 승인이 실패하면? | 실패가 **확정된 때만** 되돌린다. 결과를 모르는 동안은 그대로 둔다 (S-15, PAY-R5) |
| 4 | 같은 브라우저에서 구매자와 백오피스에 동시에 로그인하면? | 고려하지 않는다. 테스트할 때는 다른 브라우저나 시크릿 창을 쓴다 |
| 5 | 성공 응답을 `{ success, data }`로 감쌀지 | **확정:** 감싸지 않는다. 에러만 ProblemDetail로 통일한다 (02 NFR-08) |
| 6 | 상품을 본 뒤 주문하기 전에 가격이 바뀌면? (2026-12-31) | 별도 에러를 두지 않는다. 서버가 계산한 금액을 응답으로 보여주고 결제한다 (S-11) |
| 7 | 토스 장애 때 502를 주면 구매자나 OPS가 실패로 안다 (2026-12-31) | 승인은 200 + `UNKNOWN`, 취소는 202로 바꿨다. 실제로는 처리됐을 수 있기 때문이다 (S-15, A-19) |
| 8 | 같은 수량을 한 번 더 취소하는 것과 재전송을 구별할 수 없다 (2026-12-31) | `Idempotency-Key` 헤더로 구별한다 (A-19) |
| 9 | 사용자 목록이 v2로 가면 잠긴 계정의 `userId`를 알 수 없다 (2026-12-31) | 로그인 아이디로 지정하게 A-08 경로를 바꿨다 |

## 7. 확인할 것

| # | 항목 | 결정 |
|---|---|---|
| 1 | 수수료 정책 시작일 | **확정:** 내일 이후만 허용 |
| 2 | 응답 형식 | **확정:** 성공은 결과 그대로, 에러는 ProblemDetail + `code` |
| 3 | 대시보드 셀러 매출 상위 5 기간 | **[v2]** 확정: 기준일이 속한 달 |
| 4 | 결제·취소 재조회 API | **확정:** A-34 하나로 처리하고 `type`으로 구분. ADMIN과 OPS 모두 사용 |
| 5 | A-34의 요청·응답 필드 이름 | **제안:** 구현하면서 조정할 수 있다 |
