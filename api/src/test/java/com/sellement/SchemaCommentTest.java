package com.sellement;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;

/**
 * 모든 테이블과 모든 컬럼에 한글 주석(COMMENT ON)이 있는지 확인한다 (docs/04-erd.md 1절).
 * 서버를 띄우면 Flyway가 먼저 실행되므로, 마이그레이션이 끝난 DB를 검사하게 된다.
 */
@SpringBootTest
class SchemaCommentTest {

    @Autowired
    JdbcTemplate jdbc;

    @Test
    void 모든_테이블에_주석이_있다() {
        List<String> missing = jdbc.queryForList("""
                SELECT c.relname
                FROM pg_class c
                JOIN pg_namespace n ON n.oid = c.relnamespace
                WHERE n.nspname = 'public'
                  AND c.relkind = 'r'
                  AND obj_description(c.oid, 'pg_class') IS NULL
                ORDER BY c.relname
                """, String.class);

        assertThat(missing).as("주석이 없는 테이블").isEmpty();
    }

    @Test
    void 모든_컬럼에_주석이_있다() {
        List<String> missing = jdbc.queryForList("""
                SELECT c.relname || '.' || a.attname
                FROM pg_attribute a
                JOIN pg_class c     ON c.oid = a.attrelid
                JOIN pg_namespace n ON n.oid = c.relnamespace
                WHERE n.nspname = 'public'
                  AND c.relkind = 'r'
                  AND a.attnum > 0
                  AND NOT a.attisdropped
                  AND col_description(c.oid, a.attnum) IS NULL
                ORDER BY 1
                """, String.class);

        assertThat(missing).as("주석이 없는 컬럼").isEmpty();
    }
}
