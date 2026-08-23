import { http } from './http'
import type {
  AdminFeedbackItem,
  AdminLoginResponse,
  AdminOrderItem,
  AdminPhotoItem,
  AdminPlanItem,
  AdminRequestLogItem,
  AdminRoleItem,
  AdminTravelItem,
  AdminUserItem,
  AdminWishlistItem,
  AdminSmsOtpItem,
  AdminSmsSendLogItem,
  AdminBadges,
  ExtendSubscriptionResponse,
  HelpArticleItem,
  PageResponse,
  RoutePermissionItem,
  ClientVersionItem,
  AchievementItem,
  AdminPostcardQuotaItem,
  RevenueStatsResponse,
} from '@/types/admin'

export const adminApi = {
  login(phone: string, password: string, countryCode = 'CN') {
    return http
      .post<AdminLoginResponse>('/v1/admin/auth/login', {
        phone,
        password,
        countryCode,
      })
      .then((r) => r.data)
  },

  listUsers(params: {
    keyword?: string
    role?: string
    appOnly?: boolean
    platform?: string
    page?: number
    size?: number
  }) {
    return http
      .get<PageResponse<AdminUserItem>>('/v1/admin/users', { params })
      .then((r) => r.data)
  },

  getUser(id: string) {
    return http.get<AdminUserItem>(`/v1/admin/users/${id}`).then((r) => r.data)
  },

  updateUser(id: string, body: { displayName?: string; role?: string; disabled?: boolean }) {
    return http.put<AdminUserItem>(`/v1/admin/users/${id}`, body).then((r) => r.data)
  },

  resetUserPassword(id: string, newPassword: string) {
    return http
      .post<AdminUserItem>(`/v1/admin/users/${id}/password`, { newPassword })
      .then((r) => r.data)
  },

  listSmsOtps(params: { phone?: string; purpose?: string; page?: number; size?: number }) {
    return http
      .get<PageResponse<AdminSmsOtpItem>>('/v1/admin/sms/otps', { params })
      .then((r) => r.data)
  },

  listSmsLogs(params: {
    phone?: string
    purpose?: string
    success?: boolean
    page?: number
    size?: number
  }) {
    return http
      .get<PageResponse<AdminSmsSendLogItem>>('/v1/admin/sms/logs', { params })
      .then((r) => r.data)
  },

  listOrders(params: {
    userId?: string
    keyword?: string
    status?: string
    page?: number
    size?: number
  }) {
    return http
      .get<PageResponse<AdminOrderItem>>('/v1/admin/orders', { params })
      .then((r) => r.data)
  },

  listHelp() {
    return http.get<HelpArticleItem[]>('/v1/admin/help').then((r) => r.data)
  },

  createHelp(body: {
    section: string
    question: string
    answer: string
    sortOrder?: number
    published?: boolean
  }) {
    return http.post<HelpArticleItem>('/v1/admin/help', body).then((r) => r.data)
  },

  updateHelp(
    id: string,
    body: {
      section: string
      question: string
      answer: string
      sortOrder?: number
      published?: boolean
    },
  ) {
    return http.put<HelpArticleItem>(`/v1/admin/help/${id}`, body).then((r) => r.data)
  },

  deleteHelp(id: string) {
    return http.delete(`/v1/admin/help/${id}`)
  },

  listFeedbacks(params: { keyword?: string; status?: string; page?: number; size?: number }) {
    return http
      .get<PageResponse<AdminFeedbackItem>>('/v1/admin/feedbacks', { params })
      .then((r) => r.data)
  },

  getBadges() {
    return http.get<AdminBadges>('/v1/admin/badges').then((r) => r.data)
  },

  replyFeedback(id: string, reply: string) {
    return http
      .post<AdminFeedbackItem>(`/v1/admin/feedbacks/${id}/reply`, { reply })
      .then((r) => r.data)
  },

  listPlans() {
    return http.get<AdminPlanItem[]>('/v1/admin/plans').then((r) => r.data)
  },

  updatePlan(tier: string, body: Partial<AdminPlanItem>) {
    return http.put<AdminPlanItem>(`/v1/admin/plans/${tier}`, body).then((r) => r.data)
  },

  listPhotos(params: {
    userId?: string
    keyword?: string
    status?: string
    page?: number
    size?: number
  }) {
    return http
      .get<PageResponse<AdminPhotoItem>>('/v1/admin/photos', { params })
      .then((r) => r.data)
  },

  moderatePhoto(id: string, status: string, reason?: string) {
    return http
      .post<AdminPhotoItem>(`/v1/admin/photos/${id}/moderate`, { status, reason })
      .then((r) => r.data)
  },

  listTravels(params: {
    keyword?: string
    status?: string
    userId?: string
    page?: number
    size?: number
  }) {
    return http
      .get<PageResponse<AdminTravelItem>>('/v1/admin/travels', { params })
      .then((r) => r.data)
  },

  listWishlist(params: { userId?: string; keyword?: string; page?: number; size?: number }) {
    return http
      .get<PageResponse<AdminWishlistItem>>('/v1/admin/wishlist', { params })
      .then((r) => r.data)
  },

  deleteWishlist(id: string) {
    return http.delete(`/v1/admin/wishlist/${id}`)
  },

  listLogs(params: {
    method?: string
    path?: string
    statusCode?: number
    page?: number
    size?: number
  }) {
    return http
      .get<PageResponse<AdminRequestLogItem>>('/v1/admin/logs', { params })
      .then((r) => r.data)
  },

  listRoutePermissions() {
    return http.get<RoutePermissionItem[]>('/v1/admin/roles/permissions').then((r) => r.data)
  },

  listRoles() {
    return http.get<AdminRoleItem[]>('/v1/admin/roles').then((r) => r.data)
  },

  createRole(body: {
    code: string
    name: string
    description?: string
    permissions: string[]
  }) {
    return http.post<AdminRoleItem>('/v1/admin/roles', body).then((r) => r.data)
  },

  updateRole(
    id: string,
    body: { code: string; name: string; description?: string; permissions: string[] },
  ) {
    return http.put<AdminRoleItem>(`/v1/admin/roles/${id}`, body).then((r) => r.data)
  },

  deleteRole(id: string) {
    return http.delete(`/v1/admin/roles/${id}`)
  },

  refundOrder(id: string, reason?: string) {
    return http
      .post<AdminOrderItem>(`/v1/admin/orders/${id}/refund`, { reason })
      .then((r) => r.data)
  },

  extendSubscription(userId: string, days: number) {
    return http
      .post<ExtendSubscriptionResponse>(`/v1/admin/users/${userId}/subscription/extend`, { days })
      .then((r) => r.data)
  },

  listVersions(platform?: string) {
    return http
      .get<ClientVersionItem[]>('/v1/admin/versions', { params: { platform } })
      .then((r) => r.data)
  },

  createVersion(body: Partial<ClientVersionItem> & { platform: string; versionName: string; versionCode: number }) {
    return http.post<ClientVersionItem>('/v1/admin/versions', body).then((r) => r.data)
  },

  updateVersion(id: string, body: Partial<ClientVersionItem> & { platform: string; versionName: string; versionCode: number }) {
    return http.put<ClientVersionItem>(`/v1/admin/versions/${id}`, body).then((r) => r.data)
  },

  deleteVersion(id: string) {
    return http.delete(`/v1/admin/versions/${id}`)
  },

  listAchievements() {
    return http.get<AchievementItem[]>('/v1/admin/achievements').then((r) => r.data)
  },

  upsertAchievement(level: number, body: Omit<AchievementItem, 'updatedAt'>) {
    return http.put<AchievementItem>(`/v1/admin/achievements/${level}`, body).then((r) => r.data)
  },

  deleteAchievement(level: number) {
    return http.delete(`/v1/admin/achievements/${level}`)
  },

  resetAppAchievements() {
    return http.post<AchievementItem[]>('/v1/admin/achievements/reset-app').then((r) => r.data)
  },

  listPostcardQuota(params: { userId?: string; keyword?: string; page?: number; size?: number }) {
    return http
      .get<PageResponse<AdminPostcardQuotaItem>>('/v1/admin/postcard-quota', { params })
      .then((r) => r.data)
  },

  updatePostcardQuota(userId: string, usedCount: number) {
    return http
      .put<AdminPostcardQuotaItem>(`/v1/admin/users/${userId}/postcard-quota`, { usedCount })
      .then((r) => r.data)
  },

  revenueStats(months = 12, platform?: string) {
    return http
      .get<RevenueStatsResponse>('/v1/admin/stats/revenue', { params: { months, platform } })
      .then((r) => r.data)
  },
}

export function money(cents?: number) {
  return `¥${((cents || 0) / 100).toFixed(2)}`
}
