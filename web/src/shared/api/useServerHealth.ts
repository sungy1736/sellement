import { useQuery } from '@tanstack/react-query'
import { http } from './http'

interface Health {
  status: 'UP' | 'DOWN' | string
}

/**
 * 백엔드 상태 확인 (GET /actuator/health, 로그인 없이 열린 주소).
 * 프론트 → Vite 프록시 → 백엔드가 이어졌는지 보는 용도. 서버 호출 훅의 기본 모양이기도 하다
 */
export function useServerHealth() {
  return useQuery({
    queryKey: ['server-health'], // 캐시 이름. 같은 이름을 쓰는 화면끼리 결과를 나눠 쓴다
    queryFn: async () => (await http.get<Health>('/actuator/health')).data,
  })
}
