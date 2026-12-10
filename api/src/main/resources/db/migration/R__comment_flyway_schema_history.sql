-- ============================================================
-- Flyway 실행 이력 테이블에 주석 달기
-- flyway_schema_history는 Flyway가 스스로 만들어서 우리 V 파일에 CREATE TABLE이 없다.
-- R(반복) 파일: 모든 V 파일 다음에 실행되고, 이 파일 내용이 바뀔 때마다 다시 실행된다.
-- ============================================================

COMMENT ON TABLE  flyway_schema_history                IS 'Flyway 마이그레이션 실행 이력 (Flyway가 자동으로 만들고 기록한다)';
COMMENT ON COLUMN flyway_schema_history.installed_rank IS '실행 순번';
COMMENT ON COLUMN flyway_schema_history.version        IS '마이그레이션 버전 (V1__auth.sql의 1). 반복(R) 파일은 NULL';
COMMENT ON COLUMN flyway_schema_history.description    IS '설명 (파일 이름의 __ 뒤 부분)';
COMMENT ON COLUMN flyway_schema_history.type           IS '종류 (SQL: SQL 파일, JDBC: 자바 마이그레이션, BASELINE: 기준점)';
COMMENT ON COLUMN flyway_schema_history.script         IS '실행한 파일 이름';
COMMENT ON COLUMN flyway_schema_history.checksum       IS '파일 내용의 체크섬. 실행 후 파일이 바뀌면 검증 실패';
COMMENT ON COLUMN flyway_schema_history.installed_by   IS '실행한 DB 계정';
COMMENT ON COLUMN flyway_schema_history.installed_on   IS '실행 시각';
COMMENT ON COLUMN flyway_schema_history.execution_time IS '실행에 걸린 시간 (밀리초)';
COMMENT ON COLUMN flyway_schema_history.success        IS '성공 여부';
