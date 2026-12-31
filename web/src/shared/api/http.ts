import axios, { AxiosError } from 'axios'
import type { FieldError, ProblemDetail } from './types'

/** 서버 호출이 실패했을 때 화면에서 쓰는 에러. ProblemDetail에서 필요한 것만 꺼내 둔다 */
export class ApiError extends Error {
  readonly status: number
  readonly code: string | undefined
  readonly traceId: string | undefined
  readonly fieldErrors: FieldError[]

  constructor(status: number, message: string, problem?: ProblemDetail) {
    super(message)
    this.name = 'ApiError'
    this.status = status
    this.code = problem?.code
    this.traceId = problem?.traceId
    this.fieldErrors = problem?.errors ?? []
  }
}

/**
 * 모든 API 호출이 쓰는 axios 인스턴스. 화면 코드는 이것을 직접 부르지 않고 TanStack Query 훅에서만 쓴다
 * (docs/08-dev-process.md 코딩 규칙).
 */
export const http = axios.create({
  // 같은 주소(개발 때는 Vite 프록시, 배포 때는 Nginx)로 보내므로 baseURL을 비워 둔다
  timeout: 10_000,
  // CSRF: 서버가 준 XSRF-TOKEN 쿠키 값을 상태를 바꾸는 요청의 X-XSRF-TOKEN 헤더로 보낸다 (docs/05-api.md 1절)
  xsrfCookieName: 'XSRF-TOKEN',
  xsrfHeaderName: 'X-XSRF-TOKEN',
})

// 응답이 실패하면 ProblemDetail을 ApiError로 바꿔서 던진다. 화면은 error.message만 보여 주면 된다
http.interceptors.response.use(
  (response) => response,
  (error: AxiosError<ProblemDetail>) => {
    const response = error.response
    if (!response) {
      return Promise.reject(new ApiError(0, '서버에 연결할 수 없습니다.'))
    }
    // 401(로그인 필요)도 일단 ApiError로 넘긴다. 로그인 화면으로 보내는 처리는 M3 auth에서 넣는다
    const problem = response.data
    const message = problem?.detail ?? '요청을 처리하지 못했습니다.'
    return Promise.reject(new ApiError(response.status, message, problem))
  },
)
