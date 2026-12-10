# Java enum: 값이 정해진 타입

| 항목 | 내용 |
|---|---|
| 처음 쓴 곳 | #7 `ErrorCode` |
| 앞으로 쓸 곳 | 상태값(`OrderStatus`, `SettlementStatus` …), 권한(`Role`) |

## 한 줄 요약

enum은 **"이 중 하나만 올 수 있다"**를 컴파일러가 지켜 주는 타입이다. 상수마다 필드와 메서드를 가질 수 있어서, 값과 그 값에 딸린 정보(HTTP 상태, 메시지)를 한 곳에 묶는다.

---

## 1. 왜 문자열이 아니라 enum인가

```java
// 문자열로 하면
throw new BusinessException("OUT_OF_STOK");      // 오타 → 컴파일은 되고, 실행 중에 이상한 code가 나간다
// enum으로 하면
throw new BusinessException(ErrorCode.OUT_OF_STOK); // 오타 → 컴파일 오류. IntelliJ가 빨간 줄
```

| 비교 | 문자열 상수 | enum |
|---|---|---|
| 오타 | 실행해야 안다 | 컴파일할 때 안다 |
| 가능한 값 목록 | 흩어져 있다 | `ErrorCode.values()`로 전부 꺼낼 수 있다 |
| 딸린 정보 | 따로 Map을 만들어야 한다 | 상수가 필드를 가진다 (`OUT_OF_STOCK`은 409와 메시지를 안다) |
| 자동 완성 | 없다 | `ErrorCode.`까지 치면 목록이 뜬다 |

## 2. 필드와 생성자가 있는 enum (`ErrorCode.java`)

```java
public enum ErrorCode {

    OUT_OF_STOCK(HttpStatus.CONFLICT, "재고가 부족합니다."),
    // ↑ 상수 하나 = ErrorCode 객체 하나. 괄호 안 값이 아래 생성자로 들어간다
    CANCEL_QUANTITY_EXCEEDED(HttpStatus.BAD_REQUEST, "취소 가능한 수량을 넘었습니다.");
    // ↑ 마지막 상수 뒤에는 세미콜론(;). 그 아래부터 필드·메서드

    private final HttpStatus status;   // final: 한 번 정하면 못 바꾼다 → 상수답게
    private final String message;

    ErrorCode(HttpStatus status, String message) {   // 생성자. public을 못 붙인다 (밖에서 new 금지)
        this.status = status;
        this.message = message;
    }

    public HttpStatus getStatus() { return status; }
    public String getMessage() { return message; }
}
```

### 헷갈리기 쉬운 것: `VALIDATION_FAILED(...)`는 함수가 아니다

```java
VALIDATION_FAILED(HttpStatus.BAD_REQUEST, "입력값을 확인해 주세요."),
```

함수 호출처럼 보이지만 **"VALIDATION_FAILED라는 이름의 ErrorCode 객체를 만들어라"**라는 선언이다. 괄호 안 값은 **생성자에 넘기는 재료**이고, 받는 곳은 파일 아래쪽의 생성자 `ErrorCode(HttpStatus status, String message)` 하나다. 상수 29개가 모두 이 생성자를 쓰고, 재료만 다르다.

```java
// 일반 클래스 문법으로 쓰면 이것과 같다
public static final ErrorCode VALIDATION_FAILED = new ErrorCode(HttpStatus.BAD_REQUEST, "입력값을 확인해 주세요.");
```

| 쓰는 모습 | 결과 |
|---|---|
| `ErrorCode.VALIDATION_FAILED` | O: 이미 만들어진 객체를 꺼낸다 |
| `ErrorCode.VALIDATION_FAILED()` | X: 그런 함수는 없다. 컴파일 오류 |
| `ErrorCode.VALIDATION_FAILED.getMessage()` | O: 그 객체의 메서드 → `"입력값을 확인해 주세요."` |

IntelliJ: 괄호 안에서 **Ctrl+P** → 생성자 매개변수(`HttpStatus status, String message`)가 보인다. 생성자 이름에서 **Alt+F7** → 상수 29개가 "쓰는 곳"으로 나온다.

### 원리: enum은 "객체를 미리 정해 둔 클래스"다

컴파일러는 위 코드를 대략 이렇게 바꾼다.

```java
public final class ErrorCode extends java.lang.Enum<ErrorCode> {
    public static final ErrorCode OUT_OF_STOCK =
            new ErrorCode("OUT_OF_STOCK", 0, HttpStatus.CONFLICT, "재고가 부족합니다.");
    public static final ErrorCode CANCEL_QUANTITY_EXCEEDED =
            new ErrorCode("CANCEL_QUANTITY_EXCEEDED", 1, HttpStatus.BAD_REQUEST, "...");
    // 이름(name)과 순번(ordinal)은 컴파일러가 자동으로 넣는다
    ...
}
```

| 사실 | 결과 |
|---|---|
| 클래스가 처음 쓰일 때 상수 객체가 **딱 한 번** 만들어진다 | 프로그램 전체에 `OUT_OF_STOCK` 객체는 하나뿐 (싱글턴) |
| 생성자를 밖에서 부를 수 없다 | 새 값을 만들 수 없다. 정해진 목록이 전부 |
| 객체가 하나뿐이다 | `==`로 비교해도 안전하다 (`code == ErrorCode.OUT_OF_STOCK`) |
| `java.lang.Enum`을 자동으로 상속한다 | 다른 클래스를 `extends`할 수 없다 (인터페이스 `implements`는 된다) |

## 3. 기본으로 딸려 오는 메서드

| 메서드 | 결과 | 쓰는 곳 |
|---|---|---|
| `code.name()` | `"OUT_OF_STOCK"` (선언한 이름 그대로) | 응답의 `code` 필드 |
| `ErrorCode.valueOf("OUT_OF_STOCK")` | 이름으로 상수 찾기. 없으면 `IllegalArgumentException` | DB 문자열 → enum |
| `ErrorCode.values()` | 모든 상수 배열 (선언 순서) | 목록 검사 테스트 |
| `code.ordinal()` | 선언 순번 (0부터) | **쓰지 않는다** (아래 주의) |

> **주의: DB에 ordinal(순번)을 저장하지 않는다.** 중간에 상수를 끼워 넣으면 순번이 밀려서 저장된 값의 뜻이 바뀐다. 그래서 04 ERD는 상태를 `varchar(30)`에 **이름**으로 저장한다 (`'PENDING_CONFIRM'`). JPA에서는 `@Enumerated(EnumType.STRING)`으로 맞춘다 (M3에서 사용).

## 4. 이 프로젝트에서 연결

| 이미 본 것 | 연결 |
|---|---|
| 04 ERD "상태: varchar(30), 영문 대문자 코드 (Java enum 이름 그대로)" | DB 값 = `enum.name()` |
| 05 API 4절 에러 코드 표 | 표 한 줄 = `ErrorCode` 상수 하나. 응답 `code` = `name()` |
| 02 문서 `rounding-mode: HALF_UP` | `RoundingMode`도 enum이다. 스프링이 yml 문자열을 `valueOf`처럼 enum으로 바꿔 넣었다 |

## 기억할 것

1. **enum 상수 = 미리 하나씩 만들어 둔 객체.** 필드·생성자·메서드를 가질 수 있고, 새로 만들 수 없다.
2. **저장·전송은 `name()`으로.** `ordinal()`은 순서가 바뀌면 뜻이 바뀌므로 쓰지 않는다.

## 눈으로 확인

- IntelliJ에서 `ErrorCode.java`를 열고 왼쪽 **Structure** 창(Alt+7)을 본다. 상수, 필드, 생성자, 메서드가 나뉘어 보인다.
- 아무 곳에서 `ErrorCode.`을 치면 자동 완성 목록에 상수가 모두 뜬다.
- `BusinessExceptionTest`의 `에러_코드에는_HTTP_상태와_기본_메시지가_있다` 실행 → `name()`이 `"OUT_OF_STOCK"`인 것을 확인한다.
