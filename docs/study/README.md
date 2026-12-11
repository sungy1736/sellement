# 학습 문서

Sellement를 만들면서 Spring Boot를 영역별로 익힌 기록이다. 문서마다 개념 설명과 **실제 코드를 한 줄씩 읽는 설명**을 함께 둔다.

## 처음 읽을 문서

[00-m2-foundation-flow.md](00-m2-foundation-flow.md): M2 기반 구축 전체 흐름. 어느 파일에 무엇을 썼고, 서버 시작·요청·설정·DB·테스트·프론트·CI가 어떤 순서로 이어지는지 한 문서로 따라간다. 아래 영역별 문서는 각 부분을 자세히 설명한다.

## 문서 목록

| 문서 | 내용 | 관련 이슈 |
|---|---|---|
| [01-boot-project-setup.md](01-boot-project-setup.md) | Spring Boot 프로젝트 구조와 의존성, DB 연결, 로컬 DB 만들기 | #3 Spring Boot 프로젝트 생성, #4 로컬 DB 임시 세팅 |
| [02-config-profiles.md](02-config-profiles.md) | 설정값과 프로필, 설정 객체, Clock | #5 설정값 구성 |
| [03-flyway-schema.md](03-flyway-schema.md) | Flyway 마이그레이션, DB 제약(CHECK·배제·부분 유니크), local 시드 | #6 Flyway 초기 스키마 |
| [04-error-response.md](04-error-response.md) | 에러 코드, 업무 예외, ProblemDetail 처리기, 검증 실패, 목록 응답 | #7 공통 에러 응답 |
| [05-trace-logging.md](05-trace-logging.md) | 요청 추적 ID 필터, MDC, 로그 형식 | #8 요청 추적 ID 필터와 로깅 |
| [06-module-boundary.md](06-module-boundary.md) | Spring Modulith 모듈 경계 검사, 열린 모듈, 모듈 구조 문서 | #9 Spring Modulith 모듈 경계 검사 |
| [07-web-setup.md](07-web-setup.md) | React 앱 뼈대, Vite 프록시, 라우터·레이아웃, axios 인터셉터, 서버 호출 훅 | #10 React 프로젝트 생성 |
| [08-ci.md](08-ci.md) | GitHub Actions 워크플로 문법, 테스트용 DB 컨테이너, 필수 체크와 건너뛰기 | #11 GitHub Actions PR 빌드·테스트 |

### 기술 문서 (`tech/`)

기능 문서에서 쓴 Java·Spring 기술을 원리까지 정리한다. 기능 문서의 "원리" 링크로 들어온다.

| 문서 | 내용 | 처음 쓴 곳 |
|---|---|---|
| [java-enum.md](tech/java-enum.md) | enum 상수 = 객체, 생성자, `name()` | #7 `ErrorCode` |
| [java-exception.md](tech/java-exception.md) | checked·unchecked, 예외 계층, 트랜잭션 롤백 | #7 `BusinessException` |
| [java-generics-record.md](tech/java-generics-record.md) | 제네릭 `<T>`, `Function`과 `::`, record, `Pageable` | #7 `PageResponse` |
| [spring-bean-di.md](tech/spring-bean-di.md) | 빈, DI, 컴포넌트 스캔, `@Profile`, 자동 설정이 물러나는 조건 | #7 |
| [spring-mvc-flow.md](tech/spring-mvc-flow.md) | 요청 → 필터 → DispatcherServlet → 컨트롤러 → 예외 처리기 | #7 |
| [testing.md](tech/testing.md) | 단위·슬라이스·통합 테스트와 수동 테스트 | #7 |
| [servlet-filter-mdc.md](tech/servlet-filter-mdc.md) | 서블릿 필터, 템플릿 메서드, 필터 순서, MDC와 ThreadLocal | #8 `TraceIdFilter` |
| [java-package-module.md](tech/java-package-module.md) | 접근 제어의 한계, Modulith가 모듈을 읽는 법, OPEN·`@NamedInterface`, package-info | #9 `ModularityTest` |
| [git-pr-flow.md](tech/git-pr-flow.md) | 브랜치 → 커밋 → push → PR → squash merge, 명령 하나씩, IntelliJ로 할 때 | #9 PR |

## 코드 한 줄씩 읽기: 순서

지금까지 만든 코드를 처음부터 따라가는 순서다.

| 단계 | 내용 | 위치 |
|---|---|---|
| 1 | 폴더 구조: 무엇이 어디 있나 | 01 문서 3절 |
| 2 | `build.gradle`: 어떤 라이브러리를 쓰나 | 01 문서 4~5절 |
| 3 | 서버가 켜지는 시작점 `SellementApiApplication` | 01 문서 6절 |
| 4 | DB 연결과 비밀번호 숨기기 (`application.yml`, `.env`) | 01 문서 9.2절 |
| 4-1 | 다른 PC에서 DB 만들기 (`create-db.sql`) | 01 문서 9.6절 |
| 5 | 프로필: 개발용 값으로 덮어쓰기 | 02 문서 2절 |
| 6 | 설정값을 자바 객체로 받기 + 테스트 | 02 문서 "값 흐름 따라가기", 4절 |
| 7 | 현재 시각 `Clock` | 02 문서 8절 |
| 8 | 테이블 만들기: Flyway 파일 규칙과 실행 기록표 | 03 문서 1~3절 |
| 9 | DB가 지키는 규칙: CHECK, 배제 제약, 부분 인덱스 | 03 문서 4~7절 |
| 10 | 돈을 지키는 제약: 이중 정산 방지, 배치 동시 실행 방지 | 03 문서 8절 |
| 11 | R 파일, local 시드, 주석 빠짐 검사 테스트 | 03 문서 9절 |
| 12 | 에러가 응답이 되기까지: 전체 그림과 응답 모양 | 04 문서 1~2절 |
| 13 | `ErrorCode`, `BusinessException`, `GlobalExceptionHandler`, `PageResponse` | 04 문서 3절 |
| 14 | 연습용 주소로 직접 호출, 디버거로 흐름 보기 | 04 문서 4절 |
| 15 | 요청마다 추적 ID: `TraceIdFilter`와 로그 형식 | 05 문서 1~2절 |
| 16 | ID가 로그·헤더·에러 응답으로 가는 흐름, 직접 확인 | 05 문서 3~4절 |
| 17 | 모듈 경계 검사: Modulith 설정, 열린 모듈, `ModularityTest` | 06 문서 1~2절 |
| 18 | 검사가 잡는 것, 일부러 어겨 보기 | 06 문서 3~4절 |
| 19 | 프론트 요청이 프록시를 거쳐 백엔드로 가는 길 | 07 문서 1절 |
| 20 | 공급자, 라우터, axios 인터셉터, 서버 호출 훅 | 07 문서 2~3절 |
| 21 | PR마다 자동 검사: 워크플로 한 줄씩 | 08 문서 1~3절 |

새 기능을 만들면 해당 영역의 학습 문서를 추가하고, 이 표에 다음 단계를 이어 적는다.

## 쓰는 방식

- 한 번에 개념 1~2개
- 코드 + 줄마다 주석
- 이미 실행해서 본 효과와 연결
- **기억할 것** 2개, **눈으로 확인**하는 방법 (IntelliJ, 브라우저, DB)
