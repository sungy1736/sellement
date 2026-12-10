-- ============================================================
-- V1 auth 모듈: 백오피스 계정, 구매자 계정
-- 기준: docs/04-erd.md 3.1
-- ============================================================

-- ------------------------------------------------------------
-- admin_users: 백오피스 계정
-- ------------------------------------------------------------
CREATE TABLE admin_users (
    id                 bigint       GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    login_id           varchar(50)  NOT NULL,
    password_hash      varchar(100) NOT NULL,
    name               varchar(50)  NOT NULL,
    role               varchar(30)  NOT NULL,
    status             varchar(30)  NOT NULL,
    failed_login_count int          NOT NULL DEFAULT 0,
    locked_at          timestamptz,
    last_login_at      timestamptz,
    created_at         timestamptz  NOT NULL,
    updated_at         timestamptz  NOT NULL,
    CONSTRAINT uq_admin_users_login_id UNIQUE (login_id)
);

COMMENT ON TABLE  admin_users                    IS '백오피스 계정 (정산 담당자, 관리자)';
COMMENT ON COLUMN admin_users.id                 IS '백오피스 계정 ID';
COMMENT ON COLUMN admin_users.login_id           IS '로그인 아이디';
COMMENT ON COLUMN admin_users.password_hash      IS '비밀번호 BCrypt 해시';
COMMENT ON COLUMN admin_users.name               IS '이름';
COMMENT ON COLUMN admin_users.role               IS '권한 (ADMIN: 관리자, OPS: 운영 담당자)';
COMMENT ON COLUMN admin_users.status             IS '계정 상태 (ACTIVE: 사용, LOCKED: 잠김)';
COMMENT ON COLUMN admin_users.failed_login_count IS '연속 로그인 실패 횟수';
COMMENT ON COLUMN admin_users.locked_at          IS '잠긴 시각. ADMIN이 해제한다';
COMMENT ON COLUMN admin_users.last_login_at      IS '마지막 로그인 시각';
COMMENT ON COLUMN admin_users.created_at         IS '등록 시각';
COMMENT ON COLUMN admin_users.updated_at         IS '수정 시각';

-- ------------------------------------------------------------
-- buyers: 구매자 계정
-- ------------------------------------------------------------
CREATE TABLE buyers (
    id                 bigint       GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    login_id           varchar(50)  NOT NULL,
    password_hash      varchar(100) NOT NULL,
    name               varchar(50)  NOT NULL,
    phone              varchar(20)  NOT NULL,
    failed_login_count int          NOT NULL DEFAULT 0,
    locked_until       timestamptz,
    last_login_at      timestamptz,
    created_at         timestamptz  NOT NULL,
    updated_at         timestamptz  NOT NULL,
    CONSTRAINT uq_buyers_login_id UNIQUE (login_id)
);

COMMENT ON TABLE  buyers                    IS '구매자 계정';
COMMENT ON COLUMN buyers.id                 IS '구매자 ID';
COMMENT ON COLUMN buyers.login_id           IS '로그인 아이디';
COMMENT ON COLUMN buyers.password_hash      IS '비밀번호 BCrypt 해시';
COMMENT ON COLUMN buyers.name               IS '이름';
COMMENT ON COLUMN buyers.phone              IS '휴대폰 번호. 화면·로그에서는 가린다';
COMMENT ON COLUMN buyers.failed_login_count IS '연속 로그인 실패 횟수';
COMMENT ON COLUMN buyers.locked_until       IS '이 시각까지 로그인 잠김. 지나면 자동 해제';
COMMENT ON COLUMN buyers.last_login_at      IS '마지막 로그인 시각';
COMMENT ON COLUMN buyers.created_at         IS '가입 시각';
COMMENT ON COLUMN buyers.updated_at         IS '수정 시각';
