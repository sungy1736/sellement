-- ============================================================
-- V6 settlement 모듈: 배치 실행 이력, 정산, 정산 항목, 배치 오류
-- 기준: docs/04-erd.md 3.6
-- settlements가 배치 실행을 가리키므로 settlement_batch_runs를 먼저 만든다
-- ============================================================

-- ------------------------------------------------------------
-- settlement_batch_runs: 정산 배치 실행 이력
-- ------------------------------------------------------------
CREATE TABLE settlement_batch_runs (
    id               bigint      GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    base_date        date        NOT NULL,
    trigger_type     varchar(30) NOT NULL,
    triggered_by     bigint,
    status           varchar(30) NOT NULL,
    target_count     int         NOT NULL DEFAULT 0,
    settlement_count int         NOT NULL DEFAULT 0,
    error_count      int         NOT NULL DEFAULT 0,
    started_at       timestamptz NOT NULL,
    finished_at      timestamptz,
    created_at       timestamptz NOT NULL,
    CONSTRAINT fk_settlement_batch_runs_triggered_by FOREIGN KEY (triggered_by) REFERENCES admin_users (id)
);

-- 동시 실행 방지: RUNNING인 행은 테이블 전체에 하나만 있을 수 있다
CREATE UNIQUE INDEX uq_settlement_batch_runs_running
    ON settlement_batch_runs ((status)) WHERE status = 'RUNNING';

COMMENT ON TABLE  settlement_batch_runs                  IS '정산 배치 실행 이력';
COMMENT ON COLUMN settlement_batch_runs.id               IS '배치 실행 ID';
COMMENT ON COLUMN settlement_batch_runs.base_date        IS '실행 기준일 D (정산 예정일이 D 이하인 항목을 정산)';
COMMENT ON COLUMN settlement_batch_runs.trigger_type     IS '실행 방식 (SCHEDULED: 스케줄, MANUAL: 수동)';
COMMENT ON COLUMN settlement_batch_runs.triggered_by     IS '수동 실행한 백오피스 계정 ID';
COMMENT ON COLUMN settlement_batch_runs.status           IS '실행 상태 (RUNNING: 실행중, SUCCESS: 성공, PARTIAL: 일부 오류, FAILED: 실패)';
COMMENT ON COLUMN settlement_batch_runs.target_count     IS '대상 주문 항목 수';
COMMENT ON COLUMN settlement_batch_runs.settlement_count IS '만들거나 갱신한 정산 수';
COMMENT ON COLUMN settlement_batch_runs.error_count      IS '오류 항목 수';
COMMENT ON COLUMN settlement_batch_runs.started_at       IS '시작 시각';
COMMENT ON COLUMN settlement_batch_runs.finished_at      IS '종료 시각';
COMMENT ON COLUMN settlement_batch_runs.created_at       IS '등록 시각';

-- ------------------------------------------------------------
-- settlements: 셀러별 일 정산
-- 합계 컬럼은 settlement_items의 합과 같아야 한다 (목록 화면용으로 미리 계산)
-- ------------------------------------------------------------
CREATE TABLE settlements (
    id                bigint      GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    seller_id         bigint      NOT NULL,
    settlement_date   date        NOT NULL,
    status            varchar(30) NOT NULL,
    item_count        int         NOT NULL,
    sales_amount      bigint      NOT NULL,
    canceled_amount   bigint      NOT NULL,
    confirmed_amount  bigint      NOT NULL,
    commission_amount bigint      NOT NULL,
    payout_amount     bigint      NOT NULL,
    batch_run_id      bigint      NOT NULL,
    confirmed_at      timestamptz,
    confirmed_by      bigint,
    paid_at           timestamptz,
    paid_by           bigint,
    created_at        timestamptz NOT NULL,
    updated_at        timestamptz NOT NULL,
    CONSTRAINT fk_settlements_seller_id    FOREIGN KEY (seller_id)    REFERENCES sellers (id),
    CONSTRAINT fk_settlements_batch_run_id FOREIGN KEY (batch_run_id) REFERENCES settlement_batch_runs (id),
    CONSTRAINT fk_settlements_confirmed_by FOREIGN KEY (confirmed_by) REFERENCES admin_users (id),
    CONSTRAINT fk_settlements_paid_by      FOREIGN KEY (paid_by)      REFERENCES admin_users (id),
    -- 셀러·정산일당 정산은 하나
    CONSTRAINT uq_settlements_seller_id_settlement_date UNIQUE (seller_id, settlement_date)
);

CREATE INDEX idx_settlements_settlement_date_status ON settlements (settlement_date, status);  -- 정산 목록, 대시보드

COMMENT ON TABLE  settlements                   IS '셀러별 일 정산';
COMMENT ON COLUMN settlements.id                IS '정산 ID';
COMMENT ON COLUMN settlements.seller_id         IS '셀러 ID';
COMMENT ON COLUMN settlements.settlement_date   IS '정산일 (배치 기준일)';
COMMENT ON COLUMN settlements.status            IS '정산 상태 (CALCULATED: 계산완료, CONFIRMED: 확정, PAID: 지급완료)';
COMMENT ON COLUMN settlements.item_count        IS '포함된 정산 항목 수';
COMMENT ON COLUMN settlements.sales_amount      IS '판매액 합계 (원)';
COMMENT ON COLUMN settlements.canceled_amount   IS '부분취소액 합계 (원)';
COMMENT ON COLUMN settlements.confirmed_amount  IS '확정 금액 합계 (원) = 판매액 - 부분취소액';
COMMENT ON COLUMN settlements.commission_amount IS '수수료 합계 (원)';
COMMENT ON COLUMN settlements.payout_amount     IS '정산 금액 합계 (원, 셀러에게 줄 돈) = 확정 금액 - 수수료';
COMMENT ON COLUMN settlements.batch_run_id      IS '이 정산을 만든 배치 실행 ID';
COMMENT ON COLUMN settlements.confirmed_at      IS '확정 처리 시각';
COMMENT ON COLUMN settlements.confirmed_by      IS '확정 처리한 백오피스 계정 ID';
COMMENT ON COLUMN settlements.paid_at           IS '지급 완료 처리 시각';
COMMENT ON COLUMN settlements.paid_by           IS '지급 완료 처리한 백오피스 계정 ID';
COMMENT ON COLUMN settlements.created_at        IS '등록 시각';
COMMENT ON COLUMN settlements.updated_at        IS '수정 시각';

-- ------------------------------------------------------------
-- settlement_items: 정산 항목 (정산에 들어간 주문 항목과 계산 결과 스냅샷)
-- ------------------------------------------------------------
CREATE TABLE settlement_items (
    id                bigint       GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    settlement_id     bigint       NOT NULL,
    order_item_id     bigint       NOT NULL,
    order_id          bigint       NOT NULL,
    confirmed_date    date         NOT NULL,
    unit_price        bigint       NOT NULL,
    quantity          int          NOT NULL,
    canceled_quantity int          NOT NULL,
    sales_amount      bigint       NOT NULL,
    canceled_amount   bigint       NOT NULL,
    confirmed_amount  bigint       NOT NULL,
    commission_rate   numeric(5,4) NOT NULL,
    commission_amount bigint       NOT NULL,
    payout_amount     bigint       NOT NULL,
    created_at        timestamptz  NOT NULL,
    CONSTRAINT fk_settlement_items_settlement_id FOREIGN KEY (settlement_id) REFERENCES settlements (id),
    CONSTRAINT fk_settlement_items_order_item_id FOREIGN KEY (order_item_id) REFERENCES order_items (id),
    CONSTRAINT fk_settlement_items_order_id      FOREIGN KEY (order_id)      REFERENCES orders (id),
    -- 이중 정산 방지: 한 주문 항목은 정산 하나에만 들어간다
    CONSTRAINT uq_settlement_items_order_item_id UNIQUE (order_item_id)
);

CREATE INDEX idx_settlement_items_settlement_id ON settlement_items (settlement_id);  -- 정산 상세

COMMENT ON TABLE  settlement_items                   IS '정산 항목 (정산에 들어간 주문 항목과 계산 결과)';
COMMENT ON COLUMN settlement_items.id                IS '정산 항목 ID';
COMMENT ON COLUMN settlement_items.settlement_id     IS '정산 ID';
COMMENT ON COLUMN settlement_items.order_item_id     IS '주문 항목 ID (유니크: 이중 정산 방지)';
COMMENT ON COLUMN settlement_items.order_id          IS '주문 ID (화면에 주문번호를 보여 주기 위해)';
COMMENT ON COLUMN settlement_items.confirmed_date    IS '구매확정일 (스냅샷)';
COMMENT ON COLUMN settlement_items.unit_price        IS '단가 (원, 스냅샷)';
COMMENT ON COLUMN settlement_items.quantity          IS '주문 수량 (스냅샷)';
COMMENT ON COLUMN settlement_items.canceled_quantity IS '취소 수량 (스냅샷)';
COMMENT ON COLUMN settlement_items.sales_amount      IS '판매액 (원) = 단가 × 수량';
COMMENT ON COLUMN settlement_items.canceled_amount   IS '부분취소액 (원) = 단가 × 취소 수량';
COMMENT ON COLUMN settlement_items.confirmed_amount  IS '확정 금액 (원) = 판매액 - 부분취소액';
COMMENT ON COLUMN settlement_items.commission_rate   IS '적용한 수수료율 (구매확정일 기준, 스냅샷)';
COMMENT ON COLUMN settlement_items.commission_amount IS '수수료 (원, 항목별 원 단위 반올림)';
COMMENT ON COLUMN settlement_items.payout_amount     IS '정산 금액 (원) = 확정 금액 - 수수료';
COMMENT ON COLUMN settlement_items.created_at        IS '등록 시각';

-- ------------------------------------------------------------
-- settlement_batch_errors: 배치에서 정산하지 못한 항목
-- ------------------------------------------------------------
CREATE TABLE settlement_batch_errors (
    id            bigint       GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    batch_run_id  bigint       NOT NULL,
    order_item_id bigint       NOT NULL,
    error_type    varchar(50)  NOT NULL,
    message       varchar(500),
    created_at    timestamptz  NOT NULL,
    CONSTRAINT fk_settlement_batch_errors_batch_run_id  FOREIGN KEY (batch_run_id)  REFERENCES settlement_batch_runs (id),
    CONSTRAINT fk_settlement_batch_errors_order_item_id FOREIGN KEY (order_item_id) REFERENCES order_items (id)
);

COMMENT ON TABLE  settlement_batch_errors               IS '정산 배치 오류 항목';
COMMENT ON COLUMN settlement_batch_errors.id            IS '배치 오류 ID';
COMMENT ON COLUMN settlement_batch_errors.batch_run_id  IS '배치 실행 ID';
COMMENT ON COLUMN settlement_batch_errors.order_item_id IS '정산하지 못한 주문 항목 ID';
COMMENT ON COLUMN settlement_batch_errors.error_type    IS '오류 종류 (예: NO_COMMISSION_POLICY: 적용할 수수료 정책 없음)';
COMMENT ON COLUMN settlement_batch_errors.message       IS '오류 메시지';
COMMENT ON COLUMN settlement_batch_errors.created_at    IS '등록 시각';
