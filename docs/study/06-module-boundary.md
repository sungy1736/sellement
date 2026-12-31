# 06. 모듈 경계 검사

| 항목 | 내용 |
|---|---|
| 이슈 | #9 Spring Modulith 모듈 경계 검사 |
| 기준 문서 | 06-architecture.md 2.3절(모듈 경계 규칙 MOD-R1~R5), 2.4절(의존 방향), 2.5절(자동 검사) |
| 작성 | 설명은 Claude, "헷갈렸던 것"은 직접 |

## 한 줄 요약

"다른 모듈의 내부를 쓰지 않는다", "모듈끼리 서로 물고 물리지 않는다"는 규칙을 사람이 지키는 대신 **테스트 하나가 검사**한다. 규칙을 어긴 import가 생기면 `ModularityTest`가 실패한다.

---

## 1. 한눈에 보기

```
com.sellement                     ← 기준 패키지 (SellementApiApplication)
├ common     (열린 모듈)           ← 모든 모듈이 하위 패키지까지 쓴다
├ auth       ┐
├ seller     │
├ catalog    │ 모듈 하나 = 바로 아래 패키지 하나
├ order      │ 맨 위 패키지만 공개, 그 아래(application, domain …)는 내부
├ payment    │
├ settlement │
└ dashboard  ┘
```

| 파일 | 역할 | 원리 (기술 문서) |
|---|---|---|
| `api/build.gradle` | Spring Modulith 2.2 BOM, 검사 도구는 테스트에만 | [패키지와 모듈 경계](tech/java-package-module.md) |
| `api/src/main/java/com/sellement/common/package-info.java` | common을 열린 모듈로 표시 | [패키지와 모듈 경계](tech/java-package-module.md) 3절 |
| `api/src/test/java/com/sellement/ModularityTest.java` | 경계 검사, 모듈 구조 문서 생성 | [패키지와 모듈 경계](tech/java-package-module.md) 2절 |

---

## 2. 코드 한 줄씩

### build.gradle

```groovy
ext {
    set('springModulithVersion', "2.2.0")       // Boot가 관리하지 않는 라이브러리라 버전을 직접 정한다
}
dependencies {
    compileOnly 'org.springframework.modulith:spring-modulith-api'                // 어노테이션만. 실행 때는 없다
    testImplementation 'org.springframework.modulith:spring-modulith-starter-test' // 검사 도구 (테스트에만)
    testImplementation 'org.springframework.modulith:spring-modulith-docs'         // 모듈 구조 문서 만들기
}
dependencyManagement {
    imports {
        mavenBom "org.springframework.modulith:spring-modulith-bom:${springModulithVersion}"  // 묶음 버전표
    }
}
```

| 줄 | 왜 |
|---|---|
| BOM(`mavenBom`) | Modulith 라이브러리 여러 개의 버전을 한 줄로 맞춘다. 그래서 위 의존성에 버전을 안 적는다. Boot 플러그인이 Spring 라이브러리 버전을 맞추는 것과 같은 방식 |
| `compileOnly` | `@ApplicationModule`은 "표시"일 뿐이다. 컴파일할 때만 있으면 되고, 서버 실행 파일에는 들어가지 않는다 |
| `testImplementation` | 검사는 테스트할 때만 한다. 서버 동작에는 아무 영향이 없다 |

### common/package-info.java

```java
@ApplicationModule(type = ApplicationModule.Type.OPEN)   // 열린 모듈: 하위 패키지까지 모두 공개
package com.sellement.common;

import org.springframework.modulith.ApplicationModule;
```

- `package-info.java`는 **패키지 자체**에 설명과 어노테이션을 붙이는 특별한 파일이다. 클래스가 아니다.
- common을 열지 않으면 M3에서 `order`가 `common.error.BusinessException`을 쓰는 순간 "다른 모듈의 내부를 썼다"로 실패한다.

### ModularityTest

```java
class ModularityTest {

    private final ApplicationModules modules = ApplicationModules.of(SellementApiApplication.class);
    //   └ 기준 클래스의 패키지(com.sellement) 아래를 읽어 모듈 목록을 만든다. 스프링·DB는 안 띄운다

    @Test
    void 모듈_경계를_지킨다() {
        modules.verify();          // 규칙 위반이 있으면 어느 클래스가 무엇을 썼는지 적힌 예외로 실패
    }

    @Test
    void 모듈_구조_문서를_만든다() {
        new Documenter(modules).writeDocumentation();   // api/build/spring-modulith-docs/ 에 그림과 문서
    }
}
```

---

## 3. 검사가 잡는 것

| 위반 | 예 (M3 이후 생길 수 있는 것) | 규칙 |
|---|---|---|
| 다른 모듈의 내부 패키지 사용 | `payment`가 `order.domain.Order` 엔티티를 import | MOD-R1 |
| 순환 의존 | `order` → `payment` 그리고 `payment` → `order` | MOD-R4 |

| 잡지 못하는 것 | 이유 | 대신 |
|---|---|---|
| Facade가 엔티티를 돌려준다 (MOD-R2) | 공개 창구 안의 반환 타입까지는 안 본다 | 코드 리뷰 |
| 다른 모듈 엔티티와 `@ManyToOne` (MOD-R3) | 엔티티를 import하면 R1으로 잡힌다 | R1 검사 |

---

## 4. 눈으로 확인

**IntelliJ:** `api/build.gradle`을 바꿨으니 먼저 **Gradle 창의 새로고침(Reload All Gradle Projects)**을 누른다. 그다음 `api/src/test/java/com/sellement/ModularityTest.java` ▶ → 2개 ✓ (DB 없이 돈다)

| 확인 | 어디서 | 기대 |
|---|---|---|
| 테스트 2개 통과 | Run 창 | ✓ 2개 |
| 모듈 구조 문서 | `api/build/spring-modulith-docs/` (Project 창에서 `build` 폴더를 펼친다) | 전체 그림 `components.puml`, 모듈마다 `module-*.puml`. 모듈 8개(`common`, `auth`, `seller` …)가 보인다 |

**일부러 어겨 보기 (확인 후 되돌린다):**
1. `api/src/main/java/com/sellement/payment/` 에 클래스 `Tmp`를 만들고, `import com.sellement.order.application.OrderProperties;`를 쓰는 필드를 하나 넣는다.
2. `ModularityTest` ▶ → **실패**. 메시지에 `Module 'payment' depends on non-exposed type ... OrderProperties within module 'order'`처럼 누가 무엇을 썼는지 나온다.
3. `Tmp`를 지우고 다시 ▶ → 통과.

---

## 5. 구현하면서 찾은 것

| 처음 생각 | 실제 | 처리 |
|---|---|---|
| Facade를 `order.application`에 두면 다른 모듈이 쓸 수 있다 | Modulith는 모듈의 **맨 위 패키지만** 공개한다 | M3에서 `application` 패키지에 `@NamedInterface`를 붙인다 (06 문서 2.5절) |
| common도 다른 모듈처럼 둔다 | `common.error`, `common.web`은 하위 패키지라 내부로 보인다 | common을 열린 모듈(OPEN)로 |
| Modulith는 테스트에만 넣는다 | `package-info`의 어노테이션은 메인 코드라 컴파일할 때 필요하다 | 어노테이션 묶음만 `compileOnly` |

---

## 6. 기억할 것

1. **모듈 = 기준 패키지 바로 아래 패키지 하나, 공개는 맨 위 패키지만.** 더 열려면 `@NamedInterface`나 OPEN으로 직접 정한다.
2. **규칙은 문서가 아니라 테스트로 지킨다.** 어기면 빨갛게 되니 리뷰 전에 잡힌다.

---

## 헷갈렸던 것 (직접 작성)

-
