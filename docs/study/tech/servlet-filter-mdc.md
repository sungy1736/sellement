# 서블릿 필터와 MDC

| 항목 | 내용 |
|---|---|
| 처음 쓴 곳 | #8 `TraceIdFilter` |
| 앞으로 쓸 곳 | Spring Security 필터들(M3), 배치·스케줄러의 로그 추적 |
| 함께 볼 문서 | [Spring MVC 흐름](spring-mvc-flow.md), [빈과 DI](spring-bean-di.md) |

## 한 줄 요약

**필터**는 컨트롤러보다 먼저, 모든 요청이 줄지어 지나가는 관문이다. **MDC**는 지금 스레드에 붙여 두는 메모장이라서, 필터에서 적어 두면 같은 요청을 처리하는 어디서든(로그 포함) 꺼내 쓸 수 있다.

---

## 1. 필터의 3층 구조 (Java → 스프링)

| 층 | 만든 곳 | 하는 일 |
|---|---|---|
| `jakarta.servlet.Filter` | 서블릿 표준 (Tomcat이 아는 규칙) | "필터는 `doFilter(request, response, chain)`을 가진다"는 약속 (인터페이스) |
| `OncePerRequestFilter` | 스프링 | `Filter`를 구현해 둔 추상 클래스. `doFilter`에서 "이 요청에서 이미 실행했나?"를 확인하고, 처음일 때만 `doFilterInternal`을 부른다 |
| `TraceIdFilter` | 우리 | `doFilterInternal`만 채운다 |

공통 처리는 부모가 하고, 바뀌는 부분만 자식이 채우는 방식을 **템플릿 메서드 패턴**이라고 한다. 부모의 `abstract` 메서드를 구현하지 않으면 컴파일 오류가 나서 빠뜨릴 수 없다.

**왜 "한 번만"이 필요한가:** 서블릿은 같은 요청을 안에서 한 번 더 보낼 수 있다 (forward, 에러 페이지 `/error`). 그때 필터가 다시 돌면 ID가 새로 만들어져 로그가 둘로 갈린다.

---

## 2. 필터 체인: `chain.doFilter`의 위와 아래

```
요청 → [필터 A] → [필터 B] → DispatcherServlet → 컨트롤러
         │
         ├ chain.doFilter 위: 들어갈 때 할 일 (ID 만들기)
         ├ chain.doFilter    : 뒤쪽 전체가 여기서 실행되고 돌아온다
         └ chain.doFilter 아래: 나올 때 할 일 (ID 지우기)
```

- `chain.doFilter`를 부르지 않으면 요청은 거기서 끝난다. Security가 401을 돌려줄 때 쓰는 방법이다.
- 함수 호출이 쌓였다가 풀리는 것과 같아서, 먼저 들어간 필터가 가장 늦게 나온다.

---

## 3. Boot가 필터를 끼우는 방법 (자동 설정)

| 단계 | 하는 일 |
|---|---|
| 1 | `@Component`로 `TraceIdFilter`가 빈이 된다 |
| 2 | Boot가 내장 Tomcat을 띄울 때 `Filter` 타입 빈을 모두 찾아 Tomcat에 등록한다 (`ServletContextInitializerBeans`) |
| 3 | 순서는 `@Order` 값이 작은 것부터. 값이 없으면 가장 뒤 |

| 필터 | 순서 값 | 비고 |
|---|---|---|
| 문자 인코딩 (Boot) | `HIGHEST_PRECEDENCE` (가장 작음) | 요청 글자를 UTF-8로 읽는다 |
| **TraceIdFilter** | `HIGHEST_PRECEDENCE + 1` | 우리 |
| Spring Security | -100 (`spring.security.filter.order`) | 로그인 검사. 여기서 401로 끝날 수 있다 |

URL을 골라 걸거나 순서를 코드로 정하고 싶으면 `FilterRegistrationBean`으로 등록한다. 지금은 모든 요청에 거니 `@Component` + `@Order`로 충분하다.

---

## 4. MDC: 스레드에 붙는 메모장

**MDC(Mapped Diagnostic Context)** 는 SLF4J가 주는 `Map<String, String>`인데, **스레드마다 따로** 있다. 속은 Java의 `ThreadLocal`이다.

```java
MDC.put("traceId", "a1b2c3d4e5f6");   // 지금 스레드의 지도에 적는다
MDC.get("traceId");                   // 같은 스레드라면 어느 클래스에서든 꺼낸다
MDC.remove("traceId");                // 지운다
```

| 특징 | 그래서 |
|---|---|
| Tomcat은 요청 하나를 스레드 하나가 끝까지 처리한다 | 필터에서 넣으면 컨트롤러·에러 처리기·로그 어디서든 같은 값 |
| 스레드마다 따로 있다 | 동시에 들어온 요청끼리 ID가 섞이지 않는다 |
| Tomcat은 스레드를 **재사용**한다 (스레드 풀) | 안 지우면 다음 요청에 이전 ID가 남는다 → `finally`에서 지운다 |
| **다른 스레드로 넘어가면 따라가지 않는다** | `@Async`, `CompletableFuture`, 스케줄러에서는 비어 있다. 필요해지면 그때 값을 넘기는 방법을 쓴다 |

**로그가 MDC를 읽는 법:** Logback 형식의 `%X{traceId}`가 로그를 찍는 순간 MDC에서 값을 꺼낸다. Boot는 `logging.pattern.correlation` 값을 기본 형식의 정해진 자리(`${LOG_CORRELATION_PATTERN}`)에 넣는다.

---

## 5. 기억할 것

1. **필터 = 컨트롤러 앞의 관문, 순서가 중요하다.** `chain.doFilter` 위는 들어갈 때, 아래는 나올 때 할 일이다.
2. **MDC = 스레드 메모장.** 같은 스레드 안에서만 보이고, 스레드 풀 때문에 꼭 지운다.
