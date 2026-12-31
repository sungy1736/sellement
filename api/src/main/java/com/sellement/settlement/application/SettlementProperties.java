package com.sellement.settlement.application;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import java.math.RoundingMode;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

/**
 * 정산 설정값 ({@code sellement.settlement.*}).
 *
 * @param roundingMode        CFG-05 수수료 반올림 방식
 * @param allowFutureBaseDate 미래 기준일로 수동 배치 실행 허용 여부 (local에서만 true)
 * @param batchCron           CFG-03 정산 배치 실행 cron
 */
@Validated
@ConfigurationProperties(prefix = "sellement.settlement")
public record SettlementProperties(
        @NotNull RoundingMode roundingMode,
        boolean allowFutureBaseDate,
        @NotBlank String batchCron
) {
}
