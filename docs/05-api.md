# 05. API 명세

| 항목 | 내용 |
|---|---|
| 상태 | 초안 (2026-12-09) |
| 기준 | [02-requirements.md](02-requirements.md), [03-business-rules.md](03-business-rules.md), [04-erd.md](04-erd.md) |
| 용도 | 설계 기준과 규칙을 남긴다. 구현 후에는 springdoc-openapi(Swagger UI)가 최신 명세가 된다 (NFR-09) |

---

## 1. 공통 규칙

### 1.1 경로

| 구분 | 경로 | 인증 | 대상 |
|---|---|---|---|
| 구매자 | `/api/shop/**` | 구매자 세션 (일부 공개) | 구매자 Web |
| 백오피스 | `/api/admin/**` | 백오피스 세션 | 백오피스 Web |
| 외부 수신 | `/api/webhooks/**` | 서명 검증 (확장 1) | 토스 |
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

**성공 응답:** 감싸는 객체 없이 결과를 그대로 돌려준다. 생성은 201, 나머지는 200.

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

### 2.1 구매자 API (`/api/shop`) — 15개

| # | 메서드 | 경로 | 설명 | 권한 | 요구사항 | 화면 |
|---|---|---|---|---|---|---|
| S-01 | POST | `/api/shop/auth/signup` | 회원가입 | 공개 | FR-AUTH-07 | BY-05 |
| S-02 | GET | `/api/shop/auth/login-id/availability?loginId=` | 아이디 중복 확인 | 공개 | FR-AUTH-07 | BY-05 |
| S-03 | POST | `/api/shop/auth/login` | 로그인 | 공개 | FR-AUTH-08 | BY-06 |
| S-04 | POST | `/api/shop/auth/logout` | 로그아웃 | BUYER | FR-AUTH-08 | 공통 |
| S-05 | GET | `/api/shop/auth/me` | 내 정보 (로그인 여부 확인) | BUYER | FR-AUTH-08 | 공통 |
| S-06 | GET | `/api/shop/products` | 판매 중 상품 목록 | 공개 | FR-CAT-02, FR-SEL-03 | BY-01 |
| S-07 | GET | `/api/shop/cart` | 장바구니 조회 | BUYER | FR-ORD-11, 12 | BY-04 |
| S-08 | POST | `/api/shop/cart/items` | 장바구니 담기 (같은 상품이면 수량 합산) | BUYER | FR-ORD-01 | BY-01 |
| S-09 | PATCH | `/api/shop/cart/items/{cartItemId}` | 수량 변경 | BUYER | FR-ORD-11 | BY-04 |
| S-10 | DELETE | `/api/shop/cart/items/{cartItemId}` | 장바구니에서 빼기 | BUYER | FR-ORD-11 | BY-04 |
| S-11 | POST | `/api/shop/orders` | 주문 생성 (장바구니 선택 항목) | BUYER | FR-ORD-02, 03, 13 | BY-02 |
| S-12 | GET | `/api/shop/orders` | 내 주문 목록 | BUYER | FR-ORD-14 | BY-07 |
| S-13 | GET | `/api/shop/orders/{orderNumber}` | 내 주문 상세 | BUYER | FR-ORD-14 | BY-07 |
| S-14 | POST | `/api/shop/orders/{orderNumber}/items/{orderItemId}/confirm` | 구매확정 | BUYER | FR-ORD-15 | BY-07 |
| S-15 | POST | `/api/shop/payments/confirm` | 결제 승인 | BUYER | FR-PAY-02 ~ 07 | BY-03 |

- 구매자 API는 외부에 노출되는 주문 식별자로 `orderNumber`를 쓴다. 내부 `id`는 쓰지 않는다.
- 다른 구매자의 주문·장바구니를 요청하면 403이 아니라 404를 준다. 존재 여부도 알려주지 않기 위해서다 (FR-AUTH-11).
- 결제 실패·사용자 취소는 토스가 프론트의 실패 URL로 보내므로 서버 API가 없다. 주문은 결제대기로 남았다가 만료된다 (CFG-01).

### 2.2 백오피스 API (`/api/admin`) — 33개

**인증·사용자**

| # | 메서드 | 경로 | 설명 | 권한 | 요구사항 | 화면 |
|---|---|---|---|---|---|---|
| A-01 | POST | `/api/admin/auth/login` | 로그인 | 공개 | FR-AUTH-01, 02 | CM-01 |
| A-02 | POST | `/api/admin/auth/logout` | 로그아웃 | OPS | FR-AUTH-03 | 공통 |
| A-03 | GET | `/api/admin/auth/me` | 내 정보·역할 (메뉴 표시용) | OPS | FR-AUTH-04 | 공통 |
| A-04 | GET | `/api/admin/users` | 사용자 목록 | ADMIN | FR-AUTH-05 | BO-50 |
| A-05 | POST | `/api/admin/users` | 사용자 등록 | ADMIN | FR-AUTH-05 | BO-50 |
| A-06 | PATCH | `/api/admin/users/{userId}` | 이름·역할 변경 | ADMIN | FR-AUTH-05 | BO-50 |
| A-07 | POST | `/api/admin/users/{userId}/lock` | 계정 잠금 | ADMIN | FR-AUTH-06 | BO-50 |
| A-08 | POST | `/api/admin/users/{userId}/unlock` | 잠금 해제 (실패 횟수 초기화) | ADMIN | FR-AUTH-06 | BO-50 |

**셀러·수수료 정책**

| # | 메서드 | 경로 | 설명 | 권한 | 요구사항 | 화면 |
|---|---|---|---|---|---|---|
| A-09 | GET | `/api/admin/sellers` | 셀러 목록 (`name`, `status`) | OPS | FR-SEL-01 | BO-10 |
| A-10 | GET | `/api/admin/sellers/{sellerId}` | 셀러 상세 (현재 수수료율 포함) | OPS | FR-SEL-02 | BO-11 |
| A-11 | POST | `/api/admin/sellers` | 셀러 등록 (첫 수수료 정책 포함) | OPS | FR-SEL-02, SEL-R1 | BO-11 |
| A-12 | PATCH | `/api/admin/sellers/{sellerId}` | 셀러 정보·정산 주기 수정 | OPS | FR-SEL-02 | BO-11 |
| A-13 | POST | `/api/admin/sellers/{sellerId}/suspend` | 셀러 정지 | OPS | FR-SEL-03 | BO-11 |
| A-14 | POST | `/api/admin/sellers/{sellerId}/activate` | 정지 해제 | OPS | FR-SEL-03 | BO-11 |
| A-15 | GET | `/api/admin/sellers/{sellerId}/commission-policies` | 수수료 정책 이력 | OPS | FR-SEL-06 | BO-12 |
| A-16 | POST | `/api/admin/sellers/{sellerId}/commission-policies` | 새 수수료 정책 등록 | OPS | FR-SEL-04, 05 | BO-12 |

**주문·취소·구매확정**

| # | 메서드 | 경로 | 설명 | 권한 | 요구사항 | 화면 |
|---|---|---|---|---|---|---|
| A-17 | GET | `/api/admin/orders` | 주문 목록 (`from`, `to`, `sellerId`, `orderStatus`, `paymentStatus`, `orderNumber`) | OPS | FR-ORD-04 | BO-20 |
| A-18 | GET | `/api/admin/orders/{orderId}` | 주문 상세 (항목, 결제, 취소 이력) | OPS | FR-ORD-05 | BO-21 |
| A-19 | POST | `/api/admin/orders/{orderId}/items/{orderItemId}/cancel` | 항목 수량 단위 취소 | OPS | FR-PAY-08 ~ 11 | BO-21 |
| A-20 | POST | `/api/admin/orders/{orderId}/items/{orderItemId}/confirm` | 구매확정 (수동) | OPS | FR-ORD-07 | BO-21 |

**정산·배치**

| # | 메서드 | 경로 | 설명 | 권한 | 요구사항 | 화면 |
|---|---|---|---|---|---|---|
| A-21 | GET | `/api/admin/settlements` | 정산 목록 (`from`, `to`, `sellerId`, `status`) | OPS | FR-STL-06 | BO-30 |
| A-22 | GET | `/api/admin/settlements/{settlementId}` | 정산 상세 요약 | OPS | FR-STL-07 | BO-31 |
| A-23 | GET | `/api/admin/settlements/{settlementId}/items` | 정산 항목 목록 (페이징) | OPS | FR-STL-07 | BO-31 |
| A-24 | POST | `/api/admin/settlements/{settlementId}/confirm` | 정산 확정 | OPS | FR-STL-08, 09 | BO-31 |
| A-25 | POST | `/api/admin/settlements/confirm` | 정산 일괄 확정 (건별 결과) | OPS | FR-STL-08, STL-R4 | BO-30 |
| A-26 | POST | `/api/admin/settlements/{settlementId}/pay` | 지급 완료 처리 | OPS | FR-STL-10 | BO-31 |
| A-27 | GET | `/api/admin/settlement-batches` | 배치 실행 이력 | OPS | FR-STL-11 | BO-32 |
| A-28 | GET | `/api/admin/settlement-batches/{batchRunId}` | 배치 상세 (오류 항목 포함) | OPS | FR-STL-11, BAT-R4 | BO-32 |
| A-29 | POST | `/api/admin/settlement-batches` | 배치 수동 실행 (기준일 지정) | OPS | FR-STL-12 | BO-32 |

**휴일**

| # | 메서드 | 경로 | 설명 | 권한 | 요구사항 | 화면 |
|---|---|---|---|---|---|---|
| A-30 | GET | `/api/admin/holidays?year=` | 연도별 휴일 목록 | ADMIN | FR-SYS-01 | BO-40 |
| A-31 | POST | `/api/admin/holidays` | 휴일 등록 | ADMIN | FR-SYS-01 | BO-40 |
| A-32 | DELETE | `/api/admin/holidays/{date}` | 휴일 삭제 | ADMIN | FR-SYS-02 | BO-40 |

**대시보드**

| # | 메서드 | 경로 | 설명 | 권한 | 요구사항 | 화면 |
|---|---|---|---|---|---|---|
| A-33 | GET | `/api/admin/dashboard?baseDate=` | 지표 카드 + 차트 데이터 한 번에 | OPS | FR-DSH-01 ~ 03 | BO-01 |

> 대시보드는 화면 하나가 한 번에 쓰므로 API 하나로 묶었다. 차트별로 느려지면 나눈다.

**합계: MVP 48개** (구매자 15, 백오피스 33)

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

### S-08 장바구니 담기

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
{ "cartItemIds": [7, 8] }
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
- 프론트는 응답의 `orderNumber`, `orderName`, `totalAmount`로 토스 결제창을 연다.
- 장바구니에서 상품을 빼는 건 결제가 끝난 뒤다 (FR-ORD-16).

| 상황 | 에러 |
|---|---|
| 선택한 항목이 내 장바구니에 없음 | 404 `CART_ITEM_NOT_FOUND` |
| 판매 중지, 셀러 정지, 재고 부족 상품이 있음 | 409 `CART_ITEM_CHANGED`. `errors`에 항목별 사유를 담는다 |

```json
{
  "status": 409, "code": "CART_ITEM_CHANGED",
  "detail": "주문할 수 없는 상품이 있습니다.",
  "errors": [ { "cartItemId": 8, "reason": "OUT_OF_STOCK", "availableQuantity": 0 } ]
}
```

### S-15 결제 승인

`POST /api/shop/payments/confirm` · BUYER · 200

토스가 성공 URL로 보낸 값을 프론트가 그대로 서버에 전달한다.

```json
// 요청
{ "paymentKey": "tgen_20261209...", "orderId": "ORD-20261209-A1B2C3D4", "amount": 93000 }
// 응답
{ "orderNumber": "ORD-20261209-A1B2C3D4", "paymentStatus": "DONE",
  "amount": 93000, "approvedAt": "2026-12-09T10:13:05+09:00" }
```

**서버 처리 순서** (03 PAY-R1 ~ R3, 5절 동시성)

1. 주문이 내 주문이고 `PENDING_PAYMENT`인지 확인. 이미 결제된 주문이면 기존 결과를 그대로 돌려준다 (FR-PAY-04).
2. `amount`가 주문 금액과 같은지 확인 (FR-PAY-02).
3. 재고 조건부 차감. 하나라도 부족하면 승인을 호출하지 않는다.
4. 결제 레코드를 `REQUESTED`로 저장.
5. 토스 승인 API 호출 (`Idempotency-Key` 포함).
6. 결과에 따라 `DONE` / `FAILED` / `UNKNOWN` 저장, 결제 완료 이벤트 발행.

| 상황 | 응답 |
|---|---|
| 승인 성공 | 200, `paymentStatus: "DONE"` |
| 이미 승인된 주문 (새로고침) | 200, 기존 결과 |
| 타임아웃 후 조회로도 확인 안 됨 | 200, `paymentStatus: "UNKNOWN"`. 프론트는 "결제 확인 중" 화면을 보여주고 S-13으로 다시 조회한다 |
| 금액 불일치 | 400 `AMOUNT_MISMATCH` (승인 호출 안 함, 주문 `FAILED`) |
| 재고 부족 | 409 `OUT_OF_STOCK` (승인 호출 안 함, 주문 `FAILED`) |
| 결제할 수 없는 주문 (만료·실패) | 409 `ORDER_NOT_PAYABLE` |
| 토스가 승인 거절 | 400 `PAYMENT_REJECTED`. `detail`에 토스 메시지, `pgCode`에 토스 에러 코드 |
| 토스 장애 | 502 `PG_UNAVAILABLE` |

> 승인 거절이나 장애로 실패하면 3번에서 차감한 재고를 되돌린다.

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
      "quantity": 2, "canceledQuantity": 0, "status": "PENDING_CONFIRM", "confirmable": true },
    { "orderItemId": 78, "productName": "마우스 패드", "unitPrice": 15000,
      "quantity": 1, "canceledQuantity": 1, "status": "CANCELED", "confirmable": false }
  ]
}
```

`confirmable`은 서버가 계산해 준다. 프론트가 상태 규칙을 따로 구현하지 않게 하기 위해서다.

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
    "paymentKey": "tgen_20261209...", "status": "PARTIAL_CANCELED", "method": "CARD",
    "amount": 93000, "canceledAmount": 15000, "balanceAmount": 78000,
    "approvedAt": "2026-12-09T10:13:05+09:00"
  },
  "items": [
    { "orderItemId": 77, "sellerId": 1, "sellerName": "셀러1", "productName": "무선 키보드",
      "unitPrice": 39000, "quantity": 2, "canceledQuantity": 0, "status": "PENDING_CONFIRM",
      "cancelableQuantity": 2, "confirmable": true }
  ],
  "cancels": [
    { "cancelId": 3, "orderItemId": 78, "productName": "마우스 패드", "cancelQuantity": 1,
      "cancelAmount": 15000, "reason": "고객 요청", "canceledBy": "김정산",
      "canceledAt": "2026-12-09T11:00:00+09:00" }
  ]
}
```

### A-19 항목 취소

`POST /api/admin/orders/{orderId}/items/{orderItemId}/cancel` · OPS · 200

```json
// 요청
{ "quantity": 1, "reason": "고객 요청" }
// 응답
{ "cancelId": 4, "orderItemId": 77, "cancelQuantity": 1, "cancelAmount": 39000,
  "itemStatus": "PENDING_CONFIRM", "paymentStatus": "PARTIAL_CANCELED", "balanceAmount": 39000 }
```

**서버 처리 순서:** 항목 행 잠금 → 상태·취소 가능 수량 확인 → 토스 부분취소(`cancelAmount = 단가 × 수량`) → 취소 이력 저장 → 항목·결제 상태 갱신 → 재고 복구

| 상황 | 에러 |
|---|---|
| 구매확정됐거나 이미 취소된 항목 | 409 `ITEM_NOT_CANCELABLE` |
| 남은 수량보다 많이 취소 | 400 `CANCEL_QUANTITY_EXCEEDED` |
| 같은 항목을 동시에 취소해 다른 요청이 먼저 처리됨 | 409 `ITEM_NOT_CANCELABLE` 또는 `CANCEL_QUANTITY_EXCEEDED` (잠금 후 재확인 결과) |
| 토스 취소 실패 | 400 `PG_CANCEL_REJECTED` / 502 `PG_UNAVAILABLE`. 내부 데이터는 바꾸지 않는다 |

### A-11 셀러 등록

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

### A-25 정산 일괄 확정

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

- 실행이 끝날 때까지 기다렸다가 결과를 돌려준다. MVP 데이터 양에서는 몇 초 안에 끝난다. 오래 걸리게 되면 확장 3에서 비동기로 바꾼다.

| 상황 | 에러 |
|---|---|
| 이미 실행 중 | 409 `BATCH_ALREADY_RUNNING` (BAT-R6) |
| 미래 날짜 (local 외 프로필) | 400 `FUTURE_BASE_DATE_NOT_ALLOWED` |

### A-32 휴일 삭제

`DELETE /api/admin/holidays/2026-12-25` · ADMIN · 204

| 상황 | 에러 |
|---|---|
| 지난 휴일이고 정산 예정일 계산에 쓰였음 | 409 `HOLIDAY_IN_USE` (FR-SYS-02) |
| 없는 날짜 | 404 `NOT_FOUND` |

### A-33 대시보드

`GET /api/admin/dashboard?baseDate=2026-12-09` · OPS · 200

```json
{
  "baseDate": "2026-12-09",
  "cards": {
    "paymentAmount": 1250000,
    "cancelAmount": 80000,
    "expectedPayoutAmount": 3420000,
    "pendingConfirmSettlementCount": 5
  },
  "dailyTrend": [
    { "date": "2026-11-10", "paymentAmount": 830000, "cancelAmount": 20000 }
  ],
  "topSellers": [
    { "sellerId": 1, "sellerName": "셀러1", "confirmedAmount": 4800000 }
  ],
  "settlementStatusCounts": { "CALCULATED": 5, "CONFIRMED": 12, "PAID": 140 }
}
```

| 항목 | 기준 |
|---|---|
| 결제액·취소액 | 기준일 하루 (승인 시각·취소 시각 기준) |
| 정산 예정액 | `CALCULATED` + `CONFIRMED` 정산의 정산 금액 합 (아직 지급 안 된 돈) |
| 확정 대기 정산 | `CALCULATED` 정산 건수 |
| 일별 추이 | 기준일 포함 최근 30일 |
| 셀러 매출 상위 5 | 기준일이 속한 달의 결제 금액 − 취소 금액 |
| 정산 상태별 건수 | 전체 기간 |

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
| `DUPLICATE_LOGIN_ID` | 409 | 아이디 중복 | S-01, A-05 |
| `DUPLICATE_BUSINESS_NUMBER` | 409 | 사업자번호 중복 | A-11 |
| `COMMISSION_PERIOD_OVERLAP` | 409 | 수수료 정책 기간 겹침 | A-16 |
| `INVALID_COMMISSION_START_DATE` | 400 | 수수료 정책 시작일이 오늘 이전 | A-16 |
| `PRODUCT_NOT_ON_SALE` | 409 | 판매 중이 아닌 상품 | S-08 |
| `OUT_OF_STOCK` | 409 | 재고 부족 | S-08, S-15 |
| `CART_ITEM_NOT_FOUND` | 404 | 장바구니에 없는 항목 | S-09, S-10, S-11 |
| `CART_ITEM_CHANGED` | 409 | 주문 시점에 상품 상태가 바뀜 | S-11 |
| `ORDER_NOT_PAYABLE` | 409 | 결제할 수 없는 주문 (만료·실패) | S-15 |
| `AMOUNT_MISMATCH` | 400 | 결제 금액이 주문 금액과 다름 | S-15 |
| `PAYMENT_REJECTED` | 400 | 토스가 승인 거절 | S-15 |
| `PG_CANCEL_REJECTED` | 400 | 토스가 취소 거절 | A-19 |
| `PG_UNAVAILABLE` | 502 | 토스 장애·응답 없음 | S-15, A-19 |
| `ITEM_NOT_CONFIRMABLE` | 409 | 구매확정할 수 없는 항목 | S-14, A-20 |
| `ITEM_NOT_CANCELABLE` | 409 | 취소할 수 없는 항목 | A-19 |
| `CANCEL_QUANTITY_EXCEEDED` | 400 | 남은 수량보다 많이 취소 | A-19 |
| `SETTLEMENT_NOT_CONFIRMABLE` | 409 | 확정할 수 없는 정산 | A-24, A-25 |
| `SETTLEMENT_NOT_PAYABLE` | 409 | 지급 처리할 수 없는 정산 | A-26 |
| `BATCH_ALREADY_RUNNING` | 409 | 배치 실행 중 | A-29 |
| `FUTURE_BASE_DATE_NOT_ALLOWED` | 400 | 운영에서 미래 기준일 실행 | A-29 |
| `HOLIDAY_IN_USE` | 409 | 계산에 쓰인 지난 휴일 삭제 | A-32 |
| `DUPLICATE_HOLIDAY` | 409 | 이미 등록된 휴일 | A-31 |

**HTTP 상태 사용 기준**
- 400: 요청 자체가 잘못됨 (값, 금액, 수량)
- 404: 대상이 없거나 볼 권한이 없음
- 409: 요청은 맞지만 **지금 상태**에서는 할 수 없음 (이미 확정됨, 재고 없음, 실행 중)
- 502: 외부(토스) 문제

---

## 5. 확장 단계 API (미설계)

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
| 3 | 결제 승인 중 재고를 차감했는데 승인이 실패하면? | 차감한 재고를 되돌린다 (S-15) |
| 4 | 같은 브라우저에서 구매자와 백오피스에 동시에 로그인하면? | 고려하지 않는다. 테스트할 때는 다른 브라우저나 시크릿 창을 쓴다 |
| 5 | 성공 응답을 `{ success, data }`로 감쌀지 | **확정:** 감싸지 않는다. 에러만 ProblemDetail로 통일한다 (02 NFR-08) |

## 7. 확인할 것

| # | 항목 | 결정 |
|---|---|---|
| 1 | 수수료 정책 시작일 | **확정:** 내일 이후만 허용 |
| 2 | 응답 형식 | **확정:** 성공은 결과 그대로, 에러는 ProblemDetail + `code` |
| 3 | 대시보드 셀러 매출 상위 5 기간 | **확정:** 기준일이 속한 달 |
