# 05. 요청 추적 ID와 로그

| 항목 | 내용 |
|---|---|
| 이슈 | #8 요청 추적 ID 필터와 로깅 |
| 기준 문서 | 06-architecture.md 9절(로깅·운영), 05-api.md 1.4절(에러 응답의 `traceId`) |
| 요구사항 | NFR-12 요청마다 추적 ID를 로그에 남긴다 / NFR-07 개인정보를 로그에 남기지 않는다 |
| 작성 | 설명은 Claude, "헷갈렸던 것"은 직접 |

## 한 줄 요약

요청이 들어오면 `TraceIdFilter`가 12자리 ID를 만들어 MDC에 넣는다. 그 요청에서 찍히는 **모든 로그 줄**, **응답 헤더 `X-Trace-Id`**, **에러 응답의 `traceId`**가 같은 값이라서, 사용자가 받은 ID 하나로 서버 로그를 바로 찾는다.

---

## 1. 한눈에 보기

```
요청 GET /api/dev/errors/unexpected
   │
   ▼
TraceIdFilter          ID "a1b2c3d4e5f6" 생성 → MDC.put("traceId", …), 응답 헤더 X-Trace-Id
   │
   ▼
Security 필터 → DispatcherServlet → 컨트롤러 → 예외 → GlobalExceptionHandler
   │                                              ├ log.error(...)  → 로그 줄에 [a1b2c3d4e5f6]
   │                                              └ 응답 본문       → "traceId":"a1b2c3d4e5f6"
   ▼
TraceIdFilter (finally) MDC.remove("traceId")  ← 스레드를 다음 요청에 깨끗하게 돌려준다
```

| 파일 | 역할 | 원리 (기술 문서) |
|---|---|---|
| `api/src/main/java/com/sellement/common/web/TraceIdFilter.java` | ID를 만들어 MDC와 응답 헤더에 넣고, 요청이 끝나면 지운다 | [서블릿 필터와 MDC](tech/servlet-filter-mdc.md) |
| `api/src/main/resources/application.yml` (`logging.pattern.correlation`) | 로그 한 줄마다 `[traceId]`를 붙인다 | [서블릿 필터와 MDC](tech/servlet-filter-mdc.md) 4절 |
| `api/src/main/java/com/sellement/common/error/GlobalExceptionHandler.java` | MDC에서 꺼내 에러 응답에 `traceId`로 넣는다 | [04 문서](04-error-response.md) 3절 |

---

## 2. 코드 한 줄씩

### TraceIdFilter

```java
@Component                                         // 빈으로 등록 → Boot가 필터 체인에 자동으로 끼운다
@Order(Ordered.HIGHEST_PRECEDENCE + 1)             // 문자 인코딩 필터 바로 다음. Security(-100)보다 먼저
public class TraceIdFilter extends OncePerRequestFilter {   // 요청 하나에 한 번만 실행되는 필터

    public static final String TRACE_ID_KEY = "traceId";        // MDC 키. 로그 형식·에러 처리기가 같은 키로 꺼낸다
    public static final String TRACE_ID_HEADER = "X-Trace-Id";  // 응답 헤더 이름
    private static final int TRACE_ID_LENGTH = 12;              // UUID 32자는 로그에서 읽기 길다

    @Override
    protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response, FilterChain filterChain)
            throws ServletException, IOException {
        String traceId = newTraceId();
        MDC.put(TRACE_ID_KEY, traceId);                // ① 들어갈 때: 이 스레드의 로그에 ID가 붙는다
        response.setHeader(TRACE_ID_HEADER, traceId);  // ② 응답 본문이 쓰이기 전에 헤더를 정해 둔다
        try {
            filterChain.doFilter(request, response);   // ③ 뒤쪽 전체(Security → 컨트롤러 → 에러 처리기) 실행
        } finally {
            MDC.remove(TRACE_ID_KEY);                  // ④ 나올 때: 예외가 나도 꼭 지운다
        }
    }

    private String newTraceId() {                      // "8f2c1a9e-4b7d-..." → "8f2c1a9e4b7d"
        return UUID.randomUUID().toString().replace("-", "").substring(0, TRACE_ID_LENGTH);
    }
}
```

| 줄 | 왜 | 없으면 |
|---|---|---|
| `@Order(... + 1)` | Security가 401로 막아도 그 전에 ID가 붙는다 | 순서가 정해지지 않아 401 응답에 ID가 빠질 수 있다 |
| ② 헤더를 먼저 | `doFilter` 뒤에는 응답이 이미 나가서(commit) 헤더를 바꿀 수 없다 | 헤더가 안 붙는 응답이 생긴다 |
| ④ `finally` | Tomcat은 스레드를 돌려 쓴다 | 다음 요청의 로그에 **이전 요청의 ID**가 찍힌다 |

### 로그 형식 (`application.yml`)

```yaml
logging:
  pattern:
    correlation: "[%X{traceId:-}] "   # %X{키} = MDC에서 꺼내기, :- 뒤는 값이 없을 때 (빈칸)
```

Boot 4.2의 기본 로그 형식에는 스레드 이름 뒤에 이 값이 들어갈 빈자리가 이미 있다. 그래서 형식 전체를 다시 쓰지 않고 이 한 줄만 넣었다.

```
2026-12-11T10:15:30.123+09:00 ERROR 1234 --- [sellement-api] [nio-8081-exec-3] [a1b2c3d4e5f6] c.s.common.error.GlobalExceptionHandler  : 예상하지 못한 오류: GET /api/dev/errors/unexpected
                                                                                ↑ 추적 ID
```

### 에러 처리기에서 꺼내기 (`GlobalExceptionHandler.createProblem`)

```java
String traceId = MDC.get(TraceIdFilter.TRACE_ID_KEY);   // 필터가 넣은 값. 키는 필터의 상수 하나만 쓴다
if (traceId != null) {                                  // 필터를 거치지 않은 단위 테스트에서는 없다
    problem.setProperty("traceId", traceId);
}
```

---

## 3. 값 흐름 따라가기

| 순서 | 어디서 | 값 |
|---|---|---|
| 1 | `TraceIdFilter.newTraceId()` | `a1b2c3d4e5f6` 생성 |
| 2 | `MDC.put` | 지금 스레드의 MDC 지도에 `traceId=a1b2c3d4e5f6` |
| 3 | `response.setHeader` | 응답 헤더 `X-Trace-Id: a1b2c3d4e5f6` |
| 4 | `GlobalExceptionHandler.handleUnexpected`의 `log.error` | Logback이 `%X{traceId}`로 MDC를 읽어 `[a1b2c3d4e5f6]` 출력 |
| 5 | `createProblem`의 `MDC.get` | 응답 본문 `"traceId":"a1b2c3d4e5f6"` |
| 6 | `finally`의 `MDC.remove` | 지도에서 지움. 스레드는 다음 요청을 받으러 간다 |

---

## 4. 눈으로 확인

**자동화 테스트:** `api/src/test/java/com/sellement/common/web/TraceIdFilterTest.java` ▶ → 4개 ✓ (DB 없이 돈다)

| 테스트 | 확인하는 것 |
|---|---|
| 요청 중에는 MDC에 추적 ID가 있고 응답 헤더와 같다 | ①②: 12자리 소문자 16진수, 헤더 값과 같음 |
| 요청이 끝나면 MDC에서 지운다 | ④ |
| 뒤에서 예외가 나도 MDC에서 지운다 | ④의 `finally` |
| 요청마다 다른 ID를 만든다 | UUID |

**서버로 확인:** Gradle 창 → bootRun ([01 문서](01-boot-project-setup.md) 9.7) → `user` 로그인 ([01 문서](01-boot-project-setup.md) 9.8)

| 확인 | 어디서 | 기대 |
|---|---|---|
| 서버 시작 로그 | Run 창 | 스레드 이름 뒤 `[]` (요청이 아니라 ID가 없다) |
| `/api/dev/errors/unexpected` 응답 | 브라우저 | 본문 `traceId` 12자리 |
| 같은 요청의 헤더 | F12 → Network → Response Headers | `X-Trace-Id`가 본문 `traceId`와 같다 |
| 같은 ID의 로그 | Run 창 `Ctrl+F`로 ID 검색 | `[ID] ... 예상하지 못한 오류: GET /api/dev/errors/unexpected` |
| 한 번 더 호출 | 브라우저 | 다른 ID |
| 로그인 전 401 | 시크릿 창에서 호출 → 로그인 창 취소 | 401 응답에도 `X-Trace-Id` (Security보다 먼저 돈다) |

**디버거:** `TraceIdFilter`의 `filterChain.doFilter` 줄과 `GlobalExceptionHandler.createProblem`에 중단점 → bootRun 우클릭 Debug → `/api/dev/errors/unexpected` 호출 → 두 곳의 Threads 창 스레드 이름이 같은지(`http-nio-8081-exec-N`) 본다. 같은 스레드라서 MDC 값이 이어진다.

---

## 5. 구현하면서 찾은 것

| 처음 생각 | 실제 | 처리 |
|---|---|---|
| 로그 형식(`logging.pattern.console`)을 통째로 다시 써야 한다 | Boot 4.2 `defaults.xml`의 기본 형식에 `${LOG_CORRELATION_PATTERN}` 자리가 있다 | `logging.pattern.correlation` 한 줄만 넣었다 |
| 업무 예외(409 등)로 로그와 응답을 맞춰 보면 된다 | `handleBusiness`는 로그를 남기지 않는다 (정상적인 업무 거절이라) | 로그 확인은 `/unexpected`(500)로 한다 |
| MDC 키 `"traceId"`를 에러 처리기와 필터가 각자 갖는다 | 한쪽만 바뀌면 조용히 빈 값이 된다 | 필터의 `TRACE_ID_KEY` 하나만 쓴다 |
| 배포용 JSON 로그도 #8에서 만든다 | 배포용 프로필이 아직 없다 | 배포용 프로필을 만들 때 넣는다 (06 9절) |

---

## 6. 기억할 것

1. **MDC는 "지금 스레드"에 붙는 메모장이다.** 넣었으면 `finally`에서 반드시 지운다. 스레드는 재사용된다.
2. **필터 순서가 곧 기능이다.** 추적 ID는 가장 먼저 붙여야 뒤에서 막힌 요청(401)에도 남는다.

---

## 헷갈렸던 것 (직접 작성)

-
