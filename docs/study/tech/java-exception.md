# Java 예외: 계층과 checked / unchecked

| 항목 | 내용 |
|---|---|
| 처음 쓴 곳 | #7 `BusinessException` |
| 앞으로 쓸 곳 | 엔티티 규칙 위반, 결제 실패, `@Transactional` 롤백 |

## 한 줄 요약

Java 예외는 `Throwable` 아래 계층으로 나뉜다. **`RuntimeException` 쪽(unchecked)은 `throws`를 적지 않아도 되고, 스프링 트랜잭션에서 기본으로 롤백된다.** 그래서 업무 예외 `BusinessException`은 `RuntimeException`을 상속한다.

---

## 1. 예외 계층

```
Throwable
├ Error                      JVM 문제 (OutOfMemoryError 등). 잡지 않는다
└ Exception                  ← checked: throws를 적거나 try-catch를 해야 컴파일된다
   ├ IOException             파일·네트워크
   ├ SQLException            JDBC
   └ RuntimeException        ← unchecked: 안 적어도 컴파일된다
      ├ IllegalArgumentException
      ├ NullPointerException
      ├ DataIntegrityViolationException   (스프링: DB 제약 위반)
      └ BusinessException                  (우리가 만든 것)
```

| 구분 | checked | unchecked |
|---|---|---|
| 부모 | `Exception` (RuntimeException 제외) | `RuntimeException` |
| 컴파일러 | 처리를 **강제**한다 (`throws` 또는 `try-catch`) | 강제하지 않는다 |
| 뜻 | "호출한 쪽이 대비할 수 있는 외부 문제" | "프로그램·업무 규칙상 진행할 수 없음" |
| 스프링 `@Transactional` 기본 동작 | **커밋**한다 | **롤백**한다 |

## 2. 왜 `BusinessException`은 unchecked인가

```java
// checked였다면: 거쳐 가는 모든 메서드에 throws가 붙는다
public void cancel(int qty) throws BusinessException { ... }          // 엔티티
public void cancelItem(...) throws BusinessException { ... }          // 서비스
public ResponseEntity<?> cancel(...) throws BusinessException { ... } // 컨트롤러
// 어차피 처리하는 곳은 GlobalExceptionHandler 한 곳뿐인데 중간 계층 모두가 알아야 한다
```

| 이유 | 설명 |
|---|---|
| 처리하는 곳이 한 곳 | 중간 계층은 잡을 일이 없다. `GlobalExceptionHandler`가 마지막에 받아 응답으로 바꾼다 (2단계) |
| 롤백 | 재고를 줄인 뒤 결제 금액이 안 맞아 예외를 던지면, 같은 트랜잭션의 재고 변경도 되돌아가야 한다. unchecked는 기본으로 롤백된다 |
| 스프링 관례 | 스프링도 DB 예외를 unchecked(`DataAccessException`)로 바꿔서 던진다 |

## 3. `BusinessException` 한 줄씩

```java
public class BusinessException extends RuntimeException {   // unchecked

    private final ErrorCode errorCode;   // "무슨 규칙을 어겼나". 응답 code와 HTTP 상태가 여기서 나온다

    public BusinessException(ErrorCode errorCode) {
        this(errorCode, errorCode.getMessage());   // this(...) = 같은 클래스의 다른 생성자를 부른다
    }                                              // 메시지를 안 주면 ErrorCode의 기본 메시지

    public BusinessException(ErrorCode errorCode, String message) {
        super(message);              // super(...) = 부모(RuntimeException) 생성자. 메시지는 부모가 보관한다
        this.errorCode = errorCode;  // → e.getMessage()로 꺼낸다. 응답의 detail이 된다
    }

    public ErrorCode getErrorCode() { return errorCode; }
}
```

### 원리: 예외를 던지면 무슨 일이 일어나나

```java
throw new BusinessException(ErrorCode.OUT_OF_STOCK);
```

1. `new`: 예외 객체를 만든다. 이때 **스택 트레이스**(지금까지 어느 메서드를 거쳐 왔는지)가 기록된다.
2. `throw`: 지금 메서드를 즉시 멈추고, 부른 쪽으로 거슬러 올라간다.
3. 올라가다가 이 타입을 받는 `catch`를 만나면 거기서 처리된다.
4. 끝까지 아무도 안 받으면 스레드가 끝난다. 웹 요청에서는 스프링이 마지막에 받아 준다 (2단계: DispatcherServlet → `@ExceptionHandler`).

## 4. 업무 예외를 하나로 둔 이유 (06 2.6)

| 방법 | 장단점 |
|---|---|
| 규칙마다 예외 클래스 (`OutOfStockException`, `OrderNotFoundException` …) | 클래스가 수십 개. 처리기도 각각 필요 |
| **예외 하나 + `ErrorCode` (선택)** | 새 규칙은 enum 한 줄. 처리기는 하나. HTTP 상태·메시지가 enum에 모인다 |

## 기억할 것

1. **`RuntimeException` 상속 = unchecked.** `throws`가 필요 없고, `@Transactional`에서 기본으로 롤백된다.
2. **예외는 "어디서 났는지"(스택 트레이스)와 "무엇인지"(타입·필드)를 함께 들고 올라간다.** 우리는 "무엇인지"를 `ErrorCode`에 담는다.

## 눈으로 확인

- `BusinessExceptionTest`의 `throws를_적지_않아도_던질_수_있다`: `decreaseStock` 메서드에 `throws`가 없는데 컴파일된다.
- IntelliJ에서 `RuntimeException`에 커서를 두고 **Ctrl+H**(Type Hierarchy) → 위로 `Exception` → `Throwable`, 아래로 수많은 하위 예외가 보인다.
- 실험: `BusinessException extends RuntimeException`을 `extends Exception`으로 잠깐 바꾸면 `decreaseStock`에 빨간 줄(`Unhandled exception`)이 생긴다. 확인 후 되돌린다.
