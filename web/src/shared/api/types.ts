/**
 * 서버 에러 응답 모양: ProblemDetail(RFC 9457) + code (docs/05-api.md 1.4절).
 * 백엔드 GlobalExceptionHandler가 만든다.
 */
export interface ProblemDetail {
  status: number
  title?: string
  detail?: string
  instance?: string
  /** 업무 에러 코드. 화면은 이 값으로 분기한다 (예: OUT_OF_STOCK) */
  code?: string
  /** 요청 추적 ID. 문의할 때 이 값으로 서버 로그를 찾는다 */
  traceId?: string
  /** 입력값 검증 실패(400)일 때만 */
  errors?: FieldError[]
}

export interface FieldError {
  field: string
  message: string | null
}
