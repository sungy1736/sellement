# 07. 프론트엔드 뼈대

| 항목 | 내용 |
|---|---|
| 이슈 | #10 React 프로젝트 생성 |
| 기준 문서 | 06-architecture.md 8절(프론트엔드 구조), 08-dev-process.md 9절(로컬 개발환경)·10절(코딩 규칙) |
| 작성 | 설명은 Claude, "헷갈렸던 것"은 직접 |

## 한 줄 요약

`web/`에 React 앱을 만들었다. 브라우저는 **Vite 개발 서버(5173)** 하나만 상대하고, `/api`·`/actuator` 요청은 Vite가 **백엔드로 대신 넘긴다(프록시)**. 그래서 프론트와 백엔드가 같은 주소처럼 보여서 세션·CSRF 쿠키가 그대로 오간다.

---

## 1. 요청이 가는 길

```
브라우저  http://localhost:5173/shop
   │  ① 화면 파일(html, js) 요청 → Vite가 직접 준다
   │  ② GET /actuator/health (화면 코드가 보냄)
   ▼
Vite 개발 서버 (5173)   vite.config.ts의 proxy: '/actuator' → API_PROXY_TARGET
   │
   ▼
Spring Boot (8080 또는 8081)   TraceIdFilter → Security → Actuator → {"status":"UP"}
```

| 프록시가 없으면 | 프록시가 있으면 |
|---|---|
| 화면은 5173, API는 8081 → 브라우저가 **다른 사이트**로 본다 | 둘 다 5173 → **같은 사이트** |
| 백엔드에 CORS 설정이 필요하고, 세션 쿠키를 보내려면 추가 설정이 필요하다 | 아무 설정 없이 쿠키가 오간다 |

배포 때는 Nginx가 같은 일(`/api` → 백엔드)을 한다 (M5).

---

## 2. 코드 한 줄씩

### vite.config.ts

```ts
export default defineConfig(({ mode }) => {
  const env = loadEnv(mode, process.cwd(), '')                          // web/.env.local 등을 읽는다
  const apiTarget = env.API_PROXY_TARGET || 'http://localhost:8080'     // 없으면 8080
  return {
    plugins: [react()],
    server: {
      proxy: { '/api': apiTarget, '/actuator': apiTarget },           // 이 주소로 시작하는 요청만 넘긴다
    },
  }
})
```

- 백엔드가 `api/.env`의 `SERVER_PORT`로 포트를 바꾸듯, 프론트는 `web/.env.local`의 `API_PROXY_TARGET`으로 맞춘다. 둘 다 커밋하지 않는다.

### main.tsx → App.tsx: 공급자로 감싸기

```tsx
// main.tsx
import 'antd/dist/reset.css'                       // 브라우저 기본 스타일 초기화 (Ant Design)
createRoot(document.getElementById('root')!).render(<StrictMode><App /></StrictMode>)

// app/App.tsx
<ConfigProvider locale={koKR}>                     // Ant Design 문구를 한국어로 (달력, 페이지 넘김 등)
  <AntApp>                                         // 알림창(message, notification)을 쓸 수 있게
    <QueryClientProvider client={queryClient}>     // 서버 상태 캐시를 앱 전체에
      <RouterProvider router={router} />           // 주소에 맞는 화면을 그린다
```

React에서 "앱 전체가 함께 쓰는 것"은 이렇게 맨 바깥에서 감싸 준다. Spring에서 빈을 등록해 두고 어디서든 주입받는 것과 비슷하다.

### app/router.tsx: 주소 → 화면

```tsx
createBrowserRouter([
  { path: '/', element: <Navigate to="/shop" replace /> },          // 첫 주소는 쇼핑몰로
  {
    path: '/shop',
    element: <ShopLayout />,                                         // 틀(위 메뉴)
    children: [{ index: true, element: <ShopHomePage /> }],          // 틀의 <Outlet /> 자리에 들어갈 내용
  },
  { path: '/admin', element: <AdminLayout />, children: [{ index: true, element: <AdminHomePage /> }] },
  { path: '*', element: <NotFoundPage /> },                          // 나머지 전부 404
])
```

**레이아웃과 `Outlet`:** 레이아웃은 메뉴 같은 바뀌지 않는 틀이고, `<Outlet />`은 "자식 주소의 화면이 들어갈 구멍"이다. M3에서 `/shop/cart`를 추가하면 `children`에 한 줄만 넣으면 된다.

### shared/api/http.ts: 서버 호출 한 곳

```ts
export const http = axios.create({
  timeout: 10_000,
  xsrfCookieName: 'XSRF-TOKEN',          // 서버가 준 CSRF 쿠키 이름
  xsrfHeaderName: 'X-XSRF-TOKEN',        // 상태를 바꾸는 요청(POST 등)에 이 헤더로 붙여 보낸다
})

http.interceptors.response.use(
  (response) => response,                // 성공은 그대로
  (error) => {                           // 실패는 ProblemDetail → ApiError로 바꿔 던진다
    if (!error.response) return Promise.reject(new ApiError(0, '서버에 연결할 수 없습니다.'))
    const problem = error.response.data
    return Promise.reject(new ApiError(error.response.status, problem?.detail ?? '…', problem))
  },
)
```

| 백엔드 (#7) | 프론트 |
|---|---|
| `GlobalExceptionHandler`가 모든 예외를 ProblemDetail로 | 인터셉터가 모든 실패를 `ApiError`로 |
| `code`, `traceId`, `errors` | `error.code`, `error.traceId`, `error.fieldErrors` |
| `detail` | `error.message` → 화면에 그대로 보여 준다 |

양쪽 모두 "에러 처리를 한 곳에 모은다"는 같은 생각이다.

### shared/api/useServerHealth.ts: 서버 호출 훅의 기본 모양

```ts
export function useServerHealth() {
  return useQuery({
    queryKey: ['server-health'],                                          // 캐시 이름
    queryFn: async () => (await http.get<Health>('/actuator/health')).data, // 실제 호출
  })
}
```

```tsx
// 쓰는 쪽 (ServerStatus.tsx)
const { data, isPending, error } = useServerHealth()   // 불러오는 중 / 결과 / 에러를 알아서 관리
```

- 화면 코드는 axios를 직접 부르지 않고 **훅만 쓴다** (코딩 규칙). M3의 `useProducts()`, `useCart()`도 같은 모양이다.
- `queryClient.ts`: 4xx는 다시 해도 같으니 재시도하지 않고, 네트워크·5xx만 1번 재시도한다.

---

## 3. 눈으로 확인

**실행:** 백엔드 bootRun ([01 문서](01-boot-project-setup.md) 9.7) → `web/`에서 `npm install` → 백엔드가 8081이면 `web/.env.example`을 `web/.env.local`로 복사하고 포트를 8081로 → `npm run dev`

| 확인 | 어디서 | 기대 |
|---|---|---|
| 첫 주소 | `http://localhost:5173/` | `/shop`으로 바뀌고, 위쪽 메뉴의 쇼핑몰 화면 |
| 백엔드 연결 | 같은 화면 | 초록색 "백엔드 연결됨 (UP)" |
| 프록시 | F12 → Network → `health` | 요청 주소가 `localhost:5173/actuator/health`(백엔드 포트가 아님), 응답 헤더에 `X-Trace-Id` (#8) |
| 백오피스 | `http://localhost:5173/admin` | 왼쪽 메뉴의 백오피스 화면 |
| 없는 주소 | `http://localhost:5173/abc` | 404 화면 |
| 백엔드를 끄면 | 백엔드 중지 → 새로고침 | 빨간 "백엔드 연결 실패" |

---

## 4. 구현하면서 찾은 것

| 처음 생각 | 실제 | 처리 |
|---|---|---|
| ESLint + Prettier (이슈 체크리스트) | Vite 템플릿(create-vite 9)이 ESLint 대신 **oxlint**를 기본으로 준다. ESLint 규칙과 호환되고 훨씬 빠르다 | oxlint + Prettier. 개발 프로세스 문서 코딩 규칙 고침 |
| 문서의 Node 22 LTS | 22·24 모두 동작 | "22 이상"으로, `package.json`의 `engines`에 적음 |
| 빌드가 조용히 끝난다 | Ant Design 때문에 JS 파일이 500KB를 넘는다는 경고 | 지금은 둔다. 화면이 늘면 페이지별로 나눠 불러온다(lazy) |
| "커밋 전에 자동 실행" (문서) | 자동 실행 도구(husky 등)는 없다 | 커밋 전에 직접 `npm run format`, `lint`. PR에서는 CI(#11)가 검사 |

---

## 5. 기억할 것

1. **개발 때는 Vite 프록시, 배포 때는 Nginx가 "같은 주소"를 만든다.** 그래서 세션·CSRF 쿠키 설정이 단순하다.
2. **에러는 인터셉터 한 곳, 서버 호출은 훅으로만.** 백엔드의 `GlobalExceptionHandler`와 같은 생각이다.

---

## 헷갈렸던 것 (직접 작성)

-
