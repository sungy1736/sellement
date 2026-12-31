package com.sellement.common.web;

import java.util.List;
import java.util.function.Function;
import org.springframework.data.domain.Page;

/**
 * 목록 응답 형식 (docs/05-api.md 1.3절).
 *
 * <pre>{@code
 * { "content": [...], "page": 0, "size": 20, "totalElements": 135, "totalPages": 7 }
 * }</pre>
 *
 * <p>Spring Data의 {@link Page}를 그대로 응답하지 않는다. Page를 JSON으로 바꾸면 내부 구조
 * (pageable, sort, first, last …)가 모두 나가서 응답 모양이 라이브러리에 묶이기 때문이다.
 *
 * @param <T> 목록 한 칸의 타입 (예: OrderSummaryResponse)
 */
public record PageResponse<T>(
        List<T> content,
        int page,
        int size,
        long totalElements,
        int totalPages) {

    /** Page의 내용을 그대로 담는다 */
    public static <T> PageResponse<T> from(Page<T> page) {
        return new PageResponse<>(
                page.getContent(),
                page.getNumber(),
                page.getSize(),
                page.getTotalElements(),
                page.getTotalPages());
    }

    /** Page의 각 칸을 응답용 타입으로 바꿔 담는다 (예: 엔티티 → 응답 DTO) */
    public static <E, T> PageResponse<T> from(Page<E> page, Function<E, T> mapper) {
        return from(page.map(mapper));
    }
}
