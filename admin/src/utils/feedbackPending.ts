/** 管理端侧边栏角标变化事件（操作后可立即刷新，不必等轮询）。 */
export const ADMIN_BADGES_CHANGED = 'admin:badges-changed'

export function notifyAdminBadgesChanged() {
  window.dispatchEvent(new Event(ADMIN_BADGES_CHANGED))
}

/** @deprecated 使用 notifyAdminBadgesChanged */
export const FEEDBACK_PENDING_CHANGED = ADMIN_BADGES_CHANGED

/** @deprecated 使用 notifyAdminBadgesChanged */
export function notifyFeedbackPendingChanged() {
  notifyAdminBadgesChanged()
}
