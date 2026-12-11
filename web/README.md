# Sellement Web

구매자 화면(`/shop`)과 백오피스(`/admin`)를 하나의 React 앱으로 만든다.
설계: [docs/06-architecture.md](../docs/06-architecture.md) 8절, 화면 목록: [docs/07-screens.md](../docs/07-screens.md)

## 실행

```bash
npm install
cp .env.example .env.local   # 백엔드가 8080이 아닐 때만. API_PROXY_TARGET 포트를 맞춘다
npm run dev                  # http://localhost:5173
```

백엔드(`api/`)를 먼저 띄운다. 첫 화면에 "백엔드 연결됨 (UP)"이 보이면 프록시까지 이어진 것이다.

| 명령             | 하는 일                                          |
| ---------------- | ------------------------------------------------ |
| `npm run dev`    | 개발 서버. `/api`, `/actuator`는 백엔드로 프록시 |
| `npm run build`  | 타입 검사 + 배포용 파일(`dist/`)                 |
| `npm run lint`   | oxlint                                           |
| `npm run format` | Prettier                                         |

## 폴더

```
src
├ main.tsx         시작점
├ app              App(공급자), router, queryClient, 레이아웃(ShopLayout, AdminLayout)
├ shared
│  ├ api           axios 인스턴스(http.ts, ApiError), ProblemDetail 타입, 서버 호출 훅
│  └ components    공통 컴포넌트
├ shop             /shop/*  구매자
└ admin            /admin/* 백오피스
```

## 규칙

- API 호출은 TanStack Query 훅(`useXxx.ts`)으로만 한다. 컴포넌트에서 axios를 직접 부르지 않는다
- `any` 금지. API 응답 타입을 정의해 쓴다
- 컴포넌트 `PascalCase.tsx`, 훅 `useCamelCase.ts`
