package com.sellement.common.web;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.util.UUID;
import org.slf4j.MDC;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

/**
 * 요청마다 추적 ID를 만들어 MDC와 응답 헤더에 넣는다 (NFR-12, docs/06-architecture.md 9절).
 *
 * <p>MDC에 넣은 값은 같은 요청에서 찍히는 모든 로그(로그 형식의 {@code [traceId]})와
 * 에러 응답의 {@code traceId}에 쓰인다. 문의가 오면 이 값으로 로그를 찾는다.
 *
 * <p>순서: 문자 인코딩 필터 바로 다음, Spring Security 필터(-100)보다 먼저 돈다.
 * 그래서 로그인 검사에서 막힌 401 응답에도 추적 ID가 남는다.
 */
@Component
@Order(Ordered.HIGHEST_PRECEDENCE + 1)
public class TraceIdFilter extends OncePerRequestFilter {

    /** MDC 키. 로그 형식(application.yml)과 에러 처리기가 같은 키로 꺼낸다 */
    public static final String TRACE_ID_KEY = "traceId";

    /** 응답 헤더 이름. 성공 응답에도 붙어서 브라우저 개발자 도구에서 볼 수 있다 */
    public static final String TRACE_ID_HEADER = "X-Trace-Id";

    /** 추적 ID 길이. 로그에서 읽기 쉽게 UUID 앞부분만 쓴다 (예: 8f2c1a9e4b7d) */
    private static final int TRACE_ID_LENGTH = 12;

    @Override
    protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response, FilterChain filterChain)
            throws ServletException, IOException {
        String traceId = newTraceId();
        MDC.put(TRACE_ID_KEY, traceId);                    // 들어갈 때: 이 스레드의 로그에 ID가 붙는다
        response.setHeader(TRACE_ID_HEADER, traceId);      // 응답이 나가기 전에 헤더를 정해 둔다
        try {
            filterChain.doFilter(request, response);       // 뒤쪽(Security → 컨트롤러 → 에러 처리기) 실행
        } finally {
            MDC.remove(TRACE_ID_KEY);                      // 나올 때: 스레드를 재사용하니 꼭 지운다 (예외가 나도)
        }
    }

    private String newTraceId() {
        return UUID.randomUUID().toString().replace("-", "").substring(0, TRACE_ID_LENGTH);
    }
}
