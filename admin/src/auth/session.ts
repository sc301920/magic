const TOKEN_KEY = 'magic_admin_token'
const USER_KEY = 'magic_admin_user'

export interface StoredAdmin {
  id: string
  phone: string
  displayName: string
  role: string
}

export function getToken(): string {
  return localStorage.getItem(TOKEN_KEY) || ''
}

export function setAuth(token: string, user: StoredAdmin) {
  localStorage.setItem(TOKEN_KEY, token)
  localStorage.setItem(USER_KEY, JSON.stringify(user))
}

export function clearAuth() {
  localStorage.removeItem(TOKEN_KEY)
  localStorage.removeItem(USER_KEY)
}

export function getStoredAdmin(): StoredAdmin | null {
  const raw = localStorage.getItem(USER_KEY)
  if (!raw) return null
  try {
    return JSON.parse(raw) as StoredAdmin
  } catch {
    return null
  }
}

export function isLoggedIn(): boolean {
  return Boolean(getToken())
}
