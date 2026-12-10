-- ============================================================
-- V3 catalog 모듈: 상품
-- 기준: docs/04-erd.md 3.3
-- ============================================================

-- ------------------------------------------------------------
-- products: 상품
-- 재고 차감은 조건부 UPDATE로 한다 (stock_quantity >= :qty 일 때만)
-- ------------------------------------------------------------
CREATE TABLE products (
    id             bigint       GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    seller_id      bigint       NOT NULL,
    name           varchar(200) NOT NULL,
    price          bigint       NOT NULL,
    stock_quantity int          NOT NULL,
    status         varchar(30)  NOT NULL,
    created_at     timestamptz  NOT NULL,
    updated_at     timestamptz  NOT NULL,
    CONSTRAINT fk_products_seller_id      FOREIGN KEY (seller_id) REFERENCES sellers (id),
    CONSTRAINT ck_products_price          CHECK (price >= 0),
    CONSTRAINT ck_products_stock_quantity CHECK (stock_quantity >= 0)
);

CREATE INDEX idx_products_seller_id_status ON products (seller_id, status);

COMMENT ON TABLE  products                IS '상품';
COMMENT ON COLUMN products.id             IS '상품 ID';
COMMENT ON COLUMN products.seller_id      IS '판매 셀러 ID';
COMMENT ON COLUMN products.name           IS '상품명';
COMMENT ON COLUMN products.price          IS '판매가 (원)';
COMMENT ON COLUMN products.stock_quantity IS '재고 수량 (0 미만 불가)';
COMMENT ON COLUMN products.status         IS '판매 상태 (ON_SALE: 판매중, STOPPED: 판매중지)';
COMMENT ON COLUMN products.created_at     IS '등록 시각';
COMMENT ON COLUMN products.updated_at     IS '수정 시각';
