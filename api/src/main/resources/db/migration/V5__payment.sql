-- ============================================================
-- V5 payment 모듈: 결제 원장, 취소 이력
-- 기준: docs/04-erd.md 3.5
-- ============================================================

-- ------------------------------------------------------------
-- payments: 결제 원장 (주문당 1건). 카드 정보는 저장하지 않는다
-- ------------------------------------------------------------
CREATE TABLE payments (
    id              bigint       GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    order_id        bigint       NOT NULL,
    payment_key     varchar(200),
    method          varchar(30)  NOT NULL,
    amount          bigint       NOT NULL,
    canceled_amount bigint       NOT NULL DEFAULT 0,
    status          varchar(30)  NOT NULL,
    idempotency_key varchar(100) NOT NULL,
    approved_at     timestamptz,
    failure_code    varchar(100),
    failure_message varchar(500),
    last_checked_at timestamptz,
    created_at      timestamptz  NOT NULL,
    updated_at      timestamptz  NOT NULL,
    CONSTRAINT fk_payments_order_id        FOREIGN KEY (order_id) REFERENCES orders (id),
    CONSTRAINT uq_payments_order_id        UNIQUE (order_id),          -- 주문당 결제 1건
    CONSTRAINT uq_payments_payment_key     UNIQUE (payment_key),       -- NULL은 여러 개 있어도 된다
    CONSTRAINT uq_payments_idempotency_key UNIQUE (idempotency_key),   -- 같은 승인 요청을 두 번 기록하지 않는다
    CONSTRAINT ck_payments_amount          CHECK (amount > 0),
    -- 누적 취소액은 결제 금액을 넘을 수 없다 (부분취소 한도)
    CONSTRAINT ck_payments_canceled_amount CHECK (canceled_amount BETWEEN 0 AND amount)
);

CREATE INDEX idx_payments_unknown ON payments (status) WHERE status = 'UNKNOWN';  -- 확인필요 재확인 스케줄러

COMMENT ON TABLE  payments                 IS '결제 원장 (주문당 1건)';
COMMENT ON COLUMN payments.id              IS '결제 ID';
COMMENT ON COLUMN payments.order_id        IS '주문 ID';
COMMENT ON COLUMN payments.payment_key     IS '토스 결제 키. 승인 요청 전에는 성공 URL에서 받은 값';
COMMENT ON COLUMN payments.method          IS '결제 수단 (CARD: 카드)';
COMMENT ON COLUMN payments.amount          IS '결제 금액 (원)';
COMMENT ON COLUMN payments.canceled_amount IS '누적 취소 금액 (원, 0 ~ 결제 금액)';
COMMENT ON COLUMN payments.status          IS '결제 상태 (REQUESTED: 승인요청중, DONE: 승인완료, FAILED: 승인실패, UNKNOWN: 확인필요, PARTIAL_CANCELED: 부분취소, CANCELED: 전체취소)';
COMMENT ON COLUMN payments.idempotency_key IS '토스 승인 요청 멱등 키';
COMMENT ON COLUMN payments.approved_at     IS '토스 승인 시각';
COMMENT ON COLUMN payments.failure_code    IS '실패 시 토스 에러 코드';
COMMENT ON COLUMN payments.failure_message IS '실패 시 토스 에러 메시지';
COMMENT ON COLUMN payments.last_checked_at IS 'UNKNOWN 상태를 마지막으로 재확인한 시각';
COMMENT ON COLUMN payments.created_at      IS '등록 시각';
COMMENT ON COLUMN payments.updated_at      IS '수정 시각';

-- ------------------------------------------------------------
-- payment_cancels: 취소 이력 (한 번 기록하면 바꾸지 않는다)
-- ------------------------------------------------------------
CREATE TABLE payment_cancels (
    id                 bigint       GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    payment_id         bigint       NOT NULL,
    order_item_id      bigint       NOT NULL,
    cancel_quantity    int          NOT NULL,
    cancel_amount      bigint       NOT NULL,
    reason             varchar(200) NOT NULL,
    pg_transaction_key varchar(200),
    canceled_by        bigint       NOT NULL,
    canceled_at        timestamptz  NOT NULL,
    created_at         timestamptz  NOT NULL,
    CONSTRAINT fk_payment_cancels_payment_id    FOREIGN KEY (payment_id)    REFERENCES payments (id),
    CONSTRAINT fk_payment_cancels_order_item_id FOREIGN KEY (order_item_id) REFERENCES order_items (id),
    CONSTRAINT fk_payment_cancels_canceled_by   FOREIGN KEY (canceled_by)   REFERENCES admin_users (id),
    CONSTRAINT ck_payment_cancels_cancel_quantity CHECK (cancel_quantity > 0),
    CONSTRAINT ck_payment_cancels_cancel_amount   CHECK (cancel_amount > 0)
);

CREATE INDEX idx_payment_cancels_order_item_id ON payment_cancels (order_item_id);  -- 주문 상세 취소 이력

COMMENT ON TABLE  payment_cancels                    IS '결제 취소 이력 (주문 항목 수량 단위 부분취소)';
COMMENT ON COLUMN payment_cancels.id                 IS '취소 이력 ID';
COMMENT ON COLUMN payment_cancels.payment_id         IS '결제 ID';
COMMENT ON COLUMN payment_cancels.order_item_id      IS '취소한 주문 항목 ID';
COMMENT ON COLUMN payment_cancels.cancel_quantity    IS '취소 수량';
COMMENT ON COLUMN payment_cancels.cancel_amount      IS '취소 금액 (원) = 단가 × 취소 수량';
COMMENT ON COLUMN payment_cancels.reason             IS '취소 사유';
COMMENT ON COLUMN payment_cancels.pg_transaction_key IS '토스 취소 거래 키';
COMMENT ON COLUMN payment_cancels.canceled_by        IS '취소 처리한 백오피스 계정 ID';
COMMENT ON COLUMN payment_cancels.canceled_at        IS '취소 시각';
COMMENT ON COLUMN payment_cancels.created_at         IS '등록 시각';
