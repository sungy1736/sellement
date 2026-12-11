import { Alert, Spin } from 'antd'
import { useServerHealth } from '../api/useServerHealth'

/** 백엔드 연결 상태 표시 (개발 확인용) */
export function ServerStatus() {
  const { data, isPending, error } = useServerHealth()

  if (isPending) return <Spin />
  if (error)
    return <Alert type="error" showIcon title="백엔드 연결 실패" description={error.message} />
  return <Alert type="success" showIcon title={`백엔드 연결됨 (${data.status})`} />
}
