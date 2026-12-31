-- Sellement 로컬 DB 만들기 (Docker 도입 전 임시 방안, #4)
--
-- 실행: 저장소 최상위 폴더에서, 관리자 계정(postgres)으로
--   psql -U postgres -f deploy/local/create-db.sql
--
-- - 비밀번호는 실행할 때 입력받는다. 파일에 남기지 않는다.
-- - 입력한 비밀번호를 api/.env의 DB_PASSWORD에 똑같이 적는다.
-- - 다시 실행해도 된다. 계정과 DB가 이미 있으면 건너뛴다.
-- - 테이블은 만들지 않는다. 서버를 실행하면 Flyway가 만든다.
-- - 화면에 나오는 글은 영어로 둔다. Windows 터미널에서 한글이 깨지지 않게.

\encoding UTF8
\set ON_ERROR_STOP on

\prompt 'Password for new role sellement: ' db_password

-- 1) 계정: 없을 때만 만든다
SELECT format('CREATE ROLE sellement LOGIN PASSWORD %L', :'db_password')
WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'sellement')
\gexec

-- 2) DB: 없을 때만 만든다. 주인은 sellement 계정, 한글을 위해 UTF8
SELECT 'CREATE DATABASE sellement OWNER sellement ENCODING ''UTF8'' TEMPLATE template0'
WHERE NOT EXISTS (SELECT 1 FROM pg_database WHERE datname = 'sellement')
\gexec

-- 3) 결과 확인
SELECT r.rolname AS owner, d.datname AS database, pg_encoding_to_char(d.encoding) AS encoding
FROM pg_database d
JOIN pg_roles r ON r.oid = d.datdba
WHERE d.datname = 'sellement';
