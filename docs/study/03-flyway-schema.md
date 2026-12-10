# 03. Flyway로 테이블 만들기

| 항목 | 내용 |
|---|---|
| 이슈 | #6 Flyway 초기 스키마 |
| 작성 | 설명은 Claude, "헷갈렸던 것"은 직접 |

## 한 줄 요약

테이블은 `db/migration`의 SQL 파일(V1, V2, …)로만 만든다. 서버가 켜질 때 Flyway가 **아직 실행하지 않은 파일만** 순서대로 실행하고, `flyway_schema_history`에 기록한다. 업무 규칙 중 "절대 깨지면 안 되는 것"은 DB 제약(UNIQUE, CHECK, EXCLUDE)으로 한 번 더 막는다.

---

## 1. 파일 이름이 곧 실행 규칙

```
api/src/main/resources/db/migration/
├ V1__auth.sql         admin_users, buyers
├ V2__seller.sql       sellers, commission_policies, holidays
├ V3__catalog.sql      products
├ V4__order.sql        cart_items, orders, order_items
├ V5__payment.sql      payments, payment_cancels
└ V6__settlement.sql   (4단계)
```

```
V1__auth.sql
│└ 버전 번호: 1 → 2 → 3 순서로 실행된다
│  └ 밑줄 2개(__): 버전과 설명을 나누는 구분자
│     └ auth: 설명 (기록표의 description 칸에 들어간다)
└ V = 버전 파일: 딱 한 번만 실행된다
```

- 모듈 하나 = 파일 하나. 외래 키가 가리키는 테이블이 먼저 있어야 하므로 auth → seller → catalog → order → payment → settlement 순서다.
- 테이블, 인덱스, 주석(COMMENT ON)을 같은 파일에 둔다. 테이블 하나를 이해할 때 파일 하나만 보면 된다.

## 2. 실행 기록표 `flyway_schema_history`

서버가 켜질 때 Flyway가 하는 일:

1. `db/migration` 폴더의 파일 목록을 읽는다.
2. 기록표와 비교한다.
3. 기록표에 없는 버전만 실행하고, 버전·파일명·체크섬(파일 내용의 지문)·성공 여부를 적는다.

| 실행 | 로그 | 뜻 |
|---|---|---|
| V1을 처음 넣고 실행 | `Successfully applied 1 migration ... now at version v1` | V1을 실행하고 기록했다 |
| 바꾼 것 없이 다시 실행 | `Schema "public" is up to date. No migration necessary.` | 기록표에 이미 있어서 건너뛰었다 |
| 실행된 V1의 글자를 바꾸고 실행 | `Migration checksum mismatch for migration version 1` → 서버가 안 뜸 | 지문이 달라졌다. **한 번 실행된 파일은 고치지 않는다** |

> 실행된 파일을 고쳐야 하면 새 버전 파일(V7__…)로 `ALTER TABLE`을 쓴다. 아직 원격(develop)에 올리기 전, 내 PC에서만 실행됐다면 DB를 비우고 다시 실행하는 방법도 있다.

### 흐름 따라가기

`V1__auth.sql`(파일) → 서버 시작 → Boot 자동 설정이 Flyway를 실행 → 기록표에 v1이 없음 → SQL 실행 → 기록표에 v1 추가 → JPA 시작. `ddl-auto: none`(01 문서 9.2)이라 Hibernate는 테이블을 건드리지 않는다.

**Flyway는 "서버가 켜질 때" 실행된다.** SQL 파일을 저장하기만 해서는 DB가 바뀌지 않는다.

| 방법 | Flyway 실행 | 특징 |
|---|---|---|
| 서버 실행 (`SellementApiApplication` ▶) | O | 실행 후 서버가 계속 떠 있다. 확인 후 ■로 끈다 |
| 테스트 실행 (`SellementApiApplicationTests` ▶) | O | `@SpringBootTest`가 서버를 잠깐 켰다 끈다. 포트를 차지하지 않고 ✓/✗로 결과가 보인다 |
| SQL 파일만 저장 | X | DB는 그대로 |

## 3. 테이블 한 줄씩 (`V1__auth.sql`의 admin_users)

```sql
CREATE TABLE admin_users (
    id  bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
        -- 번호를 DB가 1, 2, 3… 자동으로 매긴다. ALWAYS = 직접 넣으려고 하면 거부한다
    login_id  varchar(50) NOT NULL,          -- 최대 50자, 빈 값(NULL) 금지
    password_hash  varchar(100) NOT NULL,    -- 원문이 아니라 BCrypt 해시(60자)를 저장한다
    role  varchar(30) NOT NULL,              -- ADMIN / OPS. Java enum 이름을 글자로 저장한다
    failed_login_count  int NOT NULL DEFAULT 0,   -- 값을 안 주면 0
    locked_at  timestamptz,                  -- NOT NULL이 없으면 비워 둘 수 있다 (잠긴 적 없으면 NULL)
    created_at  timestamptz NOT NULL,        -- 시간대 포함 시각. DB 기본값은 없고 JPA가 채운다
    CONSTRAINT uq_admin_users_login_id UNIQUE (login_id)
        -- 같은 아이디는 두 번 못 들어간다
);
COMMENT ON COLUMN admin_users.role IS '권한 (ADMIN: 관리자, OPS: 운영 담당자)';
        -- 상태·코드 컬럼은 가능한 값까지 적는다 → DB 도구에서 바로 보인다
```

### 제약 이름 규칙

| 접두어 | 뜻 | 예 |
|---|---|---|
| `uq_` | 유니크 | `uq_admin_users_login_id` |
| `fk_` | 외래 키 | `fk_products_seller_id` |
| `ck_` | CHECK | `ck_products_stock_quantity` |
| `ex_` | 배제 제약 | `ex_commission_policies_no_overlap` |
| `idx_` | 인덱스 | `idx_products_seller_id_status` |

이름을 직접 붙이면 오류 메시지에 이 이름이 나온다. 나중에 #7 공통 에러 응답에서 "어느 규칙을 어겼는지"를 이 이름으로 구분할 수 있다.

## 4. CHECK 제약: DB가 지키는 규칙 (`V2`, `V3`)

```sql
CONSTRAINT ck_products_stock_quantity CHECK (stock_quantity >= 0)
-- 조건이 거짓이 되는 INSERT/UPDATE를 DB가 거부한다
-- → 코드에 버그가 있어도 재고가 -1이 되지 않는다

CONSTRAINT ck_commission_policies_period CHECK (end_date >= start_date)
-- end_date가 NULL(무기한)이면 비교 결과가 "모름"이다. CHECK는 "거짓"일 때만 막으므로 NULL은 통과한다
```

## 5. 배제 제약(EXCLUDE): 기간 겹침 금지 (`V2__seller.sql`)

```sql
CREATE EXTENSION IF NOT EXISTS btree_gist;
-- 아래 제약은 gist 인덱스를 쓴다. gist는 원래 기간·도형용이라
-- 숫자(seller_id)를 "같다(=)"로 비교하려면 이 확장이 필요하다
-- DB 주인(sellement 계정)이 설치할 수 있는 확장이라 관리자 계정이 필요 없다

CONSTRAINT ex_commission_policies_no_overlap
    EXCLUDE USING gist (
        seller_id WITH =,                                  -- 셀러가 같고
        daterange(start_date, end_date, '[]') WITH &&      -- 기간이 겹치는(&&) 두 행은 함께 있을 수 없다
    )
-- daterange(시작, 끝, '[]') = 시작일과 끝일을 모두 포함하는 기간. 끝이 NULL이면 끝없는 기간
```

| 비교 | UNIQUE | EXCLUDE |
|---|---|---|
| 막는 것 | 같은 값을 가진 두 행 | 지정한 조건(같다 `=`, 겹친다 `&&` 등)을 모두 만족하는 두 행 |
| 예 | 같은 사업자번호 | 같은 셀러의 겹치는 수수료 기간 |

실습: 셀러 1에 `2027-01-01 ~ 무기한` 정책을 넣은 뒤 `2027-03-01 ~` 정책을 넣으면
`conflicting key value violates exclusion constraint "ex_commission_policies_no_overlap"`으로 거부된다.
기존 정책의 `end_date`를 `2027-02-28`로 먼저 닫아야 들어간다 (04 문서 3.2).

## 6. 여러 컬럼을 함께 보는 CHECK (`V4`, `V5`)

```sql
CONSTRAINT ck_order_items_canceled_quantity CHECK (canceled_quantity BETWEEN 0 AND quantity)
-- 다른 컬럼(quantity)과 비교할 수 있다 → 3개 주문했는데 4개 취소는 DB가 거부한다

CONSTRAINT ck_order_items_confirmed_dates CHECK (
    status <> 'CONFIRMED'                         -- 구매확정이 아니면 → 통과
    OR (confirmed_date IS NOT NULL                -- 구매확정이면 → 두 날짜가 반드시 있어야 통과
        AND expected_settlement_date IS NOT NULL)
)
-- "A이면 B" 규칙은 "A가 아니거나 B"로 쓴다

CONSTRAINT ck_payments_canceled_amount CHECK (canceled_amount BETWEEN 0 AND amount)
-- 누적 취소액이 결제 금액을 넘으면 거부한다 → 부분취소 한도의 마지막 방어선
```

| 그 밖의 제약 | 뜻 |
|---|---|
| `UNIQUE (buyer_id, product_id)` (cart_items) | 두 컬럼을 묶은 유니크. 같은 상품을 또 담으면 새 행 대신 수량을 늘린다 |
| `UNIQUE (payment_key)` (payments) | NULL끼리는 같다고 보지 않는다 → 키가 아직 없는 결제가 여러 건 있어도 된다 |
| `UNIQUE (order_id)` (payments) | 주문당 결제 1건 |

## 7. 부분 인덱스: 조건에 맞는 행만 담는 인덱스 (`V4`, `V5`)

```sql
CREATE INDEX idx_order_items_confirmed_settlement_date
    ON order_items (expected_settlement_date) WHERE status = 'CONFIRMED';
-- 구매확정된 항목만 인덱스에 들어간다. 정산 배치는 "확정됐고 정산 예정일 ≤ D"인 것만 찾으므로
-- 주문 항목이 많아져도 인덱스가 작고 빠르다

CREATE INDEX idx_payments_unknown ON payments (status) WHERE status = 'UNKNOWN';
-- 확인필요 결제는 거의 없다 → 아주 작은 인덱스로 스케줄러가 바로 찾는다
```

> 구현하면서 메운 구멍: `order_items.confirmed_by`(OPS 확정 처리자)에 ERD 표의 FK 표시가 빠져 있었다. "외래 키는 모두 건다"(04 1절) 원칙에 맞춰 FK를 걸고 04 문서 표도 고쳤다.

## 8. 돈을 지키는 제약 두 개 (`V6__settlement.sql`)

### 이중 정산 방지 = 유니크 하나

```sql
CREATE TABLE settlement_items (
    ...
    order_item_id  bigint NOT NULL,
    CONSTRAINT uq_settlement_items_order_item_id UNIQUE (order_item_id)
    -- 한 주문 항목은 정산 항목 표에 딱 한 번만 들어갈 수 있다
);
```

배치가 두 번 돌거나 로직에 버그가 있어도, 같은 주문 항목을 두 번째로 넣는 순간 DB가 거부한다. "같은 돈을 두 번 주는 사고"를 테이블 구조가 막는다.

### 배치 동시 실행 방지 = 부분 유니크 인덱스

```sql
CREATE UNIQUE INDEX uq_settlement_batch_runs_running
    ON settlement_batch_runs ((status))        -- status 값으로 유니크를 검사하는데
    WHERE status = 'RUNNING';                  -- RUNNING인 행만 대상으로 한다
```

| 상태 | 인덱스에 들어가나 | 결과 |
|---|---|---|
| SUCCESS, FAILED, PARTIAL | X (조건 밖) | 몇 개든 쌓인다 (이력) |
| RUNNING | O | 이미 하나 있으면 두 번째 RUNNING은 거부 |

배치는 시작할 때 RUNNING 행을 먼저 넣는다. 스케줄 실행과 수동 실행이 동시에 들어와도 한쪽은 INSERT에서 실패한다. 7절의 부분 인덱스에 UNIQUE를 붙인 것이다.

- 만드는 순서: `settlements`가 `batch_run_id`로 배치를 가리키므로 `settlement_batch_runs`를 먼저 만든다.
- `settlement_items`의 금액·수수료율은 정산 당시 값의 스냅샷이다. 원본이 바뀌어도 정산 기록은 그대로다.

## 9. R(반복) 파일과 local 시드

```
V1__auth.sql                       → 딱 한 번 실행. 실행 후 고치면 오류
R__comment_flyway_schema_history   → 모든 V 파일 다음에 실행. 내용이 바뀔 때마다 다시 실행
```

| 파일 | 왜 R인가 |
|---|---|
| `db/migration/R__comment_flyway_schema_history.sql` | 기록표는 Flyway가 직접 만들어 우리 V 파일에 `CREATE TABLE`이 없다. 주석만 따로 단다 |
| `db/seed-local/R__seed_local_data.sql` | 시드를 고치면(상품 추가 등) 다시 실행되게 |

R 파일은 여러 번 실행되므로 **몇 번 실행해도 같은 결과**가 되게 쓴다.

```sql
INSERT INTO sellers (...) VALUES (...)
ON CONFLICT (business_number) DO NOTHING;     -- 유니크가 겹치면 그 행은 건너뛴다

INSERT INTO commission_policies (...) SELECT ...
ON CONFLICT DO NOTHING;                       -- 대상을 안 적으면 배제 제약 충돌도 건너뛴다

INSERT INTO products (...) SELECT ...
WHERE NOT EXISTS (SELECT 1 FROM products p WHERE p.seller_id = s.id AND p.name = v.name);
                                              -- 유니크 키가 없으면 "없을 때만" 조건을 직접 단다
```

### 프로필별 Flyway 경로

```yaml
# application-local.yml (local일 때만)
spring:
  flyway:
    locations: classpath:db/migration,classpath:db/seed-local   # 기본값은 db/migration만
```

local에서만 시드 폴더를 더한다. 나중에 서버 배포용 프로필에는 가짜 데이터가 들어가지 않는다 (02 문서 "local이 덮어쓴다"와 같은 원리).

### 시드 내용 (내 PC DB 전용)

| 데이터 | 내용 |
|---|---|
| 계정 | 백오피스 `admin` / `admin1234!` (ADMIN), `ops` / `ops1234!` (OPS), 구매자 `buyer` / `buyer1234!` |
| 셀러 | 3곳, 정산 주기 D+1 / D+3 / D+5, 수수료 10% / 8% / 12% (2026-01-01부터 무기한) |
| 상품 | 셀러별 2개씩 6개 |
| 휴일 | 2026-12-25, 2027-01-01, 2027-03-01, 2027-05-05 (영업일 계산 확인용 예시) |

- 비밀번호는 BCrypt 해시(`$2a$10$…`)로 넣었다. Spring Security의 `BCryptPasswordEncoder`가 그대로 읽는다.
- 주문·결제·정산은 넣지 않는다. 화면과 API 흐름으로 만들어야 금액이 맞는다.

### 주석 빠짐 검사 테스트 (`SchemaCommentTest`)

```java
@SpringBootTest                       // 서버를 띄운다 → Flyway가 끝까지 실행된 DB를 검사하게 된다
class SchemaCommentTest {
    @Autowired JdbcTemplate jdbc;     // SQL을 바로 실행하는 도구 (Boot가 자동으로 만들어 준다)

    @Test
    void 모든_컬럼에_주석이_있다() {
        List<String> missing = jdbc.queryForList("""
                SELECT c.relname || '.' || a.attname          -- "테이블.컬럼" 이름
                FROM pg_attribute a                            -- PostgreSQL이 컬럼 정보를 담아 둔 시스템 표
                JOIN pg_class c ON ...                         -- 테이블 정보
                WHERE n.nspname = 'public' AND c.relkind = 'r' -- public 스키마의 일반 테이블만
                  AND a.attnum > 0 AND NOT a.attisdropped      -- 숨은 시스템 컬럼, 지운 컬럼 제외
                  AND col_description(c.oid, a.attnum) IS NULL -- 주석이 없는 것
                """, String.class);
        assertThat(missing).as("주석이 없는 컬럼").isEmpty();   // 하나라도 있으면 실패 + 이름 출력
    }
}
```

"모든 컬럼에 주석" 규칙을 사람이 아니라 테스트가 지킨다. 앞으로 컬럼을 추가하면서 주석을 빠뜨리면 이 테스트가 실패한다.

## 10. 실습 기록

### 10.1 배제 제약 실험 (V2)

같은 셀러에 `2027-01-01 ~ 무기한`, `2027-03-01 ~ 무기한` 정책을 차례로 넣음 → 두 번째에서
`conflicting key value violates exclusion constraint "ex_commission_policies_no_overlap"`.

### 10.2 동시 실행 방지 실험 (V6)과 25P02 오류

RUNNING 배치를 두 번 넣음 → 두 번째에서 `duplicate key value violates unique constraint "uq_settlement_batch_runs_running"`.

그 뒤 같은 DBeaver 편집기에서 `select * from flyway_schema_history;`를 실행했더니:

```
SQL Error [25P02]: 오류: 현재 트랜잭션은 중지되어 있습니다.
이 트랜잭션을 종료하기 전까지는 모든 명령이 무시될 것입니다
```

| 순서 | 일어난 일 |
|---|---|
| 1 | `BEGIN;`으로 트랜잭션 시작 |
| 2 | 두 번째 INSERT가 (의도대로) 실패 → PostgreSQL이 트랜잭션을 "중지됨"으로 표시 |
| 3 | 마지막 `ROLLBACK;`이 실행되지 않아 트랜잭션이 안 끝남 (세션 상태 `idle in transaction (aborted)`) |
| 4 | 다음 쿼리는 내용과 상관없이 전부 거부 → 25P02 |

해결: 같은 편집기에서 `ROLLBACK;` (또는 툴바의 Rollback 버튼).

- 트랜잭션 안에서 오류가 **하나라도** 나면 그 트랜잭션은 ROLLBACK으로 끝내는 수밖에 없다. "전부 되거나 전부 안 되거나"를 지키는 방식이다.
- 끝나지 않은 트랜잭션은 잠금을 쥐고 있어서, 그대로 두면 서버·Flyway가 그 테이블을 쓰다가 멈춘 것처럼 기다릴 수 있다.
- 세션 상태 보기: `select application_name, state from pg_stat_activity where datname = 'sellement';`

## 11. 이미 본 것과 연결

| 이미 본 것 | 연결 |
|---|---|
| `ddl-auto: none` (01 문서 9.2) | 테이블은 Hibernate가 아니라 Flyway가 만든다 |
| `create-db.sql` (01 문서 9.6) | 스크립트는 빈 DB만 만들고, 테이블은 서버를 켜면 이 파일들이 만든다 |
| 04 ERD 3절 표 | 표의 PK·FK·UQ·NN·CHECK가 SQL 한 줄씩으로 옮겨졌다. COMMENT는 표의 설명 칸이다 |
| 03 업무 규칙 "수수료 기간 겹침은 배제 제약" | 애플리케이션 검증이 뚫려도 DB가 한 번 더 막는다 |
| 03 업무 규칙 "이중 정산 방지", "동시에 RUNNING 배치는 하나" | `settlement_items.order_item_id` 유니크, `RUNNING` 부분 유니크 인덱스 |
| `application-local.yml`이 기본값을 덮어씀 (02 문서 2절) | local에서만 Flyway 경로에 `db/seed-local`을 더한다 |

## 기억할 것

1. **V 파일은 한 번만 실행되고, 실행된 파일은 고치지 않는다.** 바꿀 일이 생기면 새 버전 파일을 추가한다.
2. **꼭 지켜야 하는 규칙은 DB 제약으로도 막는다.** 코드 검증 + DB 제약의 이중 방어. 제약에는 이름(`uq_`, `ck_`, `ex_` …)을 붙인다.

## 눈으로 확인

- **IntelliJ:** `api/src/test/java` 우클릭 → Run 'Tests in 'java'' → 모두 ✓. 로그에서 `Flyway` 검색 → 새 파일이 있으면 `Successfully applied …`, 없으면 `up to date`
- **IntelliJ Database 창 / DBeaver:** sellement → ⟳ → `public` → `tables`에 테이블 15개 + `flyway_schema_history`. 테이블에 마우스를 올리면 한글 주석이 보인다.
- `select * from flyway_schema_history;` → V1~V6 + R 2개 = 8행. R 파일은 `version`이 비어 있다.
- `select * from sellers;` → 시드 셀러 3곳.
- **psql:** `\d+ commission_policies` → 아래쪽에 `ex_commission_policies_no_overlap`, `ck_…` 제약이 보인다.

---

## 헷갈렸던 것 (직접 작성)

-
