import { Typography } from 'antd'
import { ServerStatus } from '../../shared/components/ServerStatus'

/** 구매자 첫 화면. 상품 목록(BY-01)은 M3 catalog에서 만든다 */
export function ShopHomePage() {
  return (
    <>
      <Typography.Title level={3}>상품</Typography.Title>
      <Typography.Paragraph type="secondary">상품 목록은 M3에서 만듭니다.</Typography.Paragraph>
      <ServerStatus />
    </>
  )
}
