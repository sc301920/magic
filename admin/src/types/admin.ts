export interface PageResponse<T> {
  items: T[]
  page: number
  size: number
  total: number
  totalPages: number
}

export interface AdminUserBrief {
  id: string
  phone: string
  displayName: string
  role: string
}

export interface AdminLoginResponse {
  accessToken: string
  expiresIn: number
  admin: AdminUserBrief
}

export interface AdminUserItem {
  id: string
  phone?: string
  displayName?: string
  avatarUrl?: string
  email?: string
  role: string
  disabled: boolean
  registrationCompleted: boolean
  guest: boolean
  createdAt?: string
  pendingDeletionAt?: string
  cityCount?: number
  level?: number
  levelTitle?: string
  subscriptionTier?: string
}

export interface AdminOrderItem {
  id: string
  userId: string
  userName?: string
  userPhone?: string
  tier: string
  billingCycle?: string
  amountCents: number
  currency: string
  paymentChannel?: string
  status: string
  paidAt?: string
  createdAt?: string
}

export interface HelpArticleItem {
  id: string
  section: string
  question: string
  answer: string
  sortOrder: number
  published: boolean
  createdAt?: string
  updatedAt?: string
}

export interface AdminFeedbackItem {
  id: string
  userId: string
  userName?: string
  userPhone?: string
  content: string
  status: string
  reply?: string
  repliedAt?: string
  createdAt?: string
}

export interface AdminPlanItem {
  tier: string
  name: string
  tagline?: string
  yearlyPriceCents: number
  monthlyPriceCents: number
  originalYearlyPriceCents?: number
  maxAlbums?: number
  maxPhotosPerLocation?: number
  cloudBackup: boolean
  posterTemplates: number
  aiTravelSummary: boolean
  collaborationMapMembers?: number
  supportsTrial: boolean
  trialDays: number
  active: boolean
}

export interface AdminPhotoItem {
  id: string
  userId: string
  userName?: string
  locationId: string
  locationName?: string
  moderationStatus: string
  moderationReason?: string
  moderationRiskLevel?: string
  mimeType?: string
  width?: number
  height?: number
  previewUrl: string
  createdAt?: string
}

export interface AdminTravelItem {
  id: string
  userId: string
  userName?: string
  userPhone?: string
  name: string
  status: string
  visitStartDate?: string
  visitEndDate?: string
  thought?: string
  moderationStatus?: string
  createdAt?: string
}
