package com.sellement.common.web;

import java.util.List;
import java.util.stream.IntStream;
import org.springframework.context.annotation.Profile;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.Pageable;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * 목록 응답 모양을 직접 호출해서 확인하는 local 전용 API.
 *
 * <p>{@code GET /api/dev/page?page=1&size=3} → 가짜 상품 10개 중 그 페이지를 돌려준다.
 * DB 없이 메모리의 목록을 자른다. local 프로필에서만 등록된다.
 */
@Profile("local")
@RestController
public class PagePreviewController {

    private static final List<String> ITEMS = IntStream.rangeClosed(1, 10)
            .mapToObj(i -> "상품 " + i)
            .toList();

    @GetMapping("/api/dev/page")
    public PageResponse<ItemResponse> page(Pageable pageable) {
        int from = (int) Math.min(pageable.getOffset(), ITEMS.size());
        int to = Math.min(from + pageable.getPageSize(), ITEMS.size());
        Page<String> page = new PageImpl<>(ITEMS.subList(from, to), pageable, ITEMS.size());

        return PageResponse.from(page, ItemResponse::new);
    }

    /** 목록 한 칸 */
    public record ItemResponse(String name) {
    }
}
