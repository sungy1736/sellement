import { Typography } from 'antd'
import { ServerStatus } from '../../shared/components/ServerStatus'

/** 백오피스 첫 화면. 대시보드(BO-01)는 M4에서 만든다 */
export function AdminHomePage() {
  return (
    <>
      <Typography.Title level={3}>대시보드</Typography.Title>
      <Typography.Paragraph type="secondary">대시보드는 M4에서 만듭니다.</Typography.Paragraph>
      <ServerStatus />
    </>
  )
}
