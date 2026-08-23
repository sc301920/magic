import { useCallback, useEffect, useRef, useState } from 'react'
import { adminApi } from '@/api/admin'
import type { AdminBadges } from '@/types/admin'
import { ADMIN_BADGES_CHANGED } from '@/utils/feedbackPending'

export const EMPTY_ADMIN_BADGES: AdminBadges = {
  feedbacksOpen: 0,
  photosPending: 0,
}

const POLL_MS = 15_000

/**
 * 统一拉取管理端侧边栏角标：启动时、定时、窗口切回前台、手动事件。
 * 后续新增红点只需扩展 AdminBadges / 后端 /badges。
 */
export function useAdminBadges(pollMs = POLL_MS) {
  const [badges, setBadges] = useState<AdminBadges>(EMPTY_ADMIN_BADGES)
  const inFlight = useRef(false)

  const refresh = useCallback(async () => {
    if (inFlight.current) return
    inFlight.current = true
    try {
      const data = await adminApi.getBadges()
      setBadges({
        feedbacksOpen: Number(data.feedbacksOpen) || 0,
        photosPending: Number(data.photosPending) || 0,
      })
    } catch {
      // 角标失败不影响后台使用
    } finally {
      inFlight.current = false
    }
  }, [])

  useEffect(() => {
    void refresh()

    const timer = window.setInterval(() => {
      if (document.visibilityState === 'visible') {
        void refresh()
      }
    }, pollMs)

    const onVisible = () => {
      if (document.visibilityState === 'visible') {
        void refresh()
      }
    }
    const onFocus = () => {
      void refresh()
    }
    const onChanged = () => {
      void refresh()
    }

    document.addEventListener('visibilitychange', onVisible)
    window.addEventListener('focus', onFocus)
    window.addEventListener(ADMIN_BADGES_CHANGED, onChanged)

    return () => {
      window.clearInterval(timer)
      document.removeEventListener('visibilitychange', onVisible)
      window.removeEventListener('focus', onFocus)
      window.removeEventListener(ADMIN_BADGES_CHANGED, onChanged)
    }
  }, [pollMs, refresh])

  return { badges, refreshBadges: refresh }
}
