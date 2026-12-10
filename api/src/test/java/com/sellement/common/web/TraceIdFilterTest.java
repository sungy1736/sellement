package com.sellement.common.web;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import jakarta.servlet.FilterChain;
import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.api.Test;
import org.slf4j.MDC;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;

/**
 * TraceIdFilter의 동작을 확인한다. 서버를 띄우지 않고 가짜 요청·응답 객체로 필터 하나만 돌린다.
 */
class TraceIdFilterTest {

    private final TraceIdFilter filter = new TraceIdFilter();

    @Test
    void 요청_중에는_MDC에_추적_ID가_있고_응답_헤더와_같다() throws Exception {
        MockHttpServletResponse response = new MockHttpServletResponse();
        AtomicReference<String> seenInChain = new AtomicReference<>();
        // 뒤쪽(컨트롤러 자리)에서 MDC 값을 꺼내 기록해 두는 가짜 필터 체인
        FilterChain chain = (req, res) -> seenInChain.set(MDC.get(TraceIdFilter.TRACE_ID_KEY));

        filter.doFilter(new MockHttpServletRequest(), response, chain);

        assertThat(seenInChain.get()).hasSize(12).matches("[0-9a-f]+");
        assertThat(response.getHeader(TraceIdFilter.TRACE_ID_HEADER)).isEqualTo(seenInChain.get());
    }

    @Test
    void 요청이_끝나면_MDC에서_지운다() throws Exception {
        filter.doFilter(new MockHttpServletRequest(), new MockHttpServletResponse(), (req, res) -> { });

        assertThat(MDC.get(TraceIdFilter.TRACE_ID_KEY)).isNull();
    }

    @Test
    void 뒤에서_예외가_나도_MDC에서_지운다() {
        FilterChain failing = (req, res) -> {
            throw new IllegalStateException("컨트롤러에서 난 오류");
        };

        assertThatThrownBy(() -> filter.doFilter(new MockHttpServletRequest(), new MockHttpServletResponse(), failing))
                .isInstanceOf(IllegalStateException.class);
        assertThat(MDC.get(TraceIdFilter.TRACE_ID_KEY)).isNull();    // finally 덕분
    }

    @Test
    void 요청마다_다른_ID를_만든다() throws Exception {
        MockHttpServletResponse first = new MockHttpServletResponse();
        MockHttpServletResponse second = new MockHttpServletResponse();

        filter.doFilter(new MockHttpServletRequest(), first, (req, res) -> { });
        filter.doFilter(new MockHttpServletRequest(), second, (req, res) -> { });

        assertThat(first.getHeader(TraceIdFilter.TRACE_ID_HEADER))
                .isNotEqualTo(second.getHeader(TraceIdFilter.TRACE_ID_HEADER));
    }
}
