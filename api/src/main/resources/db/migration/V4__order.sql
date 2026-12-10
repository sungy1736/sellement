-- ============================================================
-- V4 order 모듈: 장바구니, 주문, 주문 항목
-- 기준: docs/04-erd.md 3.4
-- ============================================================

-- ------------------------------------------------------------
-- cart_items: 장바구니 (구매자당 하나라 헤더 테이블은 두지 않는다)
-- ------------------------------------------------------------
CREATE TABLE cart_items (
    id         bigint      GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    buyer_id   bigint      NOT NULL,
    product_id bigint      NOT NULL,
    quantity   int         NOT NULL,
    created_at timestamptz NOT NULL,
    updated_at timestamptz NOT NULL,
    CONSTRAINT fk_cart_items_buyer_id   FOREIGN KEY (buyer_id)   REFERENCES buyers (id),
    CONSTRAINT fk_cart_items_product_id FOREIGN KEY (product_id) REFERENCES products (id),
    -- 같은 상품을 또 담으면 새 행 대신 수량을 늘린다
    CONSTRAINT uq_cart_items_buyer_id_product_id UNIQUE (buyer_id, product_id),
    CONSTRAINT ck_cart_items_quantity CHECK (quantity > 0)
);

COMMENT ON TABLE  cart_items            IS '장바구니 항목 (구매자별)';
COMMENT ON COLUMN cart_items.id         IS '장바구니 항목 ID';
COMMENT ON COLUMN cart_items.buyer_id   IS '구매자 ID';
COMMENT ON COLUMN cart_items.product_id IS '상품 ID';
COMMENT ON COLUMN cart_items.quantity   IS '담은 수량 (1 이상)';
COMMENT ON COLUMN cart_items.created_at IS '담은 시각';
COMMENT ON COLUMN cart_items.updated_at IS '수정 시각';

-- ------------------------------------------------------------
-- orders: 주문 (결제 단위)
-- 외부(토스, 화면)에는 id 대신 order_number를 쓴다
-- ------------------------------------------------------------
CREATE TABLE orders (
    id            bigint      GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    order_number  varchar(64) NOT NULL,
    buyer_id      bigint      NOT NULL,
    orderer_name  varchar(50) NOT NULL,
    orderer_phone varchar(20) NOT NULL,
    total_amount  bigint      NOT NULL,
    status        varchar(30) NOT NULL,
    ordered_at    timestamptz NOT NULL,
    expires_at    timestamptz NOT NULL,
    paid_at       timestamptz,
    created_at    timestamptz NOT NULL,
    updated_at    timestamptz NOT NULL,
    CONSTRAINT uq_orders_order_number UNIQUE (order_number),
    CONSTRAINT fk_orders_buyer_id     FOREIGN KEY (buyer_id) REFERENCES buyers (id),
    CONSTRAINT ck_orders_total_amount CHECK (total_amount > 0)
);

CREATE INDEX idx_orders_buyer_id_ordered_at ON orders (buyer_id, ordered_at DESC);  -- 내 주문 내역 (최신순)
CREATE INDEX idx_orders_ordered_at          ON orders (ordered_at);                 -- 백오피스 기간 검색
CREATE INDEX idx_orders_status_expires_at   ON orders (status, expires_at);         -- 미결제 만료 스케줄러

COMMENT ON TABLE  orders               IS '주문 (결제 단위)';
COMMENT ON COLUMN orders.id            IS '주문 ID (내부용)';
COMMENT ON COLUMN orders.order_number  IS '주문번호 (화면·토스 orderId). 형식 ORD-yyyyMMdd-영숫자8자리';
COMMENT ON COLUMN orders.buyer_id      IS '구매자 ID';
COMMENT ON COLUMN orders.orderer_name  IS '주문 시점 주문자 이름 (스냅샷)';
COMMENT ON COLUMN orders.orderer_phone IS '주문 시점 주문자 연락처 (스냅샷)';
COMMENT ON COLUMN orders.total_amount  IS '주문 금액 (원). 서버가 계산';
COMMENT ON COLUMN orders.status        IS '주문 상태 (PENDING_PAYMENT: 결제대기, PAID: 결제완료, FAILED: 결제실패, EXPIRED: 만료, CANCELED: 전체취소)';
COMMENT ON COLUMN orders.ordered_at    IS '주문 생성 시각';
COMMENT ON COLUMN orders.expires_at    IS '결제 만료 시각. 이때까지 결제가 없으면 만료';
COMMENT ON COLUMN orders.paid_at       IS '결제 완료 시각. 자동 구매확정의 기준';
COMMENT ON COLUMN orders.created_at    IS '등록 시각';
COMMENT ON COLUMN orders.updated_at    IS '수정 시각';

-- ------------------------------------------------------------
-- order_items: 주문 항목 (취소·구매확정·정산의 단위)
-- 금액은 저장하지 않고 unit_price × 수량으로 계산한다
-- ------------------------------------------------------------
CREATE TABLE order_items (
    id                       bigint       GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    order_id                 bigint       NOT NULL,
    seller_id                bigint       NOT NULL,
    product_id               bigint       NOT NULL,
    product_name             varchar(200) NOT NULL,
    unit_price               bigint       NOT NULL,
    quantity                 int          NOT NULL,
    canceled_quantity        int          NOT NULL DEFAULT 0,
    status                   varchar(30)  NOT NULL,
    confirmed_date           date,
    expected_settlement_date date,
    confirmed_type           varchar(30),
    confirmed_by             bigint,
    created_at               timestamptz  NOT NULL,
    updated_at               timestamptz  NOT NULL,
    CONSTRAINT fk_order_items_order_id     FOREIGN KEY (order_id)     REFERENCES orders (id),
    CONSTRAINT fk_order_items_seller_id    FOREIGN KEY (seller_id)    REFERENCES sellers (id),
    CONSTRAINT fk_order_items_product_id   FOREIGN KEY (product_id)   REFERENCES products (id),
    CONSTRAINT fk_order_items_confirmed_by FOREIGN KEY (confirmed_by) REFERENCES admin_users (id),
    CONSTRAINT ck_order_items_unit_price   CHECK (unit_price >= 0),
    CONSTRAINT ck_order_items_quantity     CHECK (quantity > 0),
    -- 취소 수량은 0 이상, 주문 수량 이하
    CONSTRAINT ck_order_items_canceled_quantity CHECK (canceled_quantity BETWEEN 0 AND quantity),
    -- 구매확정이면 구매확정일과 정산 예정일이 반드시 있다
    CONSTRAINT ck_order_items_confirmed_dates CHECK (
        status <> 'CONFIRMED'
        OR (confirmed_date IS NOT NULL AND expected_settlement_date IS NOT NULL)
    )
);

CREATE INDEX idx_order_items_order_id         ON order_items (order_id);           -- 주문 상세
CREATE INDEX idx_order_items_seller_id_status ON order_items (seller_id, status);  -- 셀러 검색, 대시보드
-- 부분 인덱스: 조건에 맞는 행만 인덱스에 넣는다
CREATE INDEX idx_order_items_confirmed_settlement_date
    ON order_items (expected_settlement_date) WHERE status = 'CONFIRMED';          -- 정산 배치 대상
CREATE INDEX idx_order_items_pending_confirm
    ON order_items (status) WHERE status = 'PENDING_CONFIRM';                      -- 자동 구매확정 대상

COMMENT ON TABLE  order_items                          IS '주문 항목 (취소·구매확정·정산의 단위)';
COMMENT ON COLUMN order_items.id                       IS '주문 항목 ID';
COMMENT ON COLUMN order_items.order_id                 IS '주문 ID';
COMMENT ON COLUMN order_items.seller_id                IS '셀러 ID (정산 집계용, 상품에서 복사)';
COMMENT ON COLUMN order_items.product_id               IS '상품 ID';
COMMENT ON COLUMN order_items.product_name             IS '주문 시점 상품명 (스냅샷)';
COMMENT ON COLUMN order_items.unit_price               IS '주문 시점 단가 (원, 스냅샷)';
COMMENT ON COLUMN order_items.quantity                 IS '주문 수량';
COMMENT ON COLUMN order_items.canceled_quantity        IS '취소된 수량 (0 ~ 주문 수량)';
COMMENT ON COLUMN order_items.status                   IS '항목 상태 (ORDERED: 결제 전, PENDING_CONFIRM: 구매확정 대기, CONFIRMED: 구매확정, CANCELED: 전체취소)';
COMMENT ON COLUMN order_items.confirmed_date           IS '구매확정일. 수수료율과 정산 예정일의 기준';
COMMENT ON COLUMN order_items.expected_settlement_date IS '정산 예정일 (구매확정일 + D+n 영업일, 확정 때 고정)';
COMMENT ON COLUMN order_items.confirmed_type           IS '구매확정 주체 (BUYER: 구매자, OPS: 운영 담당자, AUTO: 자동)';
COMMENT ON COLUMN order_items.confirmed_by             IS 'OPS가 확정했을 때 백오피스 계정 ID';
COMMENT ON COLUMN order_items.created_at               IS '등록 시각';
COMMENT ON COLUMN order_items.updated_at               IS '수정 시각';
