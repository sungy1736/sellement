-- ============================================================
-- V2 seller 모듈: 셀러, 수수료 정책 이력, 휴일
-- 기준: docs/04-erd.md 3.2
-- ============================================================

-- 배제 제약에서 bigint(=)와 기간(&&)을 함께 비교하려면 필요한 확장
CREATE EXTENSION IF NOT EXISTS btree_gist;

-- ------------------------------------------------------------
-- sellers: 셀러
-- ------------------------------------------------------------
CREATE TABLE sellers (
    id                    bigint       GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name                  varchar(100) NOT NULL,
    business_number       varchar(20)  NOT NULL,
    settlement_cycle_days int          NOT NULL DEFAULT 3,
    status                varchar(30)  NOT NULL,
    created_at            timestamptz  NOT NULL,
    updated_at            timestamptz  NOT NULL,
    CONSTRAINT uq_sellers_business_number      UNIQUE (business_number),
    CONSTRAINT ck_sellers_settlement_cycle_days CHECK (settlement_cycle_days >= 1)
);

COMMENT ON TABLE  sellers                       IS '셀러';
COMMENT ON COLUMN sellers.id                    IS '셀러 ID';
COMMENT ON COLUMN sellers.name                  IS '상호';
COMMENT ON COLUMN sellers.business_number       IS '사업자번호 (가상 데이터)';
COMMENT ON COLUMN sellers.settlement_cycle_days IS '정산 주기 D+n 영업일의 n (1 이상, 기본 3)';
COMMENT ON COLUMN sellers.status                IS '셀러 상태 (ACTIVE: 활동, SUSPENDED: 정지)';
COMMENT ON COLUMN sellers.created_at            IS '등록 시각';
COMMENT ON COLUMN sellers.updated_at            IS '수정 시각';

-- ------------------------------------------------------------
-- commission_policies: 수수료 정책 이력
-- 수정·삭제하지 않고 쌓는다. 예외: 무기한 정책의 end_date를 닫을 때만 수정
-- ------------------------------------------------------------
CREATE TABLE commission_policies (
    id              bigint       GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    seller_id       bigint       NOT NULL,
    commission_rate numeric(5,4) NOT NULL,
    start_date      date         NOT NULL,
    end_date        date,
    created_by      bigint       NOT NULL,
    created_at      timestamptz  NOT NULL,
    CONSTRAINT fk_commission_policies_seller_id  FOREIGN KEY (seller_id)  REFERENCES sellers (id),
    CONSTRAINT fk_commission_policies_created_by FOREIGN KEY (created_by) REFERENCES admin_users (id),
    CONSTRAINT ck_commission_policies_rate       CHECK (commission_rate BETWEEN 0 AND 1),
    CONSTRAINT ck_commission_policies_period     CHECK (end_date >= start_date),
    -- 같은 셀러의 정책 기간이 겹치면 거부한다. end_date가 NULL이면 끝없는 기간
    CONSTRAINT ex_commission_policies_no_overlap
        EXCLUDE USING gist (seller_id WITH =, daterange(start_date, end_date, '[]') WITH &&)
);

CREATE INDEX idx_commission_policies_seller_id_start_date
    ON commission_policies (seller_id, start_date);

COMMENT ON TABLE  commission_policies                 IS '셀러별 기간별 수수료율 이력';
COMMENT ON COLUMN commission_policies.id              IS '수수료 정책 ID';
COMMENT ON COLUMN commission_policies.seller_id       IS '셀러 ID';
COMMENT ON COLUMN commission_policies.commission_rate IS '수수료율 (0.1000 = 10%)';
COMMENT ON COLUMN commission_policies.start_date      IS '적용 시작일 (포함)';
COMMENT ON COLUMN commission_policies.end_date        IS '적용 종료일 (포함). NULL이면 무기한';
COMMENT ON COLUMN commission_policies.created_by      IS '등록한 백오피스 계정 ID';
COMMENT ON COLUMN commission_policies.created_at      IS '등록 시각';

-- ------------------------------------------------------------
-- holidays: 휴일 (영업일 계산용)
-- ------------------------------------------------------------
CREATE TABLE holidays (
    holiday_date date        PRIMARY KEY,
    name         varchar(50) NOT NULL,
    created_by   bigint      NOT NULL,
    created_at   timestamptz NOT NULL,
    CONSTRAINT fk_holidays_created_by FOREIGN KEY (created_by) REFERENCES admin_users (id)
);

COMMENT ON TABLE  holidays              IS '휴일 (정산 예정일의 영업일 계산에서 뺀다)';
COMMENT ON COLUMN holidays.holiday_date IS '휴일 날짜';
COMMENT ON COLUMN holidays.name         IS '휴일 이름 (예: 성탄절)';
COMMENT ON COLUMN holidays.created_by   IS '등록한 백오피스 계정 ID';
COMMENT ON COLUMN holidays.created_at   IS '등록 시각';
