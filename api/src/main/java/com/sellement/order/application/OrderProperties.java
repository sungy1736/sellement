package com.sellement.order.application;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import java.time.Duration;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

/**
 * 주문 설정값 ({@code sellement.order.*}).
 *
 * @param paymentExpiry    CFG-01 미결제 주문 만료 시간
 * @param autoConfirmAfter CFG-02 결제 후 자동 구매확정까지의 기간
 * @param autoConfirmCron  CFG-03 자동 구매확정 배치 실행 cron
 * @param expireCron       CFG-03 미결제 주문 만료 배치 실행 cron
 */
@Validated
@ConfigurationProperties(prefix = "sellement.order")
public record OrderProperties(
        @NotNull Duration paymentExpiry,
        @NotNull Duration autoConfirmAfter,
        @NotBlank String autoConfirmCron,
        @NotBlank String expireCron
) {
}
