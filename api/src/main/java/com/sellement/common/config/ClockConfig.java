package com.sellement.common.config;

import java.time.Clock;
import java.time.ZoneId;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/**
 * 현재 시각을 주는 {@link Clock}을 빈으로 등록한다.
 *
 * <p>코드에서 {@code LocalDateTime.now()}를 직접 부르지 않고 이 Clock을 주입받아 쓴다.
 * 테스트에서는 고정된 Clock을 넣어 "7일 뒤", "영업일 D+3" 같은 날짜 규칙을 검증한다.
 * 서버 OS의 시간대와 상관없이 업무 날짜는 한국 시간 기준이다.
 */
@Configuration(proxyBeanMethods = false)
public class ClockConfig {

    public static final ZoneId ZONE = ZoneId.of("Asia/Seoul");

    @Bean
    public Clock clock() {
        return Clock.system(ZONE);
    }
}
