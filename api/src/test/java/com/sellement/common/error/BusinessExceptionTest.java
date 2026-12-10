package com.sellement.common.error;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;

/**
 * ErrorCode와 BusinessException의 동작을 확인한다. 스프링 없이 순수 Java로 돈다.
 */
class BusinessExceptionTest {

    @Test
    void 에러_코드에는_HTTP_상태와_기본_메시지가_있다() {
        ErrorCode code = ErrorCode.OUT_OF_STOCK;

        assertThat(code.name()).isEqualTo("OUT_OF_STOCK");          // 응답 code 필드에 들어갈 이름
        assertThat(code.getStatus()).isEqualTo(HttpStatus.CONFLICT);
        assertThat(code.getMessage()).isEqualTo("재고가 부족합니다.");
    }

    @Test
    void 메시지를_안_주면_에러_코드의_기본_메시지를_쓴다() {
        BusinessException e = new BusinessException(ErrorCode.OUT_OF_STOCK);

        assertThat(e.getErrorCode()).isEqualTo(ErrorCode.OUT_OF_STOCK);
        assertThat(e.getMessage()).isEqualTo("재고가 부족합니다.");
    }

    @Test
    void 메시지를_주면_그_메시지를_쓴다() {
        BusinessException e = new BusinessException(
                ErrorCode.CANCEL_QUANTITY_EXCEEDED, "취소 가능한 수량(1개)을 넘었습니다.");

        assertThat(e.getErrorCode().getStatus()).isEqualTo(HttpStatus.BAD_REQUEST);
        assertThat(e.getMessage()).isEqualTo("취소 가능한 수량(1개)을 넘었습니다.");
    }

    @Test
    void throws를_적지_않아도_던질_수_있다() {
        // RuntimeException(unchecked)이라 메서드 선언에 throws가 없어도 컴파일된다
        assertThatThrownBy(() -> decreaseStock(3, 5))
                .isInstanceOf(BusinessException.class)
                .extracting("errorCode")
                .isEqualTo(ErrorCode.OUT_OF_STOCK);
    }

    /** 업무 코드에서 쓰는 모습을 흉내 낸 메서드 */
    private int decreaseStock(int stock, int quantity) {
        if (stock < quantity) {
            throw new BusinessException(ErrorCode.OUT_OF_STOCK);
        }
        return stock - quantity;
    }
}
