# 패키지와 모듈 경계

| 항목 | 내용 |
|---|---|
| 처음 쓴 곳 | #9 `ModularityTest`, `common/package-info.java` |
| 앞으로 쓸 곳 | M3부터 모든 모듈의 Facade 공개(`@NamedInterface`) |

## 한 줄 요약

Java의 접근 제어(`public`, `private` …)는 **클래스 단위**로만 막는다. 그래서 "order 모듈 안에서만 쓰는 클래스"를 Java 문법으로는 막을 수 없고, Spring Modulith가 **패키지 구조를 규칙으로 읽어** 테스트로 막는다.

---

## 1. Java 접근 제어로는 왜 부족한가

| 제어자 | 보이는 범위 |
|---|---|
| `public` | 어디서나 |
| (없음, package-private) | **같은 패키지**만. 하위 패키지도 남이다 |
| `protected` | 같은 패키지 + 자식 클래스 |
| `private` | 같은 클래스만 |

`order.application.OrderFacade`를 `order.api.OrderController`가 쓰려면 `public`이어야 한다. 패키지가 다르기 때문이다. 그런데 `public`이면 `payment`도 쓸 수 있다. **"order 모듈 안에서만 public"은 Java에 없다.** (Java 9의 JPMS 모듈은 jar 단위라 한 프로젝트 안의 패키지 묶음에는 쓰기 어렵다.)

---

## 2. Spring Modulith가 하는 일

| 단계 | 하는 일 |
|---|---|
| 1 | `ApplicationModules.of(기준 클래스)`: 컴파일된 `.class` 파일을 **ArchUnit**(클래스 의존 관계 분석 라이브러리)으로 읽는다. 스프링을 띄우지 않는다 |
| 2 | 기준 패키지 바로 아래 패키지를 모듈로 정한다 |
| 3 | 모듈마다 공개 부분(맨 위 패키지, `@NamedInterface`, OPEN이면 전부)을 정한다 |
| 4 | `verify()`: 클래스마다 import·필드 타입·메서드 인자 등을 보고, 다른 모듈의 **비공개** 타입을 쓰거나 순환 의존이 있으면 실패 |

---

## 3. 공개 범위를 정하는 어노테이션

| 어노테이션 | 붙이는 곳 | 뜻 |
|---|---|---|
| (없음) | | 모듈의 맨 위 패키지만 공개 |
| `@ApplicationModule(type = OPEN)` | 모듈의 `package-info.java` | 모듈 전체(하위 패키지까지) 공개. 경계가 사라지니 공통 모듈에만 쓴다 |
| `@NamedInterface("이름")` | 하위 패키지의 `package-info.java` | 그 하위 패키지를 공개 창구로 추가 |
| `@ApplicationModule(allowedDependencies = …)` | 모듈의 `package-info.java` | 이 모듈이 의존해도 되는 모듈을 목록으로 제한 (06 문서 2.4절 방향을 강제할 때) |

**package-info.java:** 패키지에 Javadoc과 어노테이션을 붙이는 파일. 클래스를 만들지 않고 `package` 선언 위에 어노테이션을 쓴다. `import`는 `package` 선언 **아래**에 온다.

---

## 4. 기억할 것

1. **Java 접근 제어는 클래스 단위, 모듈 경계는 패키지 묶음 단위.** 그 틈을 테스트(Modulith)로 메운다.
2. **공개는 좁게 시작해서 필요할 때 연다.** 기본은 맨 위 패키지만, 필요하면 `@NamedInterface`.
