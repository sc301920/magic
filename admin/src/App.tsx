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
import WishlistPage from '@/pages/WishlistPage'
import LogsPage from '@/pages/LogsPage'
import RolesPage from '@/pages/RolesPage'
import VersionsPage from '@/pages/VersionsPage'
import PostcardsPage from '@/pages/PostcardsPage'
import AchievementsPage from '@/pages/AchievementsPage'
import StatsPage from '@/pages/StatsPage'
import PermissionsPage from '@/pages/PermissionsPage'
import UserDetailPage from '@/pages/UserDetailPage'
import SmsPage from '@/pages/SmsPage'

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
          <Route path="users/:id" element={<UserDetailPage />} />
          <Route path="orders" element={<OrdersPage />} />
          <Route path="help" element={<HelpPage />} />
          <Route path="feedbacks" element={<FeedbacksPage />} />
          <Route path="plans" element={<PlansPage />} />
          <Route path="photos" element={<PhotosPage />} />
          <Route path="travels" element={<TravelsPage />} />
          <Route path="wishlist" element={<WishlistPage />} />
          <Route path="stats" element={<StatsPage />} />
          <Route path="postcards" element={<PostcardsPage />} />
          <Route path="achievements" element={<AchievementsPage />} />
          <Route path="system/roles" element={<RolesPage />} />
          <Route path="system/permissions" element={<PermissionsPage />} />
          <Route path="system/versions" element={<VersionsPage />} />
          <Route path="system/logs" element={<LogsPage />} />
          <Route path="system/sms" element={<SmsPage />} />
          <Route path="logs" element={<Navigate to="/system/logs" replace />} />
        </Route>
        <Route path="*" element={<Navigate to="/" replace />} />
      </Routes>
    </BrowserRouter>
  )
}
