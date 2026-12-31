import react from '@vitejs/plugin-react'
import { defineConfig, loadEnv } from 'vite'

// https://vite.dev/config/
export default defineConfig(({ mode }) => {
  // web/.env.local 등에서 값을 읽는다. 세 번째 인자 ''는 VITE_ 접두어가 없는 값도 읽겠다는 뜻
  const env = loadEnv(mode, process.cwd(), '')
  // 백엔드 주소. 기본은 8080, 다른 포트를 쓰면 web/.env.local에 API_PROXY_TARGET을 적는다
  const apiTarget = env.API_PROXY_TARGET || 'http://localhost:8080'

  return {
    plugins: [react()],
    server: {
      // 개발 서버(5173)로 온 /api, /actuator 요청을 백엔드로 넘긴다.
      // 브라우저 입장에서는 같은 주소라서 쿠키(세션·CSRF)가 그대로 오가고 CORS 설정이 필요 없다
      proxy: {
        '/api': apiTarget,
        '/actuator': apiTarget,
      },
    },
  }
})
