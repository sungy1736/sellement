# 02. 설정값과 프로필

| 항목 | 내용 |
|---|---|
| 이슈 | #5 프로필·설정값 구성 (local) |
| 버전 | Spring Boot 4.2.0, Java 21 |
| 작성 | 설명은 Claude, "헷갈렸던 것"은 직접 |

## 한 줄 요약

**설정값은 코드 밖(yml)에 두고, 환경마다 다른 값은 프로필 파일로 덮어쓴다.** 코드에서는 `@ConfigurationProperties` 객체로 타입 있게 꺼내 쓴다.

---

## 값 흐름 따라가기: `payment-expiry`

yml 글자 `3m` → Boot가 `Duration` 3분으로 바꿔 `OrderProperties`에 넣고 → 코드에서 `order.paymentExpiry()`로 꺼내 쓴다.

**① `application.yml`: 바탕값**
```yaml
sellement:                 # 우리 프로젝트 설정 묶음
  order:                   # 그 안의 "주문" 묶음
    payment-expiry: 30m    # 미결제 만료 시간 = 30분  (전체 키: sellement.order.payment-expiry)
```

**② `application-local.yml`: local일 때 덮어쓰기**
```yaml
sellement:
  order:
    payment-expiry: 3m     # 같은 키 → 30m 대신 이 값이 이긴다
```

**③ `OrderProperties.java`: 값을 받는 자바 객체**
```java
@ConfigurationProperties(prefix = "sellement.order")  // sellement.order 아래 값을 이 객체에 넣는다 (서버 켤 때 Boot가)
public record OrderProperties(
        @NotNull Duration paymentExpiry,  // payment-expiry ↔ paymentExpiry 자동 연결
                                          // Duration: "3m" 글자를 3분으로 바꿔 넣는다
                                          // @NotNull: 값이 없으면 서버를 안 켠다
        ...
```

**④ `SellementPropertiesTest.java`: 꺼내서 확인**
```java
assertThat(order.paymentExpiry()).isEqualTo(Duration.ofMinutes(3));  // 꺼낸 값이 3분이어야 한다
```
나중에 주문 만료 기능을 만들면 ④ 자리에 실제 주문 코드가 들어간다.

### `OrderProperties.java` 전체 한 줄씩

```java
package com.sellement.order.application;    // 주문 모듈의 application 층 (값을 쓰는 곳이 주문 모듈이라서)

@Validated                                   // 아래 @NotNull, @NotBlank 검사를 켠다
@ConfigurationProperties(prefix = "sellement.order")   // yml의 sellement.order 아래 값을 이 객체에 넣어라
public record OrderProperties(               // record = 값만 담는 상자. 한 번 만들면 안 바뀐다
        @NotNull Duration paymentExpiry,     // payment-expiry  → "3m"  → 3분 (Duration)
        @NotNull Duration autoConfirmAfter,  // auto-confirm-after → "5m" → 5분
        @NotBlank String autoConfirmCron,    // auto-confirm-cron → 글자 그대로. 빈 글자면 안 켠다
        @NotBlank String expireCron          // expire-cron → 글자 그대로
) {
}
```

| 부분 | 뜻 |
|---|---|
| `prefix = "sellement.order"` | yml에서 어느 묶음을 읽을지 |
| 이름 연결 | yml `payment-expiry`(하이픈) ↔ 자바 `paymentExpiry`(대문자)를 Boot가 자동으로 맞춘다 |
| `Duration` | `30m`, `7d` 같은 글자를 "시간 길이"로 바꿔 준다 |
| `record` | getter·생성자를 안 써도 된다. 값은 `order.paymentExpiry()`처럼 괄호를 붙여 꺼낸다 |
| `@Validated` + `@NotNull` | 값이 없으면 서버가 안 켜진다 (6절) |

`AuthProperties`, `SettlementProperties`도 모양이 같다. `prefix`와 칸만 다르다.

**등록:** 메인 클래스의 `@ConfigurationPropertiesScan`이 이 클래스를 찾아서 빈(Spring이 관리하는 객체)으로 만든다 (7절). 그래서 다른 클래스에서 주입받아 쓸 수 있다.

### 테스트 한 줄씩 (`SellementPropertiesTest.java`)

```java
@Configuration(proxyBeanMethods = false)
@EnableConfigurationProperties({OrderProperties.class, AuthProperties.class, SettlementProperties.class})
static class PropertiesOnly { }        // 테스트용 미니 앱: 설정 객체 3개만 띄운다 (DB·Tomcat 없이 빠르게)

@Nested                                // 테스트 묶음 하나 (Local 상황)
@SpringBootTest(classes = PropertiesOnly.class, webEnvironment = SpringBootTest.WebEnvironment.NONE)
                                       // 위 미니 앱을 띄운다. 웹 서버는 안 켠다
@ActiveProfiles("local")               // local 프로필로 → application-local.yml도 읽힌다
class Local {

    @Autowired OrderProperties order;  // Spring이 만든 설정 객체를 받아 온다 (주입)

    @Test                              // 이 메서드가 테스트 하나
    void local은_시간을_줄인_값으로_덮어쓴다() {
        assertThat(order.paymentExpiry()).isEqualTo(Duration.ofMinutes(3));
        //         ↑ 실제 값                  ↑ 기대하는 값. 다르면 실패
    }
}
```

| 테스트 | 프로필 | 확인하는 것 |
|---|---|---|
| `Base` | 없음 (`spring.profiles.default=default`로 local을 끈다) | `application.yml` 값만 들어온다 (30분, 7일) |
| `Local` | local | local 값으로 덮어쓰고(3분), 안 적은 값은 그대로(5회) |
| `필수값이_비면_앱이_뜨지_않는다` | 없음 | `payment-expiry`를 빼면 앱이 안 켜지고 메시지에 `paymentExpiry`가 나온다 |

**기억할 것**
1. **yml 값은 `@ConfigurationProperties` record에 담겨 자바 객체가 된다.** 이름은 자동 연결, `"3m"`은 `Duration` 3분으로 바뀐다.
2. **테스트는 "실제 값 vs 기대 값" 비교다.** `assertThat(실제).isEqualTo(기대)`가 다르면 실패하고 둘 다 보여 준다.

**눈으로 확인:** IntelliJ에서 `SellementPropertiesTest` ▶ → 아래 Run 창에 `Base`, `Local`, `필수값이_비면...` 3개가 ✓로 뜬다.

---

## 1. 왜 설정값을 코드 밖에 두나

| 상황 | 코드에 박으면 | yml에 두면 |
|---|---|---|
| 미결제 주문 만료 30분 → 로컬에서 3분으로 테스트 | 코드 수정 → 다시 빌드 → 테스트 끝나면 되돌리기 | `application-local.yml`에 `3m`만 적는다 |
| 운영 DB 비밀번호 | 저장소에 비밀번호가 올라감 | `.env`나 서버 환경 변수로 주입 |
| 값 변경 이력 | 코드 속에 흩어져 찾기 어렵다 | yml 한 곳에 모여 있다 |

## 2. 프로필이란

같은 jar를 **어떤 환경으로 실행하는지** 나타내는 이름표다.

> 쉽게: 휴대폰의 "무음 모드 / 일반 모드"와 같다. 휴대폰(코드)은 그대로고, 모드(프로필)에 따라 설정 묶음만 바뀐다.
>
> - 개발할 때 묶음 = `local` (만료 3분, SQL 로그 보임). 서버에 올릴 때 묶음은 AWS·Docker를 구축할 때 만든다.
> - 파일 이름 `application-local.yml`의 `-local` 부분이 프로필 이름이다.

| 파일 | 언제 읽나 | Sellement에 넣은 것 |
|---|---|---|
| `application.yml` | 항상 | 공통 설정 + **업무 규칙의 실제 값** (만료 30분, 자동 확정 7일) |
| `application-local.yml` | `local` 프로필일 때 | 짧은 시간 값, SQL 로그 |
| (나중에) 배포용 yml | 배포용 프로필일 때 | AWS·Docker 구축 때 추가. 예: JSON 로그 |

> **지금은 local만 쓰는 이유:** 개발은 내 PC에서만 한다. 서버가 없는데 서버용 설정을 미리 만들면 확인할 방법이 없는 설정만 늘어난다. 필요해질 때 만든다.

- 프로필 파일은 **바꿀 값만** 적는다. 적지 않은 값은 `application.yml` 값이 그대로 남는다.
- 같은 키가 둘 다 있으면 **프로필 파일이 이긴다.**

### 프로필을 켜는 줄 (`application.yml`)

```yaml
spring:
  profiles:
    default: local     # 프로필을 따로 정하지 않고 실행하면 local로 켠다
```

이 줄 덕분에 IntelliJ ▶만 눌러도 `application-local.yml`이 읽힌다. 로그: `No active profile set, falling back to 1 default profile: "local"`.

### `application-local.yml` 한 줄씩

```yaml
sellement:
  order:
    payment-expiry: 3m                 # 미결제 주문 만료: 30분 → 3분
    auto-confirm-after: 5m             # 자동 구매확정: 7일 → 5분
    auto-confirm-cron: "0 * * * * *"   # 자동 구매확정 배치: 매일 01시 → 매분 (cron은 9절)
    expire-cron: "15 * * * * *"        # 미결제 만료 배치: 10분마다 → 매분
  auth:
    buyer-lock-duration: 1m            # 로그인 5번 틀리면 잠금: 30분 → 1분
                                       # max-login-failures(5회)는 안 적었다 → application.yml 값 그대로
  settlement:
    allow-future-base-date: true       # 미래 날짜로 정산 배치를 미리 돌려 보기: 막힘 → 허용
    batch-cron: "30 * * * * *"         # 정산 배치: 매일 02시 → 매분
                                       # rounding-mode(HALF_UP)는 안 적었다 → application.yml 값 그대로

logging:
  level:
    org.hibernate.SQL: debug           # 실행되는 SQL을 로그로 보여 준다
    org.hibernate.orm.jdbc.bind: trace # SQL의 ? 자리에 들어간 값도 보여 준다
```

**같은 키를 나란히 보면**

| 키 | `application.yml` | `application-local.yml` | local로 실행하면 |
|---|---|---|---|
| `payment-expiry` | 30m | 3m | **3m** (local이 이김) |
| `auto-confirm-after` | 7d | 5m | **5m** |
| `buyer-lock-duration` | 30m | 1m | **1m** |
| `max-login-failures` | 5 | (없음) | **5** (바탕값 그대로) |
| `rounding-mode` | HALF_UP | (없음) | **HALF_UP** (바탕값 그대로) |

**왜 줄이나:** "결제 안 하면 30분 뒤 만료", "7일 뒤 자동 구매확정"을 개발하면서 30분, 7일을 기다릴 수 없다. 규칙은 그대로 두고 시간만 줄여서 바로 확인한다.

**기억할 것**
1. **local 파일은 "바꿀 것만 적은 메모".** 같은 키는 local이 이기고, 없는 키는 `application.yml` 값이 남는다.
2. **`spring.profiles.default: local`** 덕분에 아무것도 안 정하고 실행하면 local이다.

**눈으로 확인:** 10.3 실습(`3m` → `2m`으로 바꾸고 테스트 실행 → `expected: 3M but was: 2M`)이 바로 이 덮어쓰기를 확인한 것이다.

### 프로필 지정 방법

| 방법 | 예 | 쓰는 곳 |
|---|---|---|
| 기본 프로필 | `spring.profiles.default: local` | 아무것도 안 정하면 local (Sellement 설정) |
| 실행 인자 | `--spring.profiles.active=local` | 터미널 실행 |
| 환경 변수 | `SPRING_PROFILES_ACTIVE=dev` | Docker, 서버 (나중에) |
| IntelliJ | Run Configuration → Active profiles | 개발 PC |
| 테스트 | `@ActiveProfiles("local")` | 테스트 코드 |

> `default`와 `active`의 차이: `active`를 아무도 정하지 않았을 때만 `default`가 쓰인다. 나중에 서버에서 `active=dev`처럼 주면 local은 무시된다.

## 3. 설정값 우선순위 (높은 것이 이긴다)

| 순위 | 출처 | 예 |
|---|---|---|
| 1 | 실행 인자 | `--server.port=9000` |
| 2 | 환경 변수 | `SERVER_PORT=9000` |
| 3 | `spring.config.import`로 읽은 파일 | `.env` |
| 4 | 프로필 yml | `application-local.yml` |
| 5 | 기본 yml | `application.yml` |

밖에서 주는 값(인자, 환경 변수)이 파일보다 세다. 그래서 운영에서는 yml을 고치지 않고 환경 변수로 덮어쓸 수 있다.

> 환경 변수 이름 규칙: `sellement.order.payment-expiry` → `SELLEMENT_ORDER_PAYMENTEXPIRY` (점은 `_`, 하이픈은 지우고 대문자).

## 4. 설정값 꺼내 쓰기: `@Value` vs `@ConfigurationProperties`

| | `@Value("${sellement.order.payment-expiry}")` | `@ConfigurationProperties(prefix = "sellement.order")` |
|---|---|---|
| 단위 | 값 하나씩 | 관련 값을 한 객체로 묶음 |
| 타입 변환 | 기본 변환만 | `30m` → `Duration`, `HALF_UP` → `RoundingMode` 등 |
| 오타 | 실행해야 안다 | IDE 자동완성 (configuration-processor) |
| 검증 | 없음 | `@Validated` + `@NotNull` 등 |
| 테스트 | 필드 주입이라 번거롭다 | 객체를 `new`로 만들어 넣으면 된다 |
| Sellement | 쓰지 않는다 | **이것을 쓴다** |

### 이름 바꿈 규칙 (relaxed binding)

yml의 `payment-expiry`(케밥) ↔ 자바의 `paymentExpiry`(카멜)가 자동으로 연결된다.

### 왜 record인가

| 장점 | 설명 |
|---|---|
| 불변 | 생성자로 한 번 넣으면 바뀌지 않는다. 실행 중 누가 설정을 바꿀 수 없다 |
| 짧다 | getter, 생성자를 안 써도 된다. 값은 `order.paymentExpiry()`로 꺼낸다 |
| 생성자 바인딩 | Boot가 생성자에 값을 넣어 준다. setter가 필요 없다 |

## 5. 시간 값 쓰는 법 (`Duration`)

| yml에 쓰는 값 | 뜻 |
|---|---|
| `30s` | 30초 |
| `3m` | 3분 |
| `1h` | 1시간 |
| `7d` | 7일 |
| `30` | 단위 없으면 **밀리초** (헷갈리니 단위를 꼭 쓴다) |

## 6. 검증 (`@Validated`)

```java
@Validated
@ConfigurationProperties(prefix = "sellement.order")
public record OrderProperties(
        @NotNull Duration paymentExpiry, ...
```

- 값이 빠지거나 틀리면 **서버가 뜨지 않는다.** 실행 중에 NullPointerException으로 터지는 것보다 낫다 (빨리 실패하기).
- 오류 메시지에 어떤 값이 문제인지 나온다 (`paymentExpiry`).

## 7. 설정 클래스 등록: `@ConfigurationPropertiesScan`

| 방법 | 설명 |
|---|---|
| `@ConfigurationPropertiesScan` (메인 클래스) | 패키지 아래의 `@ConfigurationProperties` 클래스를 모두 찾아 등록한다. Sellement는 이것을 쓴다 |
| `@EnableConfigurationProperties(X.class)` | 클래스를 하나씩 지정한다. 테스트에서 필요한 것만 띄울 때 쓴다 |

## 8. 현재 시각은 `Clock`으로

```java
// 이렇게 쓰지 않는다
LocalDateTime.now();
// 이렇게 쓴다
LocalDateTime.now(clock);   // clock은 주입받은 Clock 빈
```

| 이유 | 설명 |
|---|---|
| 테스트 | "결제 후 7일 뒤 자동 구매확정"을 테스트하려고 7일을 기다릴 수 없다. 테스트에서 고정된 Clock을 넣으면 원하는 날짜로 만들 수 있다 |
| 시간대 | 서버(EC2) 시간대가 UTC여도 업무 날짜는 한국 날짜로 계산해야 한다. Clock을 `Asia/Seoul`로 만든다 |

### `ClockConfig.java` 한 줄씩

```java
package com.sellement.common.config;        // 공통 모듈의 설정 폴더 (모든 모듈이 같이 쓰니까)

@Configuration(proxyBeanMethods = false)     // "이 클래스는 빈을 만드는 설정 클래스다"
public class ClockConfig {

    public static final ZoneId ZONE = ZoneId.of("Asia/Seoul");   // 한국 시간대. 다른 곳에서도 쓸 수 있게 상수로

    @Bean                                    // 이 메서드가 돌려주는 객체를 Spring이 관리한다 (빈 등록)
    public Clock clock() {
        return Clock.system(ZONE);           // 실제 현재 시각을 한국 시간대로 알려 주는 시계
    }
}
```

| 부분 | 뜻 |
|---|---|
| `@Configuration` + `@Bean` | 직접 만든 객체를 Spring에 맡기는 방법. 이후 다른 클래스는 `Clock`을 생성자로 받아 쓴다 (주입) |
| `Clock.system(ZONE)` | 진짜 시계. 서버에서는 이것이 쓰인다 |
| `Clock.fixed(...)` | 멈춘 시계. 테스트에서 "지금은 2026-12-01 10:00"처럼 고정할 때 쓴다 |

**나중에 쓰는 모습 (자동 구매확정 기능 예시)**

```java
// 서버: 진짜 시계가 주입된다
LocalDateTime now = LocalDateTime.now(clock);
if (paidAt.plus(autoConfirmAfter).isBefore(now)) { ... 구매확정 ... }

// 테스트: 멈춘 시계를 넣어 "결제 후 8일 뒤"를 바로 만든다 (결제가 12/1이었다면 12/9로 고정)
Clock eightDaysLater = Clock.fixed(Instant.parse("2026-12-09T01:00:00Z"), ClockConfig.ZONE);
```

**기억할 것**
1. **`@Bean` = 직접 만든 객체를 Spring에 등록.** 등록된 `Clock`은 필요한 곳에 주입된다.
2. **현재 시각은 `now(clock)`으로.** 테스트에서는 시계를 고정해 날짜 규칙을 바로 확인한다.

**눈으로 확인:** 아직 `Clock`을 쓰는 기능이 없어서 볼 것은 없다. 주문 만료·자동 구매확정 기능을 만들 때 테스트로 확인한다.

## 9. 이번 이슈에서 만든 것

| 파일 | 내용 |
|---|---|
| `application.yml` | `spring.profiles.default: local`, `sellement.*` 업무 규칙의 실제 값 |
| `application-local.yml` | 시간 단축 값, 매분 배치, SQL 로그 |
| `order/application/OrderProperties` | 미결제 만료, 자동 구매확정 기간, 배치 cron 2개 |
| `auth/application/AuthProperties` | 로그인 실패 허용 횟수, 잠금 시간 |
| `settlement/application/SettlementProperties` | 반올림 방식, 미래 기준일 허용, 배치 cron |
| `common/config/ClockConfig` | `Clock` 빈 (Asia/Seoul) |
| `SellementApiApplication` | `@ConfigurationPropertiesScan` 추가 |
| `SellementPropertiesTest` | 프로필별 값 확인, 필수값 누락 시 실패 확인 (DB 없이 돈다) |

### 설정값 표 (03 6절 CFG와 연결)

| 키 | 기본값 (application.yml) | local | 근거 |
|---|---|---|---|
| `sellement.order.payment-expiry` | 30m | 3m | CFG-01 |
| `sellement.order.auto-confirm-after` | 7d | 5m | CFG-02 |
| `sellement.order.auto-confirm-cron` | 매일 01:00 | 매분 0초 | CFG-03 |
| `sellement.order.expire-cron` | 10분마다 | 매분 15초 | CFG-03 |
| `sellement.settlement.batch-cron` | 매일 02:00 | 매분 30초 | CFG-03 |
| `sellement.auth.max-login-failures` | 5 | 5 | ACC-R2 |
| `sellement.auth.buyer-lock-duration` | 30m | 1m | CFG-04 |
| `sellement.settlement.rounding-mode` | HALF_UP | HALF_UP | CFG-05 |
| `sellement.settlement.allow-future-base-date` | false | true | FR-STL-12 |

### cron 읽는 법 (Spring은 6자리)

| 자리 | 초 | 분 | 시 | 일 | 월 | 요일 |
|---|---|---|---|---|---|---|
| `0 0 1 * * *` | 0 | 0 | 1 | 매일 | 매월 | 매요일 → 매일 01:00:00 |
| `0 */10 * * * *` | 0 | 10분마다 | 매시 | | | → 10분마다 |
| `30 * * * * *` | 30 | 매분 | | | | → 매분 30초 |

> 리눅스 crontab은 5자리(분부터)다. Spring은 **초**가 맨 앞에 하나 더 있다.

### 구현하면서 메운 구멍

- 03 4절에 "미결제 주문 만료 10분마다"가 있었는데 설정 키가 없었다. local은 만료가 3분이라 10분마다 돌면 테스트가 느리다 → `expire-cron` 추가.
- 서버 배포용 프로필(prod)은 지금 만들지 않는다. 개발은 local로만 하고, AWS·Docker를 구축할 때 배포용 프로필을 만든다.
- 06 7절 yml 예시의 `sellement.scheduler.*`를 모듈별 키(`order.*-cron`, `settlement.batch-cron`)로 옮겼다. 설정값은 그 값을 쓰는 모듈이 갖는다 (모듈 경계).

---

## 10. 실습 기록

### 10.1 프로필 지정 없이 실행

```
No active profile set, falling back to 1 default profile: "local"
```

`spring.profiles.default: local`이 동작한다.

### 10.2 테스트 결과

| 테스트 | 결과 |
|---|---|
| 프로필 없음 → application.yml 값만 | 통과 |
| local 프로필 → 줄인 값, 안 적은 값은 기본값 유지 | 통과 |
| `payment-expiry` 누락 → 앱 시작 실패, 메시지에 `paymentExpiry` | 통과 |
| 기존 contextLoads | 통과 |

### 10.3 local 값을 바꾸면 (직접 해 보기 3번)

`application-local.yml`의 `payment-expiry`를 `3m` → `2m`으로 바꾸고 `SellementPropertiesTest` 실행:

```
expected: 3M
 but was: 2M
	at ...SellementPropertiesTest$Local...(SellementPropertiesTest.java:64)
3 tests completed, 1 failed
```

| 테스트 | 결과 | 이유 |
|---|---|---|
| `Local` | 실패 | local 파일 값(2m)이 바탕값을 덮어썼다 |
| `Base` | 통과 | `application.yml`은 그대로 30m |

> 서버 실행(`SellementApiApplication` ▶)으로는 오류가 안 난다. 2분도 정상 값이라서다. 값 검사는 테스트(`src/test`의 ▶)가 한다.

---

## 11. 퀴즈

1. `application.yml`에 `payment-expiry: 30m`, `application-local.yml`에 `3m`이 있다. local로 실행하면 몇 분인가? 아무 프로필도 지정하지 않고 실행하면?
2. `application-local.yml`에 `max-login-failures`를 적지 않았다. local에서 값은 얼마인가?
3. 나중에 서버에서 yml을 안 고치고 만료 시간을 1시간으로 바꾸려면?
4. `payment-expiry: 30`이라고 단위 없이 쓰면 어떻게 될까?
5. `LocalDateTime.now()` 대신 `Clock`을 주입받는 이유 두 가지는?

### 11.1 퀴즈 해설 (2026-12-09)

| # | 정답 | 설명 |
|---|---|---|
| 1 | **둘 다 3분** | 프로필을 안 정하면 `local`로 켜진다 (`spring.profiles.default: local`) |
| 2 | **5** | local 파일에 없는 값은 `application.yml` 값이 그대로 남는다. 프로필 파일은 "바꿀 것만" 적는다 |
| 3 | **환경 변수로 덮어쓴다** | `SELLEMENT_ORDER_PAYMENTEXPIRY=1h`. 밖에서 주는 값이 yml보다 세다 (3절) |
| 4 | **오류 없음, 30밀리초** | 단위가 없으면 밀리초. 서버는 뜨지만 주문이 바로 만료된다. 오류보다 위험한 조용한 버그라서 단위를 꼭 쓴다 |
| 5 | **테스트, 시간대** | ① 테스트: 시계를 고정해 "7일 뒤"를 바로 확인 ② 시간대: 서버 시간대와 상관없이 한국 날짜로 계산. 시간대는 한 곳(`ClockConfig`)에서만 정한다 |

> 핵심: `application.yml`(바탕) → local 파일 → 환경 변수 순서로 위에 덮어쓴다.

## 12. 직접 해 보기

1. IntelliJ에서 실행 중인 서버를 멈추고 다시 실행해서 로그에 `default profile: "local"`이 나오는지 본다.
2. Run Configuration → Active profiles에 `none`을 넣고 실행한다. 그런 이름의 yml은 없으니 local이 꺼진다. 로그의 `profile` 문구가 어떻게 바뀌는지 본다 (`default profile: "local"` → `profile is active: "none"`). 확인 후 지운다.
3. **직접 수정:** `application-local.yml`의 `payment-expiry`를 `2m`으로 바꾸고 `SellementPropertiesTest`를 실행한다. 어떤 테스트가 왜 실패하는지 본 뒤 `3m`으로 되돌린다.
4. **직접 수정:** `application.yml`에서 `rounding-mode` 줄을 지우고 서버를 실행한다. 오류 메시지를 읽고 되돌린다.

---

## 헷갈렸던 것 (직접 작성)

-

## 면접 질문

- Q. `@Value`와 `@ConfigurationProperties`의 차이는? 언제 무엇을 쓰나?
- Q. 프로필을 어떻게 나눴나? 운영 비밀 값은 어떻게 주입하나?
- Q. 설정값 우선순위는? 환경 변수가 yml보다 센 이유는?
- Q. 시간에 의존하는 로직을 어떻게 테스트하나?
