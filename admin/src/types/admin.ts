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
  clientPlatform?: string
  hasPassword?: boolean
  passwordSetAt?: string
}

export interface AdminBadges {
  feedbacksOpen: number
  photosPending: number
}

export interface AdminSmsOtpItem {
  id: string
  phone?: string
  purpose?: string
  status: string
  code?: string
  attempts: number
  maxAttempts: number
  expiresAt?: string
  consumedAt?: string
  createdAt?: string
  deviceId?: string
}

export interface AdminSmsSendLogItem {
  id: string
  phone?: string
  purpose?: string
  success: boolean
  failureReason?: string
  captchaPassed: boolean
  otpRequestId?: string
  deviceId?: string
  createdAt?: string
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
  subscriptionPeriodStart?: string
  subscriptionPeriodEnd?: string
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

export interface AdminFeedbackMessage {
  id: string
  sender: string
  content: string
  createdAt?: string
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
  messages?: AdminFeedbackMessage[]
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

export interface AdminWishlistItem {
  id: string
  userId: string
  userName?: string
  userPhone?: string
  name: string
  thought?: string
  notes?: string
  createdAt?: string
}

export interface AdminRequestLogItem {
  id: string
  method: string
  path: string
  queryString?: string
  statusCode: number
  durationMs: number
  userId?: string
  clientIp?: string
  userAgent?: string
  createdAt?: string
}

export interface RoutePermissionItem {
  key: string
  label: string
}

export interface AdminRoleItem {
  id: string
  code: string
  name: string
  description?: string
  permissions: string[]
  systemRole: boolean
  createdAt?: string
  updatedAt?: string
}

export interface ExtendSubscriptionResponse {
  userId: string
  tier: string
  currentPeriodStart?: string
  previousPeriodEnd?: string
  currentPeriodEnd?: string
}

export interface ClientVersionItem {
  id: string
  platform: string
  versionName: string
  versionCode: number
  minSupportedCode?: number
  forceUpdate: boolean
  releaseNotes?: string
  downloadUrl?: string
  publishedAt?: string
  active: boolean
  createdAt?: string
  updatedAt?: string
}

export interface AchievementItem {
  level: number
  minCities: number
  title: string
  description?: string
  iconKey?: string
  milestone: boolean
  updatedAt?: string
}

export interface AdminPostcardQuotaItem {
  userId: string
  userName?: string
  userPhone?: string
  tier: string
  periodKey: string
  limit: number
  used: number
  remaining: number
  creditBalance: number
  totalRemaining: number
}

export interface RevenueCompareItem {
  period: string
  revenueCents: number
  orderCount: number
  momPct?: number | null
  yoyPct?: number | null
}

export interface RevenuePeriodItem {
  period: string
  revenueCents: number
  orderCount: number
  refundCount: number
  refundCents: number
}

export interface UserCompareItem {
  period: string
  newUserCount: number
  momPct?: number | null
  yoyPct?: number | null
}

export interface UserPeriodItem {
  period: string
  newUserCount: number
  appCount: number
  miniprogramCount: number
  webCount: number
  unknownCount: number
}

export interface PlatformCountItem {
  platform: string
  label: string
  count: number
}

export interface RevenueStatsResponse {
  revenueSummary: RevenueCompareItem
  userSummary: UserCompareItem
  revenuePeriods: RevenueCompareItem[]
  revenueDetails: RevenuePeriodItem[]
  userPeriods: UserCompareItem[]
  userDetails: UserPeriodItem[]
  platformBreakdown: PlatformCountItem[]
}
