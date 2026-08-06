import { BrowserRouter, Navigate, Route, Routes } from 'react-router-dom'
import { isLoggedIn } from '@/auth/session'
import AdminLayout from '@/layouts/AdminLayout'
import LoginPage from '@/pages/LoginPage'
import UsersPage from '@/pages/UsersPage'
import OrdersPage from '@/pages/OrdersPage'
import HelpPage from '@/pages/HelpPage'
import FeedbacksPage from '@/pages/FeedbacksPage'
import PlansPage from '@/pages/PlansPage'
import PhotosPage from '@/pages/PhotosPage'
import TravelsPage from '@/pages/TravelsPage'

function RequireAuth({ children }: { children: React.ReactNode }) {
  if (!isLoggedIn()) {
    return <Navigate to="/login" replace />
  }
  return <>{children}</>
}

export default function App() {
  return (
    <BrowserRouter>
      <Routes>
        <Route path="/login" element={<LoginPage />} />
        <Route
          path="/"
          element={
            <RequireAuth>
              <AdminLayout />
            </RequireAuth>
          }
        >
          <Route index element={<Navigate to="/users" replace />} />
          <Route path="users" element={<UsersPage />} />
          <Route path="orders" element={<OrdersPage />} />
          <Route path="help" element={<HelpPage />} />
          <Route path="feedbacks" element={<FeedbacksPage />} />
          <Route path="plans" element={<PlansPage />} />
          <Route path="photos" element={<PhotosPage />} />
          <Route path="travels" element={<TravelsPage />} />
        </Route>
        <Route path="*" element={<Navigate to="/" replace />} />
      </Routes>
    </BrowserRouter>
  )
}
