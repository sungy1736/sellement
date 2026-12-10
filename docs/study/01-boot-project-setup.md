# 01. Spring Boot 프로젝트 구조와 의존성

| 항목 | 내용 |
|---|---|
| 이슈 | #3 Spring Boot 프로젝트 생성 (이후 #4, #7에서 9.6~9.8절 추가) |
| 버전 | Spring Boot 4.2.0, Java 21 (Temurin), Gradle |
| 작성 | 설명은 Claude, "헷갈렸던 것"은 직접 |

## 한 줄 요약

Spring Boot 프로젝트는 **`build.gradle`에 스타터를 적으면 Boot가 필요한 설정을 자동으로 해 주는 구조**다. 우리가 할 일은 어떤 스타터를 넣을지 고르고, 자동 설정이 모르는 값(DB 주소 등)만 `application.yml`에 적는 것이다.

---

## 1. Spring과 Spring Boot

| 이름 | 뭔지 | 예 |
|---|---|---|
| Spring (Framework) | 핵심 기술. 객체 관리(DI), 트랜잭션, 웹 MVC | `@Service`, `@Transactional`, `@RestController` |
| Spring Boot | Spring을 **설정 없이 바로** 쓰게 해 주는 도구 | 스타터, 자동 설정, 내장 서버(Tomcat) |

Boot로 만든 프로젝트 안에서 쓰는 기능은 모두 Spring 기능이다. Boot는 "어떤 객체를 어떤 값으로 만들지"를 대신 정해 준다.

> 면접: "Spring과 Spring Boot의 차이는?" → 위 표로 답한다.

---

## 2. 프로젝트 생성 선택지 (start.spring.io)

| 항목 | 선택 | 이유 |
|---|---|---|
| Project | Gradle - Groovy | 국내 실무·강의에서 가장 많이 쓴다. 빌드 설정을 코드처럼 읽을 수 있다 |
| Language | Java | |
| Spring Boot | **4.2.0** | 현재 기본 버전. 3.x는 지원이 끝났다 ([01-planning.md](../01-planning.md) 결정 사항 11) |
| Group | `com.sellement` | 회사·조직 이름 역할. 패키지 앞부분이 된다 |
| Artifact | `sellement-api` | 빌드 결과물(jar) 이름 |
| Package name | `com.sellement` | 모든 코드의 최상위 패키지 ([06-architecture.md](../06-architecture.md) 2절) |
| Packaging | Jar | 내장 Tomcat을 포함한 실행 파일 하나로 만든다. Docker 이미지에 그대로 넣는다 |
| Java | 21 | LTS(장기 지원) 버전 |

---

## 3. 폴더 구조

**한 저장소에 문서(`docs`)·서버(`api`)·화면(`web`)을 모두 넣는다 (모노레포).** 서버 코드는 `api/src/main`, 테스트는 `api/src/test`에 있다.

### 저장소 맨 위 (`sellement/`)

```
sellement/
├ docs/        설계 문서 (기획, ERD, API ...) + study/ 학습 문서
├ api/         백엔드 = Spring Boot 서버
├ web/         프론트 = React 화면 (#10 React 프로젝트 생성에서 만든다)
├ .github/     이슈·PR 양식
├ README.md    저장소 첫 화면 소개글
└ .gitignore   git에 올리지 않을 파일 목록 (.env, build/ 등)
```

### 서버 폴더 (`api/`)

```
api/
├ build.gradle                 빌드 설정: 플러그인, 자바 버전, 의존성 (4절)
├ settings.gradle              프로젝트 이름
├ gradlew, gradlew.bat         Gradle 래퍼: Gradle을 설치하지 않아도 정해진 버전으로 빌드
├ gradle/wrapper/              래퍼 설정 (Gradle 버전)
└ src/
   ├ main/                     ← 실제 서버 코드
   │  ├ java/com/sellement/
   │  │  ├ SellementApiApplication.java                       서버 시작점 (6절)
   │  │  ├ order/application/OrderProperties.java             주문 설정값 (02 문서)
   │  │  ├ auth/application/AuthProperties.java               로그인 설정값
   │  │  ├ settlement/application/SettlementProperties.java   정산 설정값
   │  │  └ common/config/ClockConfig.java                     현재 시각 (02 문서)
   │  └ resources/             ← 자바가 아닌 설정 파일
   │     ├ application.yml        기본 설정 (DB 주소, 포트 등)
   │     └ application-local.yml  개발용 설정 (02 문서)
   └ test/                     ← 테스트 코드 (서버에는 안 들어감)
      └ java/com/sellement/
         ├ SellementApiApplicationTests.java   스프링이 뜨는지 확인하는 기본 테스트
         └ common/config/SellementPropertiesTest.java
```

`order`, `auth`, `settlement` 같은 폴더는 **기능별 칸막이(모듈)**다. 지금은 설정 파일 하나씩만 있고, 기능을 만들면서 채워진다 ([06-architecture.md](../06-architecture.md) 2절).

| 파일 | 직접 고치나 | 언제 |
|---|---|---|
| `build.gradle` | 고친다 | 의존성을 추가·제거할 때 |
| `gradlew` | 고치지 않는다 | 커밋은 한다 (누구나 같은 Gradle 버전으로 빌드하도록) |
| `*Application.java` | 거의 안 고친다 | |
| `application.yml` | 자주 고친다 | 설정값 |

**기억할 것**
1. **`main`은 서버 코드, `test`는 검사 코드.** 서버를 켤 때는 `main`만 쓰인다.
2. **`java`는 자바 코드, `resources`는 설정 파일.**

**눈으로 확인:** IntelliJ 왼쪽 파일 트리(Project 탭)에서 위 구조를 찾아본다. `test` 폴더는 초록색, `main/java`는 파란색으로 표시된다.

---

## 4. build.gradle 한 줄씩

**`build.gradle`은 "이 프로젝트에 필요한 재료 목록 + 만드는 방법"이다.** 여기 적으면 Gradle이 인터넷에서 라이브러리를 받아 온다.

### 맨 위: 도구 설정 (1~19줄)

```groovy
plugins {
    id 'java'                                        // 자바 프로젝트다
    id 'org.springframework.boot' version '4.2.0'    // Spring Boot 4.2를 쓴다 (bootRun, bootJar)
    id 'io.spring.dependency-management' version '1.1.7'  // 라이브러리 버전을 Boot가 맞춰 준다
}

group = 'com.sellement'          // 패키지 이름의 앞부분 (com.sellement...)
version = '0.0.1-SNAPSHOT'       // 우리 앱 버전 (SNAPSHOT = 아직 개발 중)

java {
    toolchain {
        languageVersion = JavaLanguageVersion.of(21)   // 자바 21로 만든다
    }
}

repositories {
    mavenCentral()               // 라이브러리를 받아 오는 곳 (자바 라이브러리 공용 창고)
}
```

**dependency-management 플러그인 덕분에 의존성에 버전을 적지 않는다.** Boot 4.2와 호환되는 버전 조합을 Boot가 이미 정해 두었다. 버전을 직접 적는 건 Boot가 관리하지 않는 라이브러리(springdoc)뿐이다.

### 재료 목록 `dependencies` (21~43줄): 앞에 붙은 말 = 언제 필요한가

| 앞에 붙은 말 | 뜻 | 예 (줄) |
|---|---|---|
| `implementation` | 항상 필요 (컴파일·실행 모두) | 스타터들 (22~29) |
| `runtimeOnly` | 서버가 **실행될 때만** 필요 (코드에서 직접 안 부름) | PostgreSQL 드라이버 (31) |
| `compileOnly` | **코드를 만들 때만** 필요, 실행 파일에 안 들어감 | Lombok (30) |
| `annotationProcessor` | 컴파일 중에 코드를 만들어 주는 도우미 | Lombok (32), configuration-processor (33): yml에서 `sellement.` 치면 자동완성 목록이 뜬다 |
| `test...` | **테스트할 때만** 필요 | 테스트 도구들 (34~42) |

### 마지막 (45~47줄)

```groovy
tasks.named('test') {
    useJUnitPlatform()     // 테스트는 JUnit으로 실행한다
}
```

**눈으로 확인:** IntelliJ 오른쪽 **Gradle** 탭 → `api` → **Dependencies** → `runtimeClasspath`를 펼친다. 한 줄이 실제로는 라이브러리 여러 개로 펼쳐져 있다 (예: `starter-webmvc` 아래에 `tomcat`).

---

## 5. 넣는 의존성과 쓰는 곳

| 스타터 | 하는 일 | 이미 본 효과 | 이 프로젝트에서 쓰는 곳 | 관련 |
|---|---|---|---|---|
| `spring-boot-starter-webmvc` | REST API, 내장 Tomcat, JSON 변환 | 서버가 8081 포트로 켜짐 | 모든 API (`/api/shop`, `/api/admin`) | 05 API 명세 |
| `spring-boot-starter-data-jpa` | JPA(Hibernate), 리포지토리, 트랜잭션 | DB 설정이 없으면 서버가 안 켜졌다 (9.1) | 엔티티, 조회·저장 | 04 ERD |
| `postgresql` | PostgreSQL 접속 드라이버 | | DB 연결 | |
| `spring-boot-starter-flyway` + `flyway-database-postgresql` | DB 스키마를 SQL 파일 순서대로 적용 | `flyway_schema_history` 테이블이 생겼다 | 테이블 생성·변경 (#6 테이블 만들기) | NFR-10 |
| `spring-boot-starter-security` | 로그인, 세션, 권한, CSRF | 없는 주소인데 404가 아니라 401이 났다 | 구매자·백오피스 로그인 분리 | 06 6절 |
| `spring-boot-starter-validation` | `@NotBlank`, `@Min` 같은 값 검증 | 설정값이 비면 서버가 안 켜진다 (02 문서) | 요청 DTO 검증 | NFR-08 |
| `spring-boot-starter-actuator` | 상태 확인 등 운영용 엔드포인트 | `/actuator/health` → `UP` | `/actuator/health` | NFR-12 |
| `springdoc-openapi-starter-webmvc-ui` | 코드에서 API 문서(Swagger UI) 생성 | 아직 API가 없어서 안 씀 | `/swagger-ui.html` | NFR-09 |
| `lombok` | 생성자·getter 같은 반복 코드를 애너테이션으로 | | `@Getter`, `@RequiredArgsConstructor` | 08 10절 |
| `spring-boot-configuration-processor` | `@ConfigurationProperties` 설정값 자동완성 | | 설정값 (#5 설정값 구성) | 03 CFG |

**넣지 않은 것과 이유**

| 의존성 | 이유 |
|---|---|
| Spring Modulith | #9 모듈 경계 검사에서 테스트용으로 따로 추가한다 |
| DevTools | 자동 재시작 도구. 처음에는 동작을 헷갈리게 할 수 있어 뺀다 |
| Docker Compose support | 지금은 설치된 PostgreSQL을 쓴다 |

**기억할 것**
1. **starter 한 줄 = 기능 한 묶음.** `starter-security` 한 줄로 모든 주소에 로그인 검사가 생겼다. Boot가 알아서 설정해 주기 때문이다 (6절 자동 설정).
2. **앞에 붙은 말 = 언제 필요한가.** `implementation`은 항상, `runtimeOnly`는 실행할 때만, `test...`는 테스트할 때만.

---

## 6. 핵심 개념: 스타터와 자동 설정

| 개념 | 뜻 |
|---|---|
| **스타터 (starter)** | 기능 하나에 필요한 라이브러리 묶음. `data-jpa` 하나를 넣으면 Hibernate, Spring Data JPA, 커넥션 풀(HikariCP)이 함께 들어온다 |
| **자동 설정 (auto-configuration)** | 클래스패스에 라이브러리가 있으면 Boot가 필요한 객체(빈)를 알아서 만든다 |

**예: `data-jpa` + `postgresql`을 넣으면**

| Boot가 자동으로 만드는 것 | 우리가 알려줘야 하는 것 |
|---|---|
| DataSource (커넥션 풀) | DB 주소, 계정, 비밀번호 |
| EntityManagerFactory, 트랜잭션 매니저 | 없음 |
| JpaRepository 구현체 | 없음 (인터페이스만 만든다) |

그래서 **DB 주소를 안 적으면 서버가 뜨지 않는다.** "DataSource를 만들어야 하는데 주소를 모른다"는 오류가 난다. 이 동작을 직접 보는 것이 이번 이슈의 실습이다.

**`@SpringBootApplication`이 하는 일**

| 포함된 애너테이션 | 하는 일 |
|---|---|
| `@SpringBootConfiguration` | 이 클래스가 설정 클래스임을 표시 |
| `@EnableAutoConfiguration` | 위의 자동 설정을 켠다 |
| `@ComponentScan` | **이 클래스가 있는 패키지와 그 아래**에서 `@Component`, `@Service` 등을 찾아 빈으로 등록 |

→ 메인 클래스를 `com.sellement`에 두는 이유: 모든 모듈(`com.sellement.order` 등)이 그 아래에 있어야 스캔된다.

### 서버 시작점 한 줄씩 (`SellementApiApplication.java`)

**서버는 이 파일의 `main` 메서드 하나로 켜진다.** 나머지는 모두 Boot가 알아서 한다.

```java
package com.sellement;                       // 최상위 패키지. 모든 모듈이 이 아래에 있다

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.boot.context.properties.ConfigurationPropertiesScan;

@SpringBootApplication          // "여기가 Boot 앱이다" = 설정 클래스 + 자동 설정 켜기 + 부품 찾기 (위 표)
@ConfigurationPropertiesScan    // 설정 객체(@ConfigurationProperties)도 찾아서 등록 (#5 설정값 구성에서 추가, 02 문서 7절)
public class SellementApiApplication {

    public static void main(String[] args) {                     // 자바 프로그램의 시작점 (IntelliJ ▶ 버튼)
        SpringApplication.run(SellementApiApplication.class, args); // Spring을 켜라. 기준은 이 클래스
    }

}
```

**`run` 한 줄이 하는 일 (켜지는 순서)**

| 순서 | 하는 일 | 로그에서 보이는 것 |
|---|---|---|
| 1 | 설정 파일 읽기 (`application.yml`, `.env`, 프로필) | `No active profile set, falling back to 1 default profile: "local"` |
| 2 | `com.sellement` 아래에서 부품(`@Component`, `@Configuration` 등) 찾기 | (조용히 진행) |
| 3 | 내장 Tomcat 준비 (포트만 정하고 아직 요청은 안 받음) | `Tomcat initialized with port 8081` |
| 4 | DB 연결 만들기 (자동 설정) | `HikariPool-1 - Start completed.` |
| 5 | Flyway 실행: SQL 파일을 순서대로 적용 | `Successfully validated 0 migrations`, `Schema "public" is up to date` |
| 6 | JPA 준비 (자동 설정) | `Database version: 18.x` |
| 7 | Tomcat 열기 (이제 요청을 받음) | `Tomcat started on port 8081` |
| 8 | 준비 끝 | `Started SellementApiApplication in 3.x seconds` |

중간에 하나라도 실패하면 서버가 꺼진다. 9.1의 "DB 설정 없이 실행 → 실패"는 4번에서, 9.3의 "8080 포트 사용 중"은 7번에서 멈춘 것이다.

**기억할 것**
1. **`main` → `SpringApplication.run` 한 줄로 서버 전체가 켜진다.** 설정 읽기 → 부품 찾기 → DB·Flyway·JPA 준비 → Tomcat 열기 순서다.
2. **메인 클래스는 최상위 패키지(`com.sellement`)에 둔다.** 부품 찾기는 이 클래스의 패키지 아래만 본다.

**눈으로 확인:** IntelliJ에서 `SellementApiApplication`의 ▶로 실행하고 Run 창의 로그를 위에서부터 읽는다. 위 표의 1→8 순서대로 줄이 나오는지 본다.

---

## 7. 강의(Boot 3.x)와 다른 점

| 항목 | 강의 (3.x) | 이 프로젝트 (4.2) |
|---|---|---|
| 웹 스타터 이름 | `spring-boot-starter-web` | `spring-boot-starter-webmvc` |
| Flyway | `flyway-core`만 추가 | `spring-boot-starter-flyway` 스타터 |
| 테스트 스타터 | `spring-boot-starter-test` 하나 | 기능별 테스트 스타터 (`...-webmvc-test`, `...-data-jpa-test` 등) |
| Spring Framework | 6 | 7 |
| Hibernate | 6 | 7 |
| Jackson (JSON) | 2 (`com.fasterxml.jackson`) | 3 (핵심 패키지가 `tools.jackson`으로 바뀜. `@JsonProperty` 같은 애너테이션은 그대로) |
| 최소 자바 | 17 | 17 (우리는 21) |

Boot 4는 스타터를 기능별로 더 잘게 나눴다. 필요한 것만 들어오게 해서 실행 파일이 가벼워진다.

---

## 8. 이번 이슈에서 만드는 것

- [ ] start.spring.io로 `api/` 프로젝트 생성 (위 선택지)
- [x] 모듈 패키지 골격: `common`, `auth`, `seller`, `catalog`, `order`, `payment`, `settlement`, `dashboard`
- [x] 최소 `application.yml` (로컬 DB 접속) → 서버가 뜨는지 확인
- [x] `.editorconfig`
- [ ] IntelliJ 설정: 프로젝트 JDK와 Gradle JVM을 `D:\env\jdk\jdk-21`로 (시스템 환경변수 없이)

---

## 9. 실습 기록

### 9.1 DB 설정 없이 실행 → 실패

```
APPLICATION FAILED TO START
Description:
Failed to configure a DataSource: 'url' attribute is not specified
and no embedded datasource could be configured.
```

| 로그에 나온 순서 | 뜻 |
|---|---|
| `entityManagerFactory` 생성 실패 | JPA를 쓰려면 DB 연결이 필요한데 |
| → `flyway` 생성 실패 | Flyway도 DB 연결이 필요한데 |
| → `dataSource` 생성 실패: `Failed to determine a suitable driver class` | DB 주소(url)가 없어서 어떤 DB인지 모른다 |

**자동 설정이 객체를 연쇄적으로 만들다가, 맨 아래 DataSource에서 막힌 것이다.** 오류는 가장 아래쪽 원인부터 읽는다.

### 9.2 DB 설정 추가 → 성공

[`application.yml`](../../api/src/main/resources/application.yml)

**한 줄 요약:** 비밀번호는 `.env`에만 적고, `application.yml`은 `${이름}`으로 가져다 쓴다. 그래서 `application.yml`은 git에 올려도 안전하다.

#### 값 흐름: 비밀번호가 DB 연결까지 가는 길

**① `api/.env`: 실제 값 (git에 안 올림)**
```properties
DB_URL=jdbc:postgresql://localhost:5432/sellement   # 어느 DB에 붙을지 (내 PC, 5432 포트, sellement DB)
DB_USERNAME=sellement                              # DB 계정
DB_PASSWORD=(실제 비밀번호)                          # 이 파일에만 있다
SERVER_PORT=8081                                   # 8080이 이미 쓰이고 있어서
```

**② `application.yml`: `.env`를 읽고 값을 가져다 쓴다**
```yaml
spring:
  config:
    import: optional:file:.env[.properties]   # api/.env 파일도 설정으로 읽어라
                                              # optional: 파일이 없어도 오류 내지 말 것
                                              # [.properties]: "이름=값" 형식으로 읽어라
  datasource:                                 # DB 연결 설정
    url: ${DB_URL}                            # ${이름} = 그 이름의 값을 가져와 넣어라 → .env의 DB_URL
    username: ${DB_USERNAME}
    password: ${DB_PASSWORD}

server:
  port: ${SERVER_PORT:8080}                   # 콜론(:) 뒤는 기본값. SERVER_PORT가 없으면 8080
```

**③ Boot: 자동 설정이 DB 연결(커넥션 풀)을 만든다**

`spring.datasource.*` 값을 보고 Boot가 DataSource(HikariCP 커넥션 풀)를 만든다. 우리가 쓰는 코드는 없다 (6절 자동 설정). 로그: `HikariPool-1 - Start completed.`

**④ `api/.env.example`: 키 이름만 (git에 올림)**
```properties
DB_URL=jdbc:postgresql://localhost:5432/sellement
DB_USERNAME=sellement
DB_PASSWORD=                 # 비워 둔다. 받은 사람이 복사해서 .env를 만들고 채운다
# SERVER_PORT=8081           # 필요한 사람만 주석을 풀어 쓴다
```

**기억할 것**
1. **`${이름}` = 다른 곳의 값을 가져다 쓰기.** `${이름:기본값}`처럼 콜론 뒤에 기본값을 둘 수 있다.
2. **비밀 값은 `.env`에만 둔다.** `.env`는 `.gitignore`에 있어 올라가지 않고, `.env.example`이 "무엇을 채워야 하는지" 알려 준다.

**눈으로 확인:**
- 실행 로그에서 `HikariPool-1 - Start completed.`, `Tomcat started on port 8081`을 찾는다.
- IntelliJ의 Commit 창(또는 `git status`)에 `.env`가 **안 보이는지** 본다. `.gitignore` 덕분이다.

#### 설정 정리

| 설정 | 뜻 |
|---|---|
| `spring.config.import: optional:file:.env[.properties]` | `api/.env` 파일을 설정값으로 읽는다. **시스템 환경변수 없이** 비밀번호를 코드 밖에 둔다 |
| `spring.datasource.url: ${DB_URL}` | `${...}`는 다른 설정값(여기서는 `.env`의 값)을 가져다 쓴다는 뜻 |
| `spring.jpa.hibernate.ddl-auto: none` | Hibernate가 테이블을 만들지 않는다. 테이블은 Flyway 담당 (#6) |
| `spring.jpa.open-in-view: false` | 요청이 끝날 때까지 DB 연결을 붙잡지 않는다. Boot 기본값은 true라 경고가 나온다 |
| `server.port: ${SERVER_PORT:8080}` | `:` 뒤는 기본값. `.env`에 `SERVER_PORT`가 없으면 8080 |

| 파일 | 커밋 | 내용 |
|---|---|---|
| `api/.env` | ❌ (`.gitignore`) | 실제 비밀번호 |
| `api/.env.example` | ✅ | 키 이름만. 처음 받은 사람이 복사해서 `.env`를 만든다 |

### 9.3 실행 중 만난 문제: 8080 포트 사용 중

```
Web server failed to start. Port 8080 was already in use.
```

이 PC에서 다른 Tomcat이 8080을 쓰고 있었다. 그 프로그램을 끄지 않고, 포트를 설정값으로 바꿔 `.env`에 `SERVER_PORT=8081`을 넣었다.

### 9.4 실행 결과

| 확인 | 결과 | 뜻 |
|---|---|---|
| 로그 `HikariPool-1 - Start completed` | ✅ | 커넥션 풀이 DB에 연결됨 |
| 로그 `Database: ... (PostgreSQL 18.4)` | ✅ | Flyway가 DB를 확인함 |
| 로그 `No migrations found` | 경고 | 아직 SQL 파일이 없다. #6에서 만든다 |
| 로그 `Using generated security password` | 참고 | Security를 넣었는데 로그인 설정이 없어서 Boot가 임시 계정을 만들었다. M3 auth 작업에서 바꾼다 |
| `GET /actuator/health` | 200 `{"status":"UP"}` | 서버 정상 |
| `GET /api/anything` | **401** | Security 자동 설정이 **모든 요청에 로그인을 요구**한다 |
| `./gradlew test` | 통과 | 스프링이 뜨는지 확인하는 기본 테스트 |

> 주의: 기본 테스트도 DB에 실제로 연결한다. GitHub Actions에는 `.env`가 없으므로 #11(CI)에서 테스트용 DB 설정을 따로 넣어야 한다.

### 9.5 터미널에서 실행하는 법 (시스템 환경변수 없이)

`gradlew`는 실행할 자바를 `JAVA_HOME`에서 찾는다. 시스템에 등록하지 않고 **그 터미널에서만** 지정한다.

```powershell
# PowerShell (api 폴더에서)
$env:JAVA_HOME = "D:\env\jdk\jdk-21"   # 이 터미널 창에서만 유효, 창을 닫으면 사라짐
.\gradlew bootRun
```

IntelliJ에서는 설정 화면에서 지정하므로 필요 없다.

### 9.6 다른 PC에서 DB 만들기: `create-db.sql` (#4)

**한 줄 요약:** 설치한 PostgreSQL에 `sellement` 계정과 DB를 만드는 스크립트다. 비밀번호는 실행할 때 입력받고, 다시 실행해도 이미 있는 것은 건너뛴다. (Docker 도입 전 임시 방안)

[`deploy/local/create-db.sql`](../../deploy/local/create-db.sql)

```sql
\encoding UTF8            -- 이 파일을 UTF8로 읽어라. 한글 Windows 터미널은 기본 인코딩이 달라 한글 주석에서 오류가 날 수 있다
\set ON_ERROR_STOP on     -- 오류가 나면 바로 멈춰라 (기본은 오류가 나도 다음 줄을 계속 실행한다)

\prompt 'Password for new role sellement: ' db_password
                          -- 화면에서 입력받아 psql 변수 db_password에 담는다 → 파일에 비밀번호가 남지 않는다

SELECT format('CREATE ROLE sellement LOGIN PASSWORD %L', :'db_password')
                          -- 실행할 SQL을 "글자"로 만든다. :'db_password' = 변수 값을 따옴표로 감싸 넣기
                          -- %L = 값 안의 따옴표를 안전하게 바꿔 넣기 (ab'c → 'ab''c')
WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'sellement')
                          -- 계정이 없을 때만 1행, 있으면 0행
\gexec                    -- 바로 위 결과(글자)를 SQL로 실행한다. 0행이면 아무것도 안 한다

SELECT 'CREATE DATABASE sellement OWNER sellement ENCODING ''UTF8'' TEMPLATE template0'
WHERE NOT EXISTS (SELECT 1 FROM pg_database WHERE datname = 'sellement')
\gexec                    -- DB도 같은 방식. 주인은 sellement 계정, 한글 저장을 위해 UTF8
```

| 이미 본 것 | 연결 |
|---|---|
| 9.2의 `.env` `DB_PASSWORD` | 여기서 입력한 비밀번호를 `.env`에 똑같이 적는다. 비밀번호가 저장소에 남지 않는 것도 같은 원칙이다 |
| 9.2의 `DB_URL=.../sellement`, `DB_USERNAME=sellement` | 이 스크립트가 만드는 DB 이름과 계정 이름이다 |
| `ddl-auto: none` (9.2 설정 정리) | 스크립트는 DB만 만든다. 테이블은 서버를 실행하면 Flyway가 만든다 (#6) |

**다른 PC에서 처음 세팅하는 순서**는 [08 문서 9절](../08-dev-process.md)에 있다: PostgreSQL 설치 → 이 스크립트 → `.env` 작성 → 서버 실행.

**기억할 것**
1. **psql 변수 + `\prompt` = 비밀 값을 파일 밖에 두기.** `:'변수'`는 따옴표를 붙여 넣고, SQL 글자를 만들 때는 `format(... %L ...)`로 안전하게 넣는다.
2. **`\gexec` = "없을 때만 만들기".** PostgreSQL에는 `CREATE DATABASE IF NOT EXISTS`가 없어서, 조건에 맞을 때만 SQL 글자를 만들고 그것을 실행한다. 그래서 몇 번을 실행해도 안전하다.

**눈으로 확인:**
- IntelliJ Terminal(PowerShell), 저장소 최상위 폴더에서:
  ```powershell
  & "<PostgreSQL 설치 폴더>\bin\psql.exe" -U postgres -f deploy/local/create-db.sql
  ```
  postgres 비밀번호 → sellement 비밀번호 순서로 입력한다. 마지막에 `sellement | sellement | UTF8`이 나오면 정상이다.
- 이미 계정과 DB가 있는 PC에서 실행하면 `CREATE ROLE`, `CREATE DATABASE` 메시지 없이 결과 표만 나온다 (건너뜀).

### 9.7 IntelliJ에서 서버 실행: `main` ▶ 대신 Gradle `bootRun` (#7)

**한 줄 요약:** IntelliJ에서 `main` 옆 ▶로 실행했더니 `.env`를 못 읽어 실패했다. 서버는 **Gradle 창의 `bootRun`**으로 실행한다.

**증상 (로그에서 찾은 증거)**

```
Starting SellementApiApplication ... started by ... in D:\...\sellement      ← 작업 폴더가 api가 아니라 저장소 맨 위
Tomcat initialized with port 8080                                            ← .env의 SERVER_PORT=8081을 못 읽음
Error creating bean with name 'entityManagerFactory' ...                     ← 겉에 보이는 첫 줄
  Caused by: ... 'flyway' ...
    Caused by: ... 'dataSource' ...
      Caused by: java.lang.IllegalArgumentException: 'url' must start with "jdbc"   ← 맨 마지막 = 진짜 원인
```

| 순서 | 일어난 일 |
|---|---|
| 1 | IntelliJ가 서버를 직접 실행하지 않고 Gradle에 맡긴다 (로그 첫 줄 `> Task :com.sellement.SellementApiApplication.main()`). 이때 작업 폴더는 저장소 맨 위다 |
| 2 | `optional:file:.env`는 **작업 폴더 기준** 경로라 `sellement/.env`를 찾는다 → 없음 → `optional`이라 조용히 넘어감 |
| 3 | `${DB_URL}`이 채워지지 않아 url이 `${DB_URL}` 글자 그대로 → "jdbc로 시작해야 한다" |
| 4 | dataSource 실패 → DB가 필요한 flyway 실패 → flyway 다음에 시작하는 entityManagerFactory 실패 (9.1과 같은 연쇄) |

- 실행 설정의 Working directory를 바꿔도 소용없었다. Gradle에 맡겨 실행할 때는 적용되지 않는다.
- 테스트는 Gradle이 `api` 폴더에서 돌려서 문제가 없었다. "테스트는 되는데 서버만 안 뜬다"의 원인이었다.

**해결: Gradle `bootRun`으로 실행**

- 오른쪽 **Gradle** 창 → `sellement-api` → Tasks → application → **bootRun** 더블클릭 (디버그는 우클릭 → Debug)
- `bootRun`은 작업 폴더가 `api`로 정해져 있어 `api/.env`를 바로 찾는다.
- 다른 방법으로 `application.yml`에 `optional:file:api/.env[.properties]`를 한 줄 더 적어 두 위치를 모두 찾게 할 수도 있다. 설정 파일을 바꾸지 않기로 하고 bootRun을 택했다.

**기억할 것**
1. **오류는 맨 마지막 `Caused by:`부터 읽는다.** 위쪽 줄은 그 결과로 줄줄이 실패한 것이다.
2. **`file:` 경로는 실행한 폴더 기준이다.** 같은 설정이라도 어디서 실행하느냐에 따라 읽히는 파일이 달라진다.

**눈으로 확인:** bootRun 로그에서 `Tomcat started on port 8081`이 보이면 `.env`를 읽은 것이다.

### 9.8 로그인 설정 전의 임시 계정

보안 라이브러리만 넣고 설정을 안 하면 Boot 자동 설정이 임시 계정 하나를 메모리에 만든다. 모든 주소에 로그인을 요구한다 (그래서 다른 주소가 401이었다).

| 항목 | 값 |
|---|---|
| 아이디 | `user` |
| 비밀번호 | 서버를 켤 때마다 새로 만든다. 로그에서 `Using generated security password:` 검색 (맨 아래 것이 지금 값) |
| DB 계정과 관계 | 없다. 시드의 `admin` 계정으로는 아직 로그인할 수 없다 (M3 보안 설정 후 가능) |

**왜 켤 때마다 비밀번호가 바뀌나 (spring-boot-security 4.2.0 소스)**

```java
// SecurityProperties.User
private String name = "user";
private String password = UUID.randomUUID().toString();   // 객체를 만들 때 무작위 값. 서버를 켤 때 객체가 새로 만들어진다
private boolean passwordGenerated = true;                 // 설정 파일에 password를 적으면 false가 된다

// UserDetailsServiceAutoConfiguration
@ConditionalOnMissingBean({ AuthenticationManager.class, AuthenticationProvider.class, UserDetailsService.class, ... })
// ↑ 우리가 로그인 방식을 직접 만들지 않았을 때만 동작
@Bean InMemoryUserDetailsManager inMemoryUserDetailsManager(...)   // 계정을 DB가 아니라 메모리에 등록
// 자동 생성 비밀번호면 logger.warn("Using generated security password: ...")
```

| | 지금 (로그인 기능 없음) | M3 이후 |
|---|---|---|
| 로그인 처리 | Spring Security + **Boot 자동 설정의 기본값** | 우리가 만든 보안 설정 (자동 설정은 `@ConditionalOnMissingBean`으로 꺼짐) |
| 계정 | 메모리의 임시 계정 `user` / 무작위 | DB `admin_users`, `buyers` |

- 고정값(admin/admin)이 아니라 무작위인 이유: **안전한 기본값.** 보안 설정을 깜빡하고 배포해도 모두가 아는 비밀번호로 뚫리지 않는다.
- 고정하고 싶으면 `spring.security.user.password`를 설정 파일에 적는다 (`setPassword`가 불려 `passwordGenerated = false`).

- 브라우저로 로그인하면 "로그인 전에 가려던 주소"로 돌려보낸다. 그 주소를 못 찾으면 `/`로 보내는데, `/`에는 페이지가 없어서 404(Whitelabel)가 나온다. 이미 로그인됐으니 원래 주소를 다시 열면 된다.
- curl: `curl.exe -i -u user:비밀번호 http://localhost:8081/...` (PowerShell에서는 `curl`이 다른 명령이라 `curl.exe`)

---

## 10. 퀴즈

코드를 보고 답해 본다.

1. `build.gradle`에서 `postgresql` 드라이버를 지우면 어떤 오류가 날까? 9.1과 같을까, 다를까?
2. `.env` 파일을 지우고 실행하면? `optional:`을 빼면 어떻게 달라질까?
3. `GET /api/anything`이 404가 아니라 401인 이유는? (그런 API는 만든 적이 없다)
4. 메인 클래스를 `com.sellement.common` 패키지로 옮기면 무슨 문제가 생길까?
5. `ddl-auto`를 `create`로 바꾸면 무슨 일이 일어날까? 운영에서 위험한 이유는?

### 10.1 퀴즈 해설 (2026-12-09)

| # | 정답 | 핵심 |
|---|---|---|
| 1 | **빌드는 성공하고, 실행할 때 실패한다.** 오류는 `Cannot load driver class: org.postgresql.Driver`로 9.1과 다르다 | 드라이버는 `runtimeOnly`라 코드가 직접 쓰지 않는다 → 컴파일은 된다. 실행 시 URL(`jdbc:postgresql:`)을 보고 드라이버를 찾다가 없어서 실패한다. 9.1은 URL 자체가 없던 경우 |
| 2 | `Could not resolve placeholder 'DB_URL'` 오류로 실행 실패. `optional:`을 빼면 그보다 먼저 ".env 파일이 없다"는 오류가 난다 | `optional:`은 "파일이 없어도 넘어가라"는 뜻. 넘어가도 `${DB_URL}` 값을 채울 곳이 없어서 결국 실패한다 |
| 3 | **Security가 먼저 막기 때문이다.** 요청은 Security 필터를 먼저 지나고, 그다음에 주소에 맞는 컨트롤러를 찾는다. 로그인이 안 됐으니 주소가 있는지 확인하기 전에 401로 돌려보낸다 | 요청 순서: 필터(Security) → 컨트롤러 찾기. 로그인한 상태라면 그때 404가 나온다 |
| 4 | **서버는 뜬다. 대신 다른 모듈이 안 보인다.** `@ComponentScan`이 `com.sellement.common` 아래만 찾으므로 `order`, `payment` 등의 컨트롤러·서비스·엔티티가 등록되지 않는다 | 지금은 빈이 하나도 없어서 티가 안 나지만, 기능을 만들면 "API가 404" 또는 "리포지토리를 못 찾음" 오류로 드러난다. 그래서 메인 클래스는 최상위 패키지에 둔다 |
| 5 | 서버를 켤 때마다 Hibernate가 **기존 테이블을 지우고** 엔티티 기준으로 다시 만든다. 데이터가 모두 사라진다 | 운영에서 쓰면 데이터 유실 사고. 또 Flyway가 관리하는 테이블과 충돌한다. 그래서 `none`(또는 검증만 하는 `validate`)을 쓴다 |

## 11. 직접 해 보기

1. IntelliJ에서 `d:\env\dev\study\sellement\api` 폴더를 연다 (Open → `build.gradle` 선택 → Open as Project).
2. File → Project Structure → SDK에 `D:\env\jdk\jdk-21`을 추가·선택한다.
3. Settings → Build Tools → Gradle → Gradle JVM을 `Project SDK`로 지정한다.
4. `SellementApiApplication`의 ▶ 버튼으로 실행해서 `Started SellementApiApplication` 로그를 확인한다.
5. 브라우저에서 `http://localhost:8081/actuator/health`를 연다.
6. **직접 수정:** `application.yml`의 `spring.application.name`을 다른 값으로 바꾸고 다시 실행해서, 로그의 `[sellement-api]` 부분이 바뀌는지 확인한 뒤 원래대로 되돌린다.

---

## 헷갈렸던 것 (직접 작성)

-

## 면접 질문

- Q. Spring과 Spring Boot의 차이는?
- Q. 스타터와 자동 설정이란? DB 주소를 안 적으면 왜 서버가 안 뜨나?
- Q. `@SpringBootApplication`의 메인 클래스 위치가 중요한 이유는?
- Q. `implementation`과 `runtimeOnly`의 차이는? PostgreSQL 드라이버는 왜 `runtimeOnly`인가?

## 강의 참고

- 김영한, 자바 ORM 표준 JPA 프로그래밍 (기본편)
