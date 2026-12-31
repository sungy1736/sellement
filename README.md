# Sellement

오픈마켓 **셀러 정산 시스템**. 토스페이먼츠 테스트 API로 결제·부분취소를 처리하고, 구매확정된 주문을 셀러별로 정산해 확정·지급까지 관리하는 백오피스입니다.

> 🚧 **M2 기반 구축 완료.** 프로젝트 뼈대, DB 스키마, 공통 에러 응답, 요청 추적, 모듈 경계 검사, 프론트 뼈대, CI까지 만들었습니다. 다음은 M3(MyBatis 전환 → 로그인 → 셀러 → 상품·주문 → 결제)입니다. 아래 내용에는 아직 만들지 않은 설계도 들어 있습니다.

## 핵심 주제

- **금액 정합성:** 항목별 수수료 계산, 부분취소 한도 검증, 원 단위 반올림 규칙
- **이중 정산 방지:** 정산 배치를 다시 실행해도 같은 주문 항목이 두 번 정산되지 않음 (DB 제약으로 보장)
- **외부 결제 연동:** 승인·취소 응답을 받지 못하면 실패로 처리하지 않고, 토스에 다시 조회해 실제 결과로 맞춤
- **모듈형 모놀리스:** 도메인 모듈 경계를 지켜 이후 서비스 분리가 가능한 구조

## 버전 계획

| 버전 | 내용 | 상태 |
|---|---|---|
| v1 | Spring Boot와 **MyBatis**로 주문·결제·부분취소·정산·지급과 운영 대시보드를 완성 | 2027년 3월 로컬 완성 목표 |
| v2 | 일부 도메인을 **JPA**로 다시 구현해 v1과 동작·성능 비교. 장바구니와 관리 화면 추가 | v1 이후 |

v1을 마치면 릴리스 커밋에 `v1.0.0` 태그를 붙이고, 같은 커밋에서 `v1-mybatis`와 `v2-jpa` 브랜치를 만듭니다. 서버 배포는 보류했고 2027년 2월 말까지 다시 정합니다.

MyBatis를 고른 이유: [ADR-0008 v1은 MyBatis로 구현한다](docs/adr/0008-mybatis-for-v1.md)

## 기술 스택

| 구분 | 기술 |
|---|---|
| Backend | Java 21, Spring Boot 4.2, MyBatis, Spring Security, Flyway |
| Frontend | React 19, TypeScript, Vite 8, Ant Design 6, TanStack Query, axios |
| Database | PostgreSQL 18 |
| Test | JUnit 5, AssertJ, Spring Modulith (모듈 경계 검사) |
| Infra | GitHub Actions (PR마다 테스트·빌드) |
| 외부 연동 | 토스페이먼츠 결제 API (테스트 환경) |

지금 코드에는 JPA 라이브러리와 설정이 남아 있습니다. JPA로 만든 코드는 없으며, M3의 첫 작업에서 MyBatis로 바꿉니다.

## 폴더 구조

```
docs/     설계 문서, 결정 기록(adr), 학습 문서(study)
api/      Spring Boot 백엔드
web/      React 백오피스·구매자 화면
deploy/   로컬 DB 생성 스크립트
.github/  이슈·PR 양식, CI 워크플로
```

## 설계 문서

| 문서 | 내용 |
|---|---|
| [01. 기획서](docs/01-planning.md) | 배경, 범위, 아키텍처, 일정, 결정 사항 |
| [02. 요구사항](docs/02-requirements.md) | 기능·비기능 요구사항 (ID 체계) |
| [03. 업무 규칙](docs/03-business-rules.md) | 상태 전이, 금액·날짜 계산 규칙과 예시 |
| [04. ERD](docs/04-erd.md) | 테이블 설계, 제약 조건, 인덱스 |
| [05. API 명세](docs/05-api.md) | API 목록, 요청·응답, 에러 코드 |
| [06. 상세 아키텍처](docs/06-architecture.md) | 패키지 구조, 모듈 경계, 트랜잭션 설계 |
| [07. 화면 설계](docs/07-screens.md) | 화면 목록, 흐름, 와이어프레임 |
| [08. 개발 프로세스](docs/08-dev-process.md) | 브랜치·커밋·PR 규칙, 마일스톤, CI, 역할 분담 |
| [결정 기록](docs/adr/) | 설계에서 왜 그렇게 정했는지 (ADR) |

## 학습 문서

만들면서 익힌 내용을 영역별로 정리했습니다. 처음이라면 [M2 기반 구축 전체 흐름](docs/study/00-m2-foundation-flow.md)부터 읽습니다. 전체 목록: [docs/study/README.md](docs/study/README.md)
