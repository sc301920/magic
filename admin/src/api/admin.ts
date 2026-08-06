import { http } from './http'
import type {
  AdminFeedbackItem,
  AdminLoginResponse,
  AdminOrderItem,
  AdminPhotoItem,
  AdminPlanItem,
  AdminTravelItem,
  AdminUserItem,
  HelpArticleItem,
  PageResponse,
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

  listUsers(params: { keyword?: string; role?: string; page?: number; size?: number }) {
    return http
      .get<PageResponse<AdminUserItem>>('/v1/admin/users', { params })
      .then((r) => r.data)
  },

  updateUser(id: string, body: { displayName?: string; role?: string; disabled?: boolean }) {
    return http.put<AdminUserItem>(`/v1/admin/users/${id}`, body).then((r) => r.data)
  },

  listOrders(params: { keyword?: string; status?: string; page?: number; size?: number }) {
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

  listPhotos(params: { keyword?: string; status?: string; page?: number; size?: number }) {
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
}

export function money(cents?: number) {
  return `¥${((cents || 0) / 100).toFixed(2)}`
}
