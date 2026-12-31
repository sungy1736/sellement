# Java 제네릭과 record

| 항목 | 내용 |
|---|---|
| 처음 쓴 곳 | #7 `PageResponse<T>` (record는 #5 설정 클래스부터) |
| 앞으로 쓸 곳 | 모든 요청·응답 DTO, 리포지토리 `JpaRepository<Order, Long>` |

## 한 줄 요약

**제네릭**은 "타입을 나중에 정하는 빈칸"(`<T>`)이다. `PageResponse<T>` 하나로 주문 목록, 정산 목록 등 어떤 목록이든 담는다. **record**는 "값을 담기만 하는 클래스"를 한 줄로 만드는 문법이다. 생성자·getter·equals·toString을 컴파일러가 만들어 준다.

---

## 1. 제네릭: 타입의 빈칸

```java
public record PageResponse<T>(List<T> content, int page, ...) { }
//                         ↑ T = 아직 정하지 않은 타입. 쓰는 곳에서 정한다

PageResponse<OrderSummaryResponse>    // T = 주문 요약 → content는 List<OrderSummaryResponse>
PageResponse<SettlementResponse>      // T = 정산      → content는 List<SettlementResponse>
PageResponse<ItemResponse>            // T = 연습용 상품 (PagePreviewController)
```

| 제네릭이 없으면 | 문제 |
|---|---|
| 목록마다 `OrderPageResponse`, `SettlementPageResponse` … | 같은 코드를 수십 번 복사 |
| `List<Object> content` 하나로 | 꺼낼 때마다 형변환 `(Order) content.get(0)`, 잘못 넣어도 컴파일러가 모른다 |

### 이미 써 온 제네릭

| 코드 | 뜻 |
|---|---|
| `List<String>` | 문자열만 담는 목록 |
| `List<FieldErrorResponse> errors` (#7 3단계) | 검증 오류 칸만 담는 목록 |
| `Page<String>` | 문자열 페이지 |
| (M3) `JpaRepository<Order, Long>` | 엔티티 타입 Order, ID 타입 Long |

### 제네릭 메서드: 메서드에만 쓰는 빈칸

```java
public static <T> PageResponse<T> from(Page<T> page) { ... }
//            ↑ 이 메서드 안에서만 쓰는 타입 빈칸 T. 넘겨준 Page<String>을 보고 T = String으로 정해진다

public static <E, T> PageResponse<T> from(Page<E> page, Function<E, T> mapper) { ... }
//            ↑ 빈칸 두 개: E = 원래 칸 타입(예: 엔티티), T = 바꾼 칸 타입(예: 응답 DTO)
```

`static` 메서드는 객체 없이 부르므로 클래스의 `T`를 쓸 수 없다. 그래서 메서드 앞에 `<T>`를 따로 선언한다.

## 2. `Function<E, T>`와 메서드 참조 `::`

```java
return PageResponse.from(page, ItemResponse::new);
//                             ↑ "String 하나를 받아 new ItemResponse(그것)을 만드는 함수"
// 람다로 쓰면: name -> new ItemResponse(name)
```

| 표기 | 같은 뜻의 람다 |
|---|---|
| `ItemResponse::new` | `name -> new ItemResponse(name)` |
| `OrderSummaryResponse::from` (M3 예정) | `order -> OrderSummaryResponse.from(order)` |

`Function<E, T>`는 "E를 받아 T를 돌려주는 함수"를 담는 표준 인터페이스다. `page.map(mapper)`가 각 칸에 이 함수를 적용한다. (#7 3단계의 `.stream().map(...)`도 같은 원리)

## 3. record: 값을 담는 클래스를 한 줄로

```java
public record ItemResponse(String name) { }
```

컴파일러가 대략 이렇게 만들어 준다.

```java
public final class ItemResponse {               // final: 상속 불가
    private final String name;                  // final: 한 번 정하면 못 바꾼다 (불변)

    public ItemResponse(String name) { this.name = name; }   // 모든 칸을 받는 생성자
    public String name() { return name; }       // getter. 이름이 getName()이 아니라 name()
    public boolean equals(Object o) { ... }     // 칸 값이 모두 같으면 같은 객체로 본다
    public int hashCode() { ... }
    public String toString() { return "ItemResponse[name=상품 1]"; }
}
```

| 특징 | 이 프로젝트에서 좋은 점 |
|---|---|
| 불변 (setter 없음) | 응답을 만든 뒤 실수로 바뀌지 않는다 |
| 짧다 | DTO가 수십 개 생겨도 읽기 쉽다 |
| Jackson이 이해한다 | 칸 이름이 JSON 키가 된다 → `{"name":"상품 1"}` |

### record에는 빈 생성자가 없다

```java
public record OrderProperties(Duration paymentExpiry, Duration autoConfirmAfter,
                              String autoConfirmCron, String expireCron) { }

new OrderProperties();                                            // 컴파일 오류: 칸 4개를 받는 생성자뿐
new OrderProperties(Duration.ofMinutes(30), Duration.ofDays(7),
                    "0 0 1 * * *", "0 */10 * * * *");             // 됨: 모든 칸을 순서대로
```

| 클래스 | 생성자를 안 쓰면 | 빈 생성자 `new X()` |
|---|---|---|
| 일반 클래스 | 컴파일러가 **빈 생성자**를 만들어 준다 | 된다 |
| 일반 클래스 + 생성자를 하나라도 직접 씀 | 빈 생성자를 만들어 주지 않는다 | 안 된다 (직접 써야 함) |
| record | 컴파일러가 **모든 칸을 받는 생성자**(canonical constructor)를 만든다. 이게 "생성자를 하나 쓴 것"과 같아서 빈 생성자는 없다 | 안 된다 (직접 추가하려면 그 안에서 `this(...)`로 모든 칸에 값을 넘겨야 한다) |

- 이유: record의 칸은 `final`이다. 빈 생성자로 만들면 칸이 정해지지 않은 채 끝나는데, `final`은 생성자가 끝나기 전에 반드시 값이 정해져야 한다.
- 설정 record(`OrderProperties`)는 스프링이 `application.yml` 값을 읽어 이 생성자로 만든다 (02 학습 문서). 그래서 코드에서 `new` 할 일이 거의 없고, 필요한 곳에서 **주입받는다**.
- 테스트에서 직접 만들 때만 모든 값을 넣어 `new` 한다.

**record를 쓰지 않는 곳:** JPA 엔티티. 엔티티는 상태가 바뀌어야 하고(`orderItem.cancel()`), JPA가 기본 생성자와 프록시(상속)를 요구하기 때문이다 (M3에서 다룬다).

## 4. Spring Data의 `Pageable`: 쿼리 파라미터 → 페이지 요청

```java
@GetMapping("/api/dev/page")
public PageResponse<ItemResponse> page(Pageable pageable) { ... }
//                                     ↑ ?page=1&size=3&sort=name,desc 를 스프링이 Pageable 객체로 만들어 넣는다
```

- Boot 자동 설정이 `PageableHandlerMethodArgumentResolver`를 등록해 둔다 ([MVC 흐름](spring-mvc-flow.md) 5절의 ArgumentResolver).
- `application.yml`의 `spring.data.web.pageable.max-page-size: 100` → `size=500`을 보내도 100으로 줄인다. `default-page-size: 20` → size를 안 보내면 20.
- M3에서는 리포지토리에 그대로 넘긴다: `orderRepository.findAll(pageable)` → `Page<Order>` → `PageResponse.from(page, OrderSummaryResponse::from)`.

## 기억할 것

1. **제네릭 `<T>` = 타입 빈칸.** 클래스 하나로 여러 타입을 안전하게 담는다. static 메서드는 자기 빈칸(`<T>`, `<E, T>`)을 따로 선언한다.
2. **record = 불변 값 객체.** 생성자·`name()`·equals·toString이 자동. 요청·응답 DTO에 쓰고, 엔티티에는 쓰지 않는다.

## 눈으로 확인

- IntelliJ에서 `PageResponse.java`를 열고 **Structure**(Alt+7) → 우리가 쓰지 않은 `content()`, `page()` 같은 메서드가 보인다 (record가 만든 것).
- `PageResponse.from(page, ItemResponse::new)`에서 `from`에 커서를 두고 **Ctrl+Shift+P**(Type Info) → `E = String`, `T = ItemResponse`로 정해진 것이 보인다.
