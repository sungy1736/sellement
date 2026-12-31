import { Layout, Menu, Typography } from 'antd'
import { Link, Outlet, useLocation } from 'react-router'

const { Sider, Header, Content } = Layout

/** 백오피스 화면 틀: 왼쪽 메뉴 + 오른쪽 내용 (docs/07-screens.md 메뉴 구조) */
export function AdminLayout() {
  const { pathname } = useLocation()

  return (
    <Layout style={{ minHeight: '100vh' }}>
      <Sider width={220}>
        <div style={{ color: '#fff', fontWeight: 700, fontSize: 18, padding: 16 }}>
          Sellement 백오피스
        </div>
        <Menu
          theme="dark"
          mode="inline"
          selectedKeys={[pathname]}
          items={[{ key: '/admin', label: <Link to="/admin">대시보드</Link> }]}
        />
      </Sider>
      <Layout>
        <Header style={{ background: '#fff', paddingInline: 24 }}>
          <Typography.Text type="secondary">정산 관리</Typography.Text>
        </Header>
        <Content style={{ padding: 24 }}>
          <Outlet />
        </Content>
      </Layout>
    </Layout>
  )
}
