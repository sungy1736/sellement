import { Layout, Menu } from 'antd'
import { Link, Outlet, useLocation } from 'react-router'

const { Header, Content, Footer } = Layout

/** 구매자 화면 틀: 위쪽 메뉴 + 가운데 내용. 내용은 Outlet 자리에 주소별 페이지가 들어온다 */
export function ShopLayout() {
  const { pathname } = useLocation()

  return (
    <Layout style={{ minHeight: '100vh' }}>
      <Header style={{ display: 'flex', alignItems: 'center', gap: 24 }}>
        <Link to="/shop" style={{ color: '#fff', fontWeight: 700, fontSize: 18 }}>
          Sellement
        </Link>
        <Menu
          theme="dark"
          mode="horizontal"
          selectedKeys={[pathname]}
          items={[{ key: '/shop', label: <Link to="/shop">상품</Link> }]}
          style={{ flex: 1 }}
        />
      </Header>
      <Content style={{ padding: 24, maxWidth: 1080, width: '100%', margin: '0 auto' }}>
        <Outlet />
      </Content>
      <Footer style={{ textAlign: 'center' }}>Sellement</Footer>
    </Layout>
  )
}
