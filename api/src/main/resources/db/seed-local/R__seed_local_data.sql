-- ============================================================
-- local 프로필 전용 시드 데이터 (application-local.yml에서만 이 폴더를 Flyway 경로에 넣는다)
-- R(반복) 파일: 내용이 바뀌면 다시 실행된다. 그래서 몇 번 실행해도 같은 결과가 되도록
-- 이미 있는 데이터는 건너뛴다 (ON CONFLICT DO NOTHING, NOT EXISTS).
-- 주문·결제·정산 데이터는 넣지 않는다. 화면과 API 흐름으로 만들어야 금액이 맞는다.
--
-- 로컬 테스트 계정 (내 PC DB 전용, 실제 서비스 계정이 아니다)
--   백오피스  admin / admin1234!  (ADMIN)
--   백오피스  ops   / ops1234!    (OPS)
--   구매자    buyer / buyer1234!
-- ============================================================

-- 백오피스 계정
INSERT INTO admin_users (login_id, password_hash, name, role, status, created_at, updated_at) VALUES
    ('admin', '$2a$10$r7M534tF5jLP6gaztnLo5enXsasKHCPTV7xO3pCW4qcJV6FdhsKK2', '관리자',   'ADMIN', 'ACTIVE', now(), now()),
    ('ops',   '$2a$10$YJxRXpgbFal4bLi1vEx5WuA1q0pOzNz5OtJcmG8YbauaJb6kQwOa.', '정산담당', 'OPS',   'ACTIVE', now(), now())
ON CONFLICT (login_id) DO NOTHING;

-- 구매자 계정
INSERT INTO buyers (login_id, password_hash, name, phone, created_at, updated_at) VALUES
    ('buyer', '$2a$10$mEpieNoe6kqD6GyYpuwHBOyu5QwEFBY5QLUA.cgvHKOZp2QEN5bY2', '김구매', '010-0000-0000', now(), now())
ON CONFLICT (login_id) DO NOTHING;

-- 셀러 3곳 (정산 주기 D+1, D+3, D+5)
INSERT INTO sellers (name, business_number, settlement_cycle_days, status, created_at, updated_at) VALUES
    ('하루상점', '000-00-00001', 1, 'ACTIVE', now(), now()),
    ('바른마켓', '000-00-00002', 3, 'ACTIVE', now(), now()),
    ('느린공방', '000-00-00003', 5, 'ACTIVE', now(), now())
ON CONFLICT (business_number) DO NOTHING;

-- 수수료 정책: 2026-01-01부터 무기한 (10%, 8%, 12%)
-- 기간이 겹치면 배제 제약에 걸리는데, ON CONFLICT DO NOTHING은 그 경우에도 건너뛴다
INSERT INTO commission_policies (seller_id, commission_rate, start_date, end_date, created_by, created_at)
SELECT s.id, v.rate, DATE '2026-01-01', NULL, a.id, now()
FROM (VALUES ('000-00-00001', 0.1000),
             ('000-00-00002', 0.0800),
             ('000-00-00003', 0.1200)) AS v (business_number, rate)
JOIN sellers s     ON s.business_number = v.business_number
JOIN admin_users a ON a.login_id = 'admin'
ON CONFLICT DO NOTHING;

-- 상품 (셀러·상품명이 같은 상품이 이미 있으면 건너뛴다)
INSERT INTO products (seller_id, name, price, stock_quantity, status, created_at, updated_at)
SELECT s.id, v.name, v.price, v.stock, 'ON_SALE', now(), now()
FROM (VALUES ('000-00-00001', '아침 식빵',        4500, 100),
             ('000-00-00001', '수제 딸기잼',      8900,  50),
             ('000-00-00002', '유기농 현미 4kg', 23000,  30),
             ('000-00-00002', '무농약 사과 2kg', 19900,  40),
             ('000-00-00003', '도자기 머그컵',   15000,  20),
             ('000-00-00003', '원목 도마',       33000,  10)) AS v (business_number, name, price, stock)
JOIN sellers s ON s.business_number = v.business_number
WHERE NOT EXISTS (SELECT 1 FROM products p WHERE p.seller_id = s.id AND p.name = v.name);

-- 휴일 (영업일 계산 확인용 예시. 실제 공휴일 전체는 백오피스 휴일 화면에서 등록한다)
INSERT INTO holidays (holiday_date, name, created_by, created_at)
SELECT v.holiday_date, v.name, a.id, now()
FROM (VALUES (DATE '2026-12-25', '성탄절'),
             (DATE '2027-01-01', '신정'),
             (DATE '2027-03-01', '삼일절'),
             (DATE '2027-05-05', '어린이날')) AS v (holiday_date, name)
JOIN admin_users a ON a.login_id = 'admin'
ON CONFLICT (holiday_date) DO NOTHING;
