# 04. 공통 에러 응답

| 항목 | 내용 |
|---|---|
| 이슈 | #7 공통 에러 응답 |
| 기준 문서 | 05-api.md 1.3절(목록)·1.4절(에러)·4절(에러 코드), 06-architecture.md 2.6절 |
| 요구사항 | NFR-08 에러 응답 통일·입력값 검증 / NFR-12 요청 추적 ID / NFR-16 목록 페이징 |
| 작성 | 설명은 Claude, "헷갈렸던 것"은 직접 |

## 한 줄 요약

업무 규칙을 어기면 `throw new BusinessException(ErrorCode.XXX)` 한 줄로 끝낸다. 어디서 던지든 `GlobalExceptionHandler` 한 곳이 받아서, 모든 API가 같은 모양(ProblemDetail + `code`)으로 에러를 응답한다.

---

## 1. 한눈에 보기

```
업무 코드 (M3~)          throw new BusinessException(ErrorCode.OUT_OF_STOCK)
      ↓
DispatcherServlet        예외를 받아 처리기를 찾는다
      ↓
GlobalExceptionHandler   ErrorCode → 상태 409, code "OUT_OF_STOCK", detail "재고가 부족합니다."
      ↓
응답                     409 application/problem+json
```

| 파일 (`api/src/main/java/com/sellement/common/`) | 역할 | 원리 (기술 문서) |
|---|---|---|
| `error/ErrorCode.java` | 에러 종류 29개. 상수마다 HTTP 상태와 기본 메시지 (05 4절과 1:1) | [Java enum](tech/java-enum.md) |
| `error/BusinessException.java` | 업무 규칙 위반 예외. `ErrorCode`를 들고 다닌다 | [Java 예외](tech/java-exception.md) |
| `error/GlobalExceptionHandler.java` | 모든 예외를 받아 ProblemDetail로 바꾼다 | [Spring MVC 흐름](tech/spring-mvc-flow.md), [빈과 DI](tech/spring-bean-di.md) |
| `web/PageResponse.java` | 목록 응답 틀 (에러는 아니지만 #7에서 함께 만듦) | [제네릭과 record](tech/java-generics-record.md) |
| `error/ErrorPreviewController.java`, `web/PagePreviewController.java` | 수동 확인용 주소 (local 전용) | [테스트의 종류](tech/testing.md) |

---

## 2. 응답 모양

| 경우 | 상태 | 응답 |
|---|---|---|
| 업무 규칙 위반 | `ErrorCode`의 상태 | `{"title":"Conflict","status":409,"detail":"재고가 부족합니다.","instance":"/api/…","code":"OUT_OF_STOCK"}` |
| 입력값 검증 실패 | 400 | 위 모양 + `"code":"VALIDATION_FAILED"`, `"errors":[{"field":"quantity","message":"1 이상이어야 합니다"}]` |
| 예상하지 못한 오류 | 500 | 위 모양 + `"code":"INTERNAL_ERROR"`, detail은 정해진 문구 (원인은 로그에만) |
| 목록 (성공) | 200 | `{"content":[…],"page":0,"size":20,"totalElements":135,"totalPages":7}` |

- `traceId`는 `TraceIdFilter`가 MDC에 넣은 값이다. 모든 에러 응답에 붙는다 ([05 문서](05-trace-logging.md)).
- `type`은 넣지 않는다. 없으면 RFC 9457에서 `about:blank`로 본다.

---

## 3. 코드 한 줄씩

### ErrorCode

```java
public enum ErrorCode {
    OUT_OF_STOCK(HttpStatus.CONFLICT, "재고가 부족합니다."),   // 상수 = 객체 하나. 괄호 안 값은 아래 생성자로
    ...;
    private final HttpStatus status;
    private final String message;
    ErrorCode(HttpStatus status, String message) { ... }      // 상수를 만들 때 한 번 불린다
    public HttpStatus getStatus() { ... }
    public String getMessage() { ... }
}
```

### BusinessException

```java
public class BusinessException extends RuntimeException {    // unchecked → throws 불필요, 트랜잭션 롤백
    private final ErrorCode errorCode;
    public BusinessException(ErrorCode errorCode) {            // 메시지를 안 주면 ErrorCode의 기본 메시지
        this(errorCode, errorCode.getMessage());
    }
    public BusinessException(ErrorCode errorCode, String message) {   // 상황별 메시지 ("취소 가능한 수량(1개)을…")
        super(message);
        this.errorCode = errorCode;
    }
}
```

### GlobalExceptionHandler

```java
@RestControllerAdvice                                         // 모든 컨트롤러에 공통 적용. 반환값은 JSON
public class GlobalExceptionHandler extends ResponseEntityExceptionHandler {   // 스프링 표준 예외 처리를 물려받는다

    @ExceptionHandler(BusinessException.class)                // ① 업무 규칙 위반
    public ProblemDetail handleBusiness(BusinessException e, HttpServletRequest request) {
        return createProblem(e.getErrorCode(), e.getMessage(), request.getRequestURI());
    }

    @ExceptionHandler(Exception.class)                        // ② 나머지 전부 (최후의 안전망)
    public ProblemDetail handleUnexpected(Exception e, HttpServletRequest request) {
        log.error("예상하지 못한 오류: {} {}", request.getMethod(), request.getRequestURI(), e);   // 원인은 로그에
        return createProblem(INTERNAL_ERROR, INTERNAL_ERROR.getMessage(), request.getRequestURI()); // 응답은 정해진 문구
    }

    @Override                                                 // ③ 검증 실패: 부모의 처리를 고쳐 쓴다
    protected ResponseEntity<Object> handleMethodArgumentNotValid(MethodArgumentNotValidException ex, ...) {
        List<FieldErrorResponse> errors = ex.getBindingResult().getFieldErrors().stream()
                .map(fieldError -> new FieldErrorResponse(fieldError.getField(), messageOf(fieldError)))
                .toList();                                    // 틀린 칸마다 {field, message}
        ProblemDetail problem = createProblem(VALIDATION_FAILED, VALIDATION_FAILED.getMessage(), pathOf(request));
        problem.setProperty("errors", errors);
        return handleExceptionInternal(ex, problem, headers, VALIDATION_FAILED.getStatus(), request);
    }

    private ProblemDetail createProblem(ErrorCode errorCode, String detail, String path) {   // 공통 모양
        ProblemDetail problem = ProblemDetail.forStatusAndDetail(errorCode.getStatus(), detail);
        problem.setInstance(URI.create(path));                // 요청 경로 (스프링이 채우지 않는다)
        problem.setProperty("code", errorCode.name());
        String traceId = MDC.get(TraceIdFilter.TRACE_ID_KEY); // 필터가 요청 시작 때 넣은 값 (05 문서)
        if (traceId != null) problem.setProperty("traceId", traceId);
        return problem;
    }

    private String messageOf(FieldError fieldError) {         // 글자→숫자 변환 실패면 우리 문구
        return fieldError.isBindingFailure() ? "올바른 형식이 아닙니다." : fieldError.getDefaultMessage();
    }
}
```

**어느 처리기가 받나:** 예외 타입이 가장 가까운 처리기.

| 던진 예외 | 받는 곳 | 응답 |
|---|---|---|
| `BusinessException` | ① `handleBusiness` | `ErrorCode`의 상태 |
| 검증 실패 (`MethodArgumentNotValidException`) | ③ (부모가 받아 우리 재정의로) | 400 + `errors` |
| 없는 주소 등 스프링 표준 예외 | 부모 `ResponseEntityExceptionHandler` | 404 등 (`code` 없음) |
| 그 밖의 모든 예외 (버그) | ② `handleUnexpected` | 500 |

### PageResponse

```java
public record PageResponse<T>(List<T> content, int page, int size, long totalElements, int totalPages) {
    public static <T> PageResponse<T> from(Page<T> page) { ... }                        // Page → 우리 모양
    public static <E, T> PageResponse<T> from(Page<E> page, Function<E, T> mapper) {    // 칸마다 E → T로 바꿔서
        return from(page.map(mapper));
    }
}
// 쓰는 모습 (M3): PageResponse.from(orderRepository.findAll(pageable), OrderSummaryResponse::from)
```

- Spring의 `Page`를 그대로 응답하지 않는다. 내부 구조(pageable, sort …)가 다 나가서 응답 모양이 라이브러리에 묶이기 때문이다.
- `application.yml`: `spring.data.web.pageable.default-page-size: 20`, `max-page-size: 100` (05 1.3절).

---

## 4. 직접 확인하기

**실행:** Gradle 창 → bootRun (01 문서 9.7) → 로그의 `Using generated security password` 값으로 `user` 로그인 (01 문서 9.8) → 브라우저에서 아래 주소 호출

| 주소 (`http://localhost:8081` 뒤) | 기대 결과 |
|---|---|
| `/api/dev/errors/OUT_OF_STOCK` | 409, `code: OUT_OF_STOCK` |
| `/api/dev/errors/PG_UNAVAILABLE` | 502 |
| `/api/dev/errors/validation?name=&quantity=0` | 400, `errors` 2개 (`공백일 수 없습니다`, `1 이상이어야 합니다`) |
| `/api/dev/errors/validation?name=사과&quantity=abc` | 400, `올바른 형식이 아닙니다.` |
| `/api/dev/errors/validation?name=사과&quantity=3` | 200, `{"name":"사과","quantity":3}` |
| `/api/dev/errors/unexpected` | 500, 정해진 문구. 로그에만 `IllegalStateException` |
| `/api/dev/page?page=0&size=3` | 상품 1~3, `totalElements: 10`, `totalPages: 4` |
| `/api/dev/page?size=500` | `size: 100` (최대값) |

**디버거로 흐름 보기:** `ErrorPreviewController.throwError`와 `GlobalExceptionHandler.handleBusiness`에 중단점 → bootRun 우클릭 Debug → 호출 → Frames 창에서 `DispatcherServlet` → `ExceptionHandlerExceptionResolver` → `handleBusiness` 순서를 본다.

**자동화 테스트:** `BusinessExceptionTest` (스프링 없이, `ErrorCode`·`BusinessException` 동작)

---

## 5. 구현하면서 찾은 것

| 처음 생각 | 실제 | 처리 |
|---|---|---|
| 처리기 없이 던지면? | Tomcat → `/error`(Boot `BasicErrorController`) → 500, `code`·메시지 없음 | `GlobalExceptionHandler`를 만든 이유 |
| `instance`는 스프링이 채운다 | 스프링 7.1은 채우지 않는다 (소스 확인) | `createProblem`에서 직접 넣음 |
| 응답에 `"type": "about:blank"`가 나온다 | null인 필드는 응답에서 빠진다 | 05 문서 예시에서 `type` 삭제 |
| 검증 실패 메시지는 다 한국어 | 변환 실패(`abc`)는 `Failed to convert … java.lang.Integer` (내부 타입 노출) | `isBindingFailure()`면 우리 문구 |

남은 것: 스프링 표준 예외(404, 405 등)에는 `code`가 없다. M3 보안 설정 때 권한 예외가 500으로 빠지지 않는지 확인한다.

---

## 6. 기억할 것

1. **업무 코드는 던지기만, 응답 모양은 처리기 한 곳이 정한다.** 새 규칙은 `ErrorCode`에 한 줄 추가.
2. **처리기는 예외 타입이 가장 가까운 것이 받는다.** `Exception` 처리기는 최후의 안전망.
3. **예상하지 못한 오류의 원인은 로그에만, 응답에는 정해진 문구만.** 둘을 잇는 것이 `traceId` ([05 문서](05-trace-logging.md)).

---

## 헷갈렸던 것 (직접 작성)

-
