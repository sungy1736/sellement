package com.sellement.common.config;

import static org.assertj.core.api.Assertions.assertThat;

import com.sellement.auth.application.AuthProperties;
import com.sellement.order.application.OrderProperties;
import com.sellement.settlement.application.SettlementProperties;
import java.math.RoundingMode;
import java.time.Duration;
import org.junit.jupiter.api.Nested;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.runner.ApplicationContextRunner;
import org.springframework.context.annotation.Configuration;
import org.springframework.test.context.ActiveProfiles;

/**
 * 프로필별 yml 값이 설정 클래스에 맞게 들어가는지 확인한다.
 * 설정 클래스만 띄우므로 DB 없이 돈다.
 */
class SellementPropertiesTest {

    @Configuration(proxyBeanMethods = false)
    @EnableConfigurationProperties({OrderProperties.class, AuthProperties.class, SettlementProperties.class})
    static class PropertiesOnly {
    }

    @Nested
    // 기본 프로필(local)을 끄고 application.yml만 읽는다
    @SpringBootTest(classes = PropertiesOnly.class, webEnvironment = SpringBootTest.WebEnvironment.NONE,
            properties = "spring.profiles.default=default")
    class Base {

        @Autowired OrderProperties order;
        @Autowired AuthProperties auth;
        @Autowired SettlementProperties settlement;

        @Test
        void 프로필이_없으면_application_yml_기본값을_쓴다() {
            assertThat(order.paymentExpiry()).isEqualTo(Duration.ofMinutes(30));
            assertThat(order.autoConfirmAfter()).isEqualTo(Duration.ofDays(7));
            assertThat(order.autoConfirmCron()).isEqualTo("0 0 1 * * *");
            assertThat(order.expireCron()).isEqualTo("0 */10 * * * *");
            assertThat(auth.maxLoginFailures()).isEqualTo(5);
            assertThat(auth.buyerLockDuration()).isEqualTo(Duration.ofMinutes(30));
            assertThat(settlement.roundingMode()).isEqualTo(RoundingMode.HALF_UP);
            assertThat(settlement.allowFutureBaseDate()).isFalse();
        }
    }

    @Nested
    @SpringBootTest(classes = PropertiesOnly.class, webEnvironment = SpringBootTest.WebEnvironment.NONE)
    @ActiveProfiles("local")
    class Local {

        @Autowired OrderProperties order;
        @Autowired AuthProperties auth;
        @Autowired SettlementProperties settlement;

        @Test
        void local은_시간을_줄인_값으로_덮어쓴다() {
            assertThat(order.paymentExpiry()).isEqualTo(Duration.ofMinutes(3));
            assertThat(order.autoConfirmAfter()).isEqualTo(Duration.ofMinutes(5));
            assertThat(order.expireCron()).isEqualTo("15 * * * * *");
            assertThat(auth.buyerLockDuration()).isEqualTo(Duration.ofMinutes(1));
            assertThat(settlement.allowFutureBaseDate()).isTrue();
            // local에 없는 값은 application.yml 값이 그대로 남는다
            assertThat(auth.maxLoginFailures()).isEqualTo(5);
            assertThat(settlement.roundingMode()).isEqualTo(RoundingMode.HALF_UP);
        }
    }

    @Test
    void 필수값이_비면_앱이_뜨지_않는다() {
        new ApplicationContextRunner()
                .withUserConfiguration(OrderOnly.class)
                .withPropertyValues(
                        "sellement.order.auto-confirm-after=7d",
                        "sellement.order.auto-confirm-cron=0 0 1 * * *",
                        "sellement.order.expire-cron=0 */10 * * * *"
                        // payment-expiry 누락
                )
                .run(context -> assertThat(context)
                        .hasFailed()
                        .getFailure().rootCause().hasMessageContaining("paymentExpiry"));
    }

    @Configuration(proxyBeanMethods = false)
    @EnableConfigurationProperties(OrderProperties.class)
    static class OrderOnly {
    }
}
