package com.sellement.auth.application;

import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import java.time.Duration;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

/**
 * 인증 설정값 ({@code sellement.auth.*}).
 *
 * @param maxLoginFailures  ACC-R2 연속 로그인 실패 허용 횟수
 * @param buyerLockDuration CFG-04 구매자 계정 자동 잠금 해제까지의 시간
 */
@Validated
@ConfigurationProperties(prefix = "sellement.auth")
public record AuthProperties(
        @Positive int maxLoginFailures,
        @NotNull Duration buyerLockDuration
) {
}
