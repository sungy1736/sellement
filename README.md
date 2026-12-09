# Sellement

오픈마켓 **셀러 정산 시스템**. 토스페이먼츠 테스트 API로 결제·부분취소를 처리하고, 구매확정된 주문을 셀러별로 정산해 확정·지급까지 관리하는 백오피스입니다.

> 🚧 현재 **설계 단계**입니다. 기능 구현은 M2(기반 구축)부터 시작합니다.

## 핵심 주제

- **금액 정합성:** 항목별 수수료 계산, 부분취소 한도 검증, 원 단위 반올림 규칙
- **이중 정산 방지:** 정산 배치를 다시 실행해도 같은 주문 항목이 두 번 정산되지 않음 (DB 제약으로 보장)
- **외부 결제 연동:** 승인 타임아웃·응답 유실 시 재확인, 멱등 처리
- **모듈형 모놀리스:** 도메인 모듈 경계를 지켜 이후 서비스 분리가 가능한 구조

## 기술 스택

| 구분 | 기술 |
|---|---|
| Backend | Java 21, Spring Boot 3.x, Spring Data JPA, Spring Security, Flyway |
| Frontend | React, TypeScript, Vite, Ant Design, TanStack Query |
| Database | PostgreSQL |
| Infra | Docker Compose, Nginx, AWS EC2, GitHub Actions |
| 외부 연동 | 토스페이먼츠 결제 API (테스트 환경) |

## 폴더 구조

```
docs/     설계 문서
api/      Spring Boot 백엔드 (예정)
web/      React 백오피스·구매자 화면 (예정)
deploy/   docker-compose, Nginx (예정)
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
| [08. 개발 프로세스](docs/08-dev-process.md) | 브랜치·커밋·PR 규칙, CI/CD, 학습 기록 |
