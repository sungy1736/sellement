package com.sellement.common.error;

import org.springframework.http.HttpStatus;

/**
 * 업무 에러 코드. 응답의 {@code code} 필드에 이 이름이 그대로 들어간다.
 *
 * <p>목록과 HTTP 상태는 docs/05-api.md 4절과 1:1로 맞춘다.
 * <ul>
 *   <li>400: 요청 자체가 잘못됨 (값, 금액, 수량)</li>
 *   <li>404: 대상이 없거나 볼 권한이 없음</li>
 *   <li>409: 요청은 맞지만 지금 상태에서는 할 수 없음</li>
 *   <li>502: 외부(토스) 문제</li>
 * </ul>
 */
public enum ErrorCode {

    // 공통
    VALIDATION_FAILED(HttpStatus.BAD_REQUEST, "입력값을 확인해 주세요."),
    UNAUTHORIZED(HttpStatus.UNAUTHORIZED, "로그인이 필요합니다."),
    FORBIDDEN(HttpStatus.FORBIDDEN, "권한이 없습니다."),
    NOT_FOUND(HttpStatus.NOT_FOUND, "대상을 찾을 수 없습니다."),
    INTERNAL_ERROR(HttpStatus.INTERNAL_SERVER_ERROR, "일시적인 오류가 발생했습니다. 잠시 후 다시 시도해 주세요."),

    // auth
    LOGIN_FAILED(HttpStatus.UNAUTHORIZED, "아이디 또는 비밀번호가 맞지 않습니다."),
    ACCOUNT_LOCKED(HttpStatus.UNAUTHORIZED, "계정이 잠겼습니다."),
    DUPLICATE_LOGIN_ID(HttpStatus.CONFLICT, "이미 사용 중인 아이디입니다."),

    // seller
    DUPLICATE_BUSINESS_NUMBER(HttpStatus.CONFLICT, "이미 등록된 사업자번호입니다."),
    COMMISSION_PERIOD_OVERLAP(HttpStatus.CONFLICT, "수수료 정책 기간이 기존 정책과 겹칩니다."),
    INVALID_COMMISSION_START_DATE(HttpStatus.BAD_REQUEST, "수수료 정책 시작일은 내일 이후여야 합니다."),
    HOLIDAY_IN_USE(HttpStatus.CONFLICT, "정산 계산에 이미 쓰인 휴일은 삭제할 수 없습니다."),
    DUPLICATE_HOLIDAY(HttpStatus.CONFLICT, "이미 등록된 휴일입니다."),

    // catalog, order
    PRODUCT_NOT_ON_SALE(HttpStatus.CONFLICT, "판매 중인 상품이 아닙니다."),
    OUT_OF_STOCK(HttpStatus.CONFLICT, "재고가 부족합니다."),
    CART_ITEM_NOT_FOUND(HttpStatus.NOT_FOUND, "장바구니에 없는 항목입니다."),
    CART_ITEM_CHANGED(HttpStatus.CONFLICT, "장바구니 상품의 상태가 바뀌었습니다. 장바구니를 확인해 주세요."),
    ORDER_NOT_PAYABLE(HttpStatus.CONFLICT, "결제할 수 없는 주문입니다."),
    ITEM_NOT_CONFIRMABLE(HttpStatus.CONFLICT, "구매확정할 수 없는 항목입니다."),
    ITEM_NOT_CANCELABLE(HttpStatus.CONFLICT, "취소할 수 없는 항목입니다."),
    CANCEL_QUANTITY_EXCEEDED(HttpStatus.BAD_REQUEST, "취소 가능한 수량을 넘었습니다."),

    // payment
    AMOUNT_MISMATCH(HttpStatus.BAD_REQUEST, "결제 금액이 주문 금액과 다릅니다."),
    PAYMENT_REJECTED(HttpStatus.BAD_REQUEST, "결제가 승인되지 않았습니다."),
    PG_CANCEL_REJECTED(HttpStatus.BAD_REQUEST, "결제 취소가 거절되었습니다."),
    PG_UNAVAILABLE(HttpStatus.BAD_GATEWAY, "결제 서비스에 연결할 수 없습니다. 잠시 후 다시 시도해 주세요."),

    // settlement
    SETTLEMENT_NOT_CONFIRMABLE(HttpStatus.CONFLICT, "확정할 수 없는 정산입니다."),
    SETTLEMENT_NOT_PAYABLE(HttpStatus.CONFLICT, "지급 처리할 수 없는 정산입니다."),
    BATCH_ALREADY_RUNNING(HttpStatus.CONFLICT, "정산 배치가 이미 실행 중입니다."),
    FUTURE_BASE_DATE_NOT_ALLOWED(HttpStatus.BAD_REQUEST, "미래 날짜로는 정산 배치를 실행할 수 없습니다.");

    private final HttpStatus status;
    private final String message;

    ErrorCode(HttpStatus status, String message) {
        this.status = status;
        this.message = message;
    }

    /** 응답 HTTP 상태 */
    public HttpStatus getStatus() {
        return status;
    }

    /** 기본 메시지. 응답의 {@code detail}에 들어간다 (예외에서 따로 주면 그 메시지를 쓴다) */
    public String getMessage() {
        return message;
    }
}
