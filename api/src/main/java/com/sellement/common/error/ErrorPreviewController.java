package com.sellement.common.error;

import jakarta.validation.Valid;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import org.springframework.context.annotation.Profile;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RestController;

/**
 * 에러 응답 모양을 직접 호출해서 확인하는 local 전용 API.
 *
 * <ul>
 *   <li>{@code GET /api/dev/errors/OUT_OF_STOCK} → 그 에러 코드로 {@link BusinessException}을 던진다</li>
 *   <li>{@code GET /api/dev/errors/validation?name=&quantity=0} → 입력값 검증 실패</li>
 *   <li>{@code GET /api/dev/errors/unexpected} → 예상하지 못한 오류 (500)</li>
 * </ul>
 * local 프로필에서만 등록되므로 다른 프로필에서는 없는 주소다.
 */
@Profile("local")
@RestController
public class ErrorPreviewController {

    @GetMapping("/api/dev/errors/{code}")
    public void throwError(@PathVariable ErrorCode code) {
        throw new BusinessException(code);
    }

    /** 예상하지 못한 오류(버그)를 흉내 낸다. 이 메시지는 응답에 나가면 안 되고 로그에만 남아야 한다 */
    @GetMapping("/api/dev/errors/unexpected")
    public void throwUnexpected() {
        throw new IllegalStateException("내부 세부 정보: DB 비밀번호 같은 것이 여기 있을 수도 있다");
    }

    /** 검증을 통과하면 받은 값을 그대로 돌려준다 */
    @GetMapping("/api/dev/errors/validation")
    public SampleRequest validate(@Valid SampleRequest request) {
        return request;
    }

    /** 검증 연습용 입력값. 쿼리 파라미터 name, quantity가 여기에 담긴다 */
    public record SampleRequest(
            @NotBlank String name,
            @NotNull @Min(1) Integer quantity) {
    }
}
