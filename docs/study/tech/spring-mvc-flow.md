# Spring MVC: 요청이 컨트롤러까지 가는 길, 예외가 돌아오는 길

| 항목 | 내용 |
|---|---|
| 처음 쓴 곳 | #7 `ErrorPreviewController`, `GlobalExceptionHandler` |
| 앞으로 쓸 곳 | 모든 API, 보안 필터(M3) |
| 함께 볼 문서 | 필터를 직접 만든 이야기: [서블릿 필터와 MDC](servlet-filter-mdc.md) (#8) |

## 한 줄 요약

모든 HTTP 요청은 **필터들 → DispatcherServlet** 순서로 들어온다. DispatcherServlet이 주소에 맞는 컨트롤러 메서드를 찾아 실행하고, 예외가 나면 **HandlerExceptionResolver**들에게 차례로 물어본다. 그중 하나가 `@RestControllerAdvice`의 `@ExceptionHandler`를 찾아 실행한다. 아무도 처리하지 못하면 Boot의 `/error`가 500을 응답한다.

---

## 1. 큰 그림

```
브라우저/curl
   │  GET /api/dev/errors/OUT_OF_STOCK
   ▼
Tomcat (웹 서버, 8081 포트)
   │
   ▼
필터 체인 (Filter)                      ← 컨트롤러보다 먼저. 서블릿 영역
   ├ TraceIdFilter                    ← 요청마다 추적 ID (Security보다 먼저, #8)
   └ Spring Security 필터들            ← 로그인 안 했으면 여기서 401/로그인 화면으로 끝난다
   │
   ▼
DispatcherServlet  ──────────────────── 스프링 MVC의 입구. 모든 요청이 여기 하나로 들어온다
   │ ① HandlerMapping: "이 주소는 누가 처리하나?"
   │      → @GetMapping("/api/dev/errors/{code}") 이 붙은 ErrorPreviewController.throwError
   │ ② HandlerAdapter: 메서드를 실제로 부른다
   │      → {code} 글자를 ErrorCode로 변환(@PathVariable) 해서 넣는다
   │ ③ 컨트롤러 실행
   │      → throw new BusinessException(...)
   │
   │ ④ 예외 발생! processHandlerException
   │      HandlerExceptionResolver들에게 차례로 묻는다
   │      ├ ExceptionHandlerExceptionResolver  ← @ExceptionHandler를 찾는다 (우리 GlobalExceptionHandler)
   │      ├ ResponseStatusExceptionResolver    ← 예외에 @ResponseStatus가 붙어 있으면
   │      └ DefaultHandlerExceptionResolver    ← 스프링 표준 예외(405, 415 등)
   │
   │ ⑤ 반환값(ProblemDetail)을 HttpMessageConverter(Jackson)가 JSON으로 바꿔 응답
   ▼
응답 409 application/problem+json
```

## 2. 1단계에서 본 500은 어디서 왔나

`GlobalExceptionHandler`가 없을 때는 ④에서 아무 Resolver도 `BusinessException`을 처리하지 못했다.

```
④ 처리자 없음 → 예외가 DispatcherServlet 밖으로 던져짐
   → Tomcat이 받아서 "에러 페이지"로 다시 요청: /error 로 forward
   → Boot 자동 설정이 만들어 둔 BasicErrorController가 /error를 처리
   → 브라우저면 Whitelabel HTML, curl이면 {"timestamp","status":500,"error",...} JSON
```

| | 처리기 없을 때 (1단계) | 처리기 있을 때 (2단계) |
|---|---|---|
| 처리하는 곳 | Tomcat → `/error` → `BasicErrorController` (Boot) | DispatcherServlet 안에서 `GlobalExceptionHandler` |
| 상태 | 500 (무슨 예외인지 모름) | `ErrorCode`의 상태 (409) |
| 내용 | timestamp, error, path | ProblemDetail + `code` |
| 로그 | 스택 트레이스 (ERROR) | 우리가 정한 대로 |

## 3. `@RestControllerAdvice` + `@ExceptionHandler`

```java
@RestControllerAdvice                                  // "모든 컨트롤러에 공통으로 적용할 조언(advice)"
public class GlobalExceptionHandler {                  //  = @ControllerAdvice + @ResponseBody

    @ExceptionHandler(BusinessException.class)         // 이 타입(과 하위 타입) 예외를 내가 처리한다
    public ProblemDetail handleBusiness(BusinessException e) {   // 매개변수로 그 예외를 받는다
        ...
        return problem;                                // 반환값이 그대로 응답 본문(JSON)이 된다
    }
}
```

### 원리: Resolver가 처리기를 찾는 방법

1. 서버가 시작될 때 `ExceptionHandlerExceptionResolver`가 `@ControllerAdvice`가 붙은 **빈**을 모두 찾아, 안의 `@ExceptionHandler` 메서드 목록을 만들어 둔다 ([빈과 DI](spring-bean-di.md)).
2. 예외가 나면 먼저 **그 컨트롤러 클래스 안**의 `@ExceptionHandler`를 찾고, 없으면 advice들을 본다.
3. 여러 개가 맞으면 **예외 타입이 가장 가까운** 것을 고른다 (`ExceptionDepthComparator`: 상속 계층에서 몇 단계 위인지 센다).

| 던진 예외 | 후보 | 고른 것 |
|---|---|---|
| `BusinessException` | `handleBusiness`(0단계), `handleUnexpected`(`Exception`, 2단계) | `handleBusiness` |
| `IllegalStateException` | `handleUnexpected`만 | `handleUnexpected` → 500 |
| `NoResourceFoundException` (없는 주소) | 부모 `ResponseEntityExceptionHandler`의 처리기, `handleUnexpected` | 부모 쪽 (더 가까움) → 404 |

## 4. 반환값 `ProblemDetail`

```java
ProblemDetail problem = ProblemDetail.forStatusAndDetail(HttpStatus.CONFLICT, "재고가 부족합니다.");
// status = 409, detail = 메시지. 나머지 필드는 null
problem.setProperty("code", "OUT_OF_STOCK");
// RFC 9457에 없는 필드는 properties(Map)에 넣는다 → JSON 최상위에 펼쳐져 나간다
```

### 원리: `forStatusAndDetail` 소스 (spring-web 7.1.0)

```java
public static ProblemDetail forStatusAndDetail(HttpStatusCode status, @Nullable String detail) {
    Assert.notNull(status, "HttpStatusCode is required");   // status가 null이면 바로 오류
    ProblemDetail problemDetail = forStatus(status.value()); // → new ProblemDetail(409): 생성자는 status만 채운다
    problemDetail.setDetail(detail);
    return problemDetail;
}
```

- 생성자가 `protected`라 밖에서 `new`를 못 한다. 대신 이름 있는 static 메서드(정적 팩토리 메서드)로 만든다. `forStatus`, `forStatusAndDetail`처럼 이름만 보고 무엇을 채우는지 알 수 있다.
- `title`은 필드가 비어 있으면 **꺼낼 때 계산**한다: `getTitle()` → `HttpStatus.resolve(409).getReasonPhrase()` → `"Conflict"`.
- `setProperty`는 Map이 없으면 그때 만들고 넣는다.
- JSON 변환 때 스프링의 `ProblemDetailJacksonMixin`이 적용된다.
  - `@JsonAnyGetter`: properties Map을 한 단계 안이 아니라 **최상위로 펼친다** → `"code": "OUT_OF_STOCK"`
  - `@JsonInclude(NON_EMPTY)`: **null인 필드는 JSON에서 뺀다** → `type`을 안 넣으면 응답에 `type`이 없다

| 필드 | 누가 채우나 |
|---|---|
| `type` | 안 넣으면 null → **응답에서 빠진다.** RFC 9457에서 없으면 `about:blank`로 간주 |
| `title` | 비어 있으면 상태 코드의 표준 이름 (`Conflict`)을 계산해서 |
| `status` | 우리가 준 상태. **응답 HTTP 상태도 이 값이 된다** |
| `detail` | 우리가 준 메시지 |
| `instance` | **스프링이 채우지 않는다.** 우리가 `setInstance(요청 경로)`로 넣는다 (아래 정정) |
| `code` 등 | `setProperty`로 넣은 것 |

> **정정 (#7 3단계):** 처음에는 "`instance`가 비어 있으면 스프링이 요청 경로로 채운다"고 적었다. 실제 응답에 `instance`가 없어서 spring-webmvc·spring-web 7.1.0 소스를 찾아보니, 응답을 쓰는 쪽에 `setInstance`를 부르는 곳이 없었다. 지금 버전에서는 직접 넣어야 한다. 그래서 `GlobalExceptionHandler.createProblem`에서 요청 경로를 넣는다. **설명이나 블로그 글보다 지금 쓰는 버전의 소스와 실제 응답이 정답이다.**

- 응답의 Content-Type은 `application/problem+json`이다 (RFC 9457이 정한 타입). 프론트는 이 타입으로 에러 응답임을 알 수 있다.
- 객체 → JSON 변환은 Jackson이 한다 (Boot가 자동으로 등록한 `HttpMessageConverter`).

## 5. 입력값 검증(Bean Validation)이 일어나는 시점

```java
@GetMapping("/api/dev/errors/validation")
public SampleRequest validate(@Valid SampleRequest request) { ... }

public record SampleRequest(@NotBlank String name, @NotNull @Min(1) Integer quantity) { }
```

1장의 ② HandlerAdapter 단계를 확대하면 이렇다.

```
② HandlerAdapter가 메서드를 부르기 전에 매개변수를 하나씩 준비한다 (ArgumentResolver)
   ├ @PathVariable ErrorCode code     → 주소에서 꺼내 enum으로 변환
   ├ @RequestBody 객체               → 요청 본문 JSON을 Jackson이 객체로 (M3 API에서 주로 쓴다)
   └ 어노테이션 없는 객체(@ModelAttribute) → 쿼리 파라미터 ?name=&quantity=0 을 객체에 채운다 (데이터 바인딩)
        │
        └ @Valid가 붙어 있으면 → Validator(Hibernate Validator)가 @NotBlank, @Min 등을 검사
             ├ 통과 → 메서드 실행
             └ 실패 → MethodArgumentNotValidException을 던진다 → 메서드는 실행되지 않는다
                       → 1장 ④ 예외 흐름으로
```

| 어노테이션 | 검사 | 실패 메시지(한국어 기본) |
|---|---|---|
| `@NotBlank` | null, 빈 문자열, 공백만 있는 문자열이면 실패 | 공백일 수 없습니다 |
| `@NotNull` | null이면 실패 | 널이어서는 안됩니다 |
| `@Min(1)` | 1보다 작으면 실패. **null은 통과**(그래서 `@NotNull`과 함께 쓴다) | 1 이상이어야 합니다 |

- 이 어노테이션들은 `jakarta.validation`(표준 규격)이고, 실제 검사는 Hibernate Validator(구현체)가 한다. `spring-boot-starter-validation`이 넣어 준다.
- 메시지는 요청의 언어(`Accept-Language`)에 맞춰 나온다. 한국어 브라우저면 한국어.

### 검사보다 먼저 실패하는 경우: 변환(바인딩) 실패

`?quantity=abc`는 `@Min` 검사까지 가지도 못한다. 글자 `"abc"`를 `Integer`로 바꾸는 단계에서 실패한다.

| 실패 종류 | 예 | `FieldError.isBindingFailure()` | 기본 메시지 |
|---|---|---|---|
| 변환 실패 | `quantity=abc` | `true` | `Failed to convert value of type 'java.lang.String' to required type 'java.lang.Integer'…` (개발자용 영문, 내부 타입 노출) |
| 검사 실패 | `quantity=0` | `false` | `1 이상이어야 합니다` |

둘 다 같은 `MethodArgumentNotValidException`의 `FieldError`로 모인다. 변환 실패 메시지는 사용자에게 보여 줄 수 없어서, `isBindingFailure()`가 `true`면 `"올바른 형식이 아닙니다."`로 바꿔 응답한다.

## 6. `ResponseEntityExceptionHandler`: 스프링이 미리 만든 처리기

스프링 MVC에는 표준 예외가 여럿 있다: 지원하지 않는 HTTP 메서드(405), 지원하지 않는 Content-Type(415), 검증 실패(400) 등. `ResponseEntityExceptionHandler`는 이것들을 처리하는 `@ExceptionHandler`를 **이미 모두 갖춘 클래스**다.

```java
// 스프링 소스 (spring-webmvc 7.1.0, 요약)
public abstract class ResponseEntityExceptionHandler {

    @ExceptionHandler({ HttpRequestMethodNotSupportedException.class, ..., MethodArgumentNotValidException.class, ... })
    public final ResponseEntity<Object> handleException(Exception ex, WebRequest request) {
        if (ex instanceof MethodArgumentNotValidException subEx) {
            return handleMethodArgumentNotValid(subEx, ...);    // 예외 종류별 메서드로 나눠 보낸다
        }
        ...
    }

    protected ResponseEntity<Object> handleMethodArgumentNotValid(...) {   // protected = 자식이 고쳐 쓸 수 있다
        return handleExceptionInternal(ex, null, headers, status, request); // 기본: 400 ProblemDetail (errors 없음)
    }
}
```

우리는 상속(`extends`)하고, 검증 실패 메서드 하나만 **재정의(`@Override`)** 했다.

```java
public class GlobalExceptionHandler extends ResponseEntityExceptionHandler {
    @Override
    protected ResponseEntity<Object> handleMethodArgumentNotValid(...) {
        // 우리 모양으로 ProblemDetail을 만든다: code + errors
        return handleExceptionInternal(ex, problem, headers, status, request);  // 마무리는 부모 메서드에 맡긴다
    }
}
```

| 얻는 것 | 설명 |
|---|---|
| 표준 예외 전체를 ProblemDetail로 | 405, 415 등도 우리가 하나하나 쓰지 않아도 같은 형식으로 나간다 |
| 필요한 것만 고친다 | 검증 실패만 `errors`를 붙이도록 재정의 |
| 템플릿 메서드 패턴 | 큰 흐름(`handleException`)은 부모가 정하고, 단계(`handleMethodArgumentNotValid`)만 자식이 바꾼다 |

> 스프링 표준 예외(405 등)에는 아직 `code`가 붙지 않는다. 필요해지면 `handleExceptionInternal`을 재정의해 한 번에 붙인다.

## 기억할 것

1. **요청 흐름: 필터 → DispatcherServlet → (주소로 찾기) → 컨트롤러.** 보안처럼 컨트롤러보다 먼저 할 일은 필터에서 한다.
2. **예외 흐름: 컨트롤러 → DispatcherServlet → Resolver → `@ExceptionHandler`.** 아무도 못 받으면 Tomcat → `/error` → 500.

## 눈으로 확인 (디버거)

`ErrorPreviewController`의 `throw` 줄과 `GlobalExceptionHandler.handleBusiness` 첫 줄에 중단점을 걸고 bootRun을 Debug로 실행한 뒤 호출한다. 멈출 때마다 **Frames(호출 스택)** 창을 아래에서 위로 읽는다.

| 멈춘 곳 | Frames에서 찾을 것 |
|---|---|
| `throwError` | `ApplicationFilterChain.doFilter`(필터) … `FilterChainProxy`(Security) … `DispatcherServlet.doDispatch` … `InvocableHandlerMethod.invokeForRequest` → `throwError` |
| `handleBusiness` | `DispatcherServlet.processDispatchResult` → `processHandlerException` → `ExceptionHandlerExceptionResolver` … → `handleBusiness` |
