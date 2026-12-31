import { QueryClient } from '@tanstack/react-query'
import { ApiError } from '../shared/api/http'

/** 서버 상태 캐시. 조회 결과를 기억해 두고, 같은 요청을 여러 화면이 나눠 쓴다 */
export const queryClient = new QueryClient({
  defaultOptions: {
    queries: {
      // 4xx(입력·권한 문제)는 다시 해도 같으니 재시도하지 않는다. 그 외(네트워크, 5xx)는 1번만
      retry: (failureCount, error) =>
        !(error instanceof ApiError && error.status < 500) && failureCount < 1,
      refetchOnWindowFocus: false,
    },
  },
})
