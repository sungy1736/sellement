import { Button, Result } from 'antd'
import { Link } from 'react-router'

export function NotFoundPage() {
  return (
    <Result
      status="404"
      title="404"
      subTitle="없는 페이지입니다."
      extra={
        <Link to="/shop">
          <Button type="primary">쇼핑몰로</Button>
        </Link>
      }
    />
  )
}
