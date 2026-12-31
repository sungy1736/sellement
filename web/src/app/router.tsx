import { createBrowserRouter, Navigate } from 'react-router'
import { AdminHomePage } from '../admin/dashboard/AdminHomePage'
import { ShopHomePage } from '../shop/home/ShopHomePage'
import { AdminLayout } from './layouts/AdminLayout'
import { ShopLayout } from './layouts/ShopLayout'
import { NotFoundPage } from './NotFoundPage'

/**
 * 주소 → 화면. 구매자는 /shop, 백오피스는 /admin (docs/06-architecture.md 8절).
 * 화면 목록은 docs/07-screens.md. 화면은 M3부터 기능별로 추가한다.
 */
export const router = createBrowserRouter([
  { path: '/', element: <Navigate to="/shop" replace /> },
  {
    path: '/shop',
    element: <ShopLayout />,
    children: [{ index: true, element: <ShopHomePage /> }],
  },
  {
    path: '/admin',
    element: <AdminLayout />,
    children: [{ index: true, element: <AdminHomePage /> }],
  },
  { path: '*', element: <NotFoundPage /> },
])
