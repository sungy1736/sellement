# Spring 빈(Bean)과 DI: 스프링이 객체를 만들고 이어 주는 방식

| 항목 | 내용 |
|---|---|
| 처음 쓴 곳 | #7 `ErrorPreviewController`, `GlobalExceptionHandler` (그 전에도 `ClockConfig`) |
| 앞으로 쓸 곳 | 모든 서비스·리포지토리·Facade |

## 한 줄 요약

**빈** = 스프링이 직접 만들고 들고 있는 객체. 서버가 켜질 때 스프링이 `@Component` 계열이 붙은 클래스를 찾아(컴포넌트 스캔) 객체를 하나씩 만들고, 필요한 곳에 넣어 준다(**DI**, 의존성 주입). 우리는 `new`를 쓰지 않는다.

---

## 1. 우리가 `new`를 안 했는데 왜 동작하나

`ErrorPreviewController`도 `GlobalExceptionHandler`도 어디에서도 `new` 하지 않았다. 그런데 요청이 오면 실행된다. 스프링이 서버 시작 때 만들어 두었기 때문이다.

```
서버 시작 (SellementApiApplication.main)
  ① 컴포넌트 스캔: com.sellement 패키지 아래 모든 클래스를 훑는다
        (@SpringBootApplication이 붙은 클래스의 패키지부터 아래로. 01 문서 6절)
  ② 이런 어노테이션이 붙은 클래스를 찾는다
        @Component, @Service, @Repository, @Controller, @RestController,
        @Configuration, @ControllerAdvice, @RestControllerAdvice ...
  ③ 조건 확인: @Profile("local")이면 local 프로필일 때만
  ④ 객체를 하나 만들어 "스프링 컨테이너(ApplicationContext)"에 보관 = 빈
  ⑤ 다른 빈이 필요로 하면 넣어 준다 (DI)
```

- `@RestController`, `@RestControllerAdvice`를 열어 보면(Ctrl+클릭) 안에 `@Component`가 붙어 있다. 그래서 스캔 대상이다 (메타 어노테이션).
- 빈은 기본으로 **하나만** 만든다 (싱글턴). 요청이 100번 와도 `ErrorPreviewController` 객체는 하나다. 그래서 컨트롤러·서비스에는 요청마다 바뀌는 값을 필드에 두지 않는다.

## 2. 빈을 만드는 두 가지 방법

| 방법 | 예 | 언제 |
|---|---|---|
| 클래스에 `@Component` 계열 | `@RestControllerAdvice class GlobalExceptionHandler` | 우리가 만든 클래스 |
| `@Configuration` 안의 `@Bean` 메서드 | `ClockConfig.clock()` → `Clock` 빈 | 남이 만든 클래스(JDK의 `Clock`)를 빈으로 등록할 때 |

## 3. DI: 필요한 빈을 넣어 주기

```java
// M3에서 쓸 모습 (미리 보기)
@Service
public class OrderService {
    private final Clock clock;                 // 필요한 것을 필드로 선언하고

    public OrderService(Clock clock) {         // 생성자 매개변수로 받으면
        this.clock = clock;                    // 스프링이 Clock 빈을 찾아 넣어 준다 (생성자 주입)
    }
}
```

| 장점 | 설명 |
|---|---|
| 바꿔 끼우기 | 테스트에서 고정된 `Clock`을 넣을 수 있다 (06 문서 2.6 "시간") |
| 결합 줄이기 | `OrderService`는 `Clock`을 어떻게 만드는지 모른다 |
| 하나만 | 같은 빈을 여러 곳이 나눠 쓴다 |

- 생성자가 하나면 `@Autowired`를 안 붙여도 된다. Lombok `@RequiredArgsConstructor`로 생성자를 자동으로 만들기도 한다.

## 4. Boot 자동 설정도 결국 빈을 만드는 것

| 빈 | 누가 만들었나 |
|---|---|
| `GlobalExceptionHandler`, `ErrorPreviewController` | 우리 (컴포넌트 스캔) |
| `Clock` | 우리 (`ClockConfig`의 `@Bean`) |
| `DataSource`, `Flyway`, `entityManagerFactory` | Boot 자동 설정 (01 문서 9.7의 오류에 나온 그 이름들) |
| `BasicErrorController` (`/error`) | Boot 자동 설정. 1단계의 500 응답을 만든 빈 |
| 임시 계정 `user` | Boot 자동 설정 (Security). 우리가 계정 설정을 만들면 만들지 않는다 |

자동 설정의 빈은 대부분 **"같은 종류의 빈이 없을 때만"**(`@ConditionalOnMissingBean`) 만들어진다. 우리가 직접 만들면 Boot는 물러난다.

**실제 예: 임시 로그인 계정** (자세히: 01 문서 9.8)

```java
@ConditionalOnMissingBean({ AuthenticationManager.class, AuthenticationProvider.class, UserDetailsService.class, ... })
public final class UserDetailsServiceAutoConfiguration {
    @Bean InMemoryUserDetailsManager inMemoryUserDetailsManager(...) { ... }   // user / 무작위 비밀번호
}
```

지금은 우리가 로그인 관련 빈을 하나도 만들지 않아서 이 자동 설정이 동작한다. M3에서 `UserDetailsService` 빈을 만들면 조건이 거짓이 되어 이 클래스 전체가 꺼진다.

## 기억할 것

1. **빈 = 스프링이 만들고 보관하는 객체(기본 하나).** `@Component` 계열 어노테이션이 붙은 클래스를 서버 시작 때 찾아서 만든다.
2. **DI = 필요한 빈을 생성자로 받으면 스프링이 넣어 준다.** 우리는 `new`를 하지 않는다.

## 눈으로 확인

- `@RestControllerAdvice`에 커서를 두고 Ctrl+클릭(또는 Ctrl+B) → 정의 안에 `@ControllerAdvice`, 다시 들어가면 `@Component`가 보인다.
- 서버 실행 중 IntelliJ 왼쪽 아래 **Services** 창 또는 Run 창 옆 **Actuator → Beans** 탭에서 빈 목록을 볼 수 있다 (IntelliJ 버전에 따라 위치가 다르다).
- 실험: `ErrorPreviewController`의 `@Profile("local")`을 `@Profile("other")`로 바꾸고 bootRun → 같은 주소가 404가 된다 (빈이 안 만들어짐). 확인 후 되돌린다.
