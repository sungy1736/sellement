package com.sellement.common.error;

/**
 * 업무 규칙을 어겼을 때 던지는 예외. 모든 업무 예외는 이 클래스 하나로 던진다 (docs/06-architecture.md 2.6).
 *
 * <pre>{@code
 * throw new BusinessException(ErrorCode.OUT_OF_STOCK);
 * throw new BusinessException(ErrorCode.CANCEL_QUANTITY_EXCEEDED, "취소 가능한 수량(1개)을 넘었습니다.");
 * }</pre>
 *
 * <p>{@link RuntimeException}을 상속하므로 {@code throws}를 적지 않아도 되고,
 * 트랜잭션 안에서 던지면 롤백된다.
 */
public class BusinessException extends RuntimeException {

    private final ErrorCode errorCode;

    /** 에러 코드의 기본 메시지를 쓴다 */
    public BusinessException(ErrorCode errorCode) {
        this(errorCode, errorCode.getMessage());
    }

    /** 상황에 맞는 메시지를 따로 준다 (예: 남은 수량을 넣은 문장) */
    public BusinessException(ErrorCode errorCode, String message) {
        super(message);
        this.errorCode = errorCode;
    }

    public ErrorCode getErrorCode() {
        return errorCode;
    }
}
