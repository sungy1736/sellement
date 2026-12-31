import { QueryClientProvider } from '@tanstack/react-query'
import { App as AntApp, ConfigProvider } from 'antd'
import koKR from 'antd/locale/ko_KR'
import { RouterProvider } from 'react-router'
import { queryClient } from './queryClient'
import { router } from './router'

/** 앱 전체를 감싸는 공급자들: 화면 문구(한국어) → 서버 상태 캐시 → 라우터 */
export function App() {
  return (
    <ConfigProvider locale={koKR}>
      <AntApp>
        <QueryClientProvider client={queryClient}>
          <RouterProvider router={router} />
        </QueryClientProvider>
      </AntApp>
    </ConfigProvider>
  )
}
