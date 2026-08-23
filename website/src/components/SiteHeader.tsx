import { useEffect, useState } from 'react'

const links = [
  { href: '#features', label: '功能介绍' },
  { href: '#recommend', label: 'AI 推荐' },
  { href: '#voice', label: '语音打卡' },
  { href: '#about', label: '关于我们' },
]

export function SiteHeader() {
  const [scrolled, setScrolled] = useState(false)

  useEffect(() => {
    const onScroll = () => setScrolled(window.scrollY > 12)
    onScroll()
    window.addEventListener('scroll', onScroll, { passive: true })
    return () => window.removeEventListener('scroll', onScroll)
  }, [])

  return (
    <header className={`site-header ${scrolled ? 'is-scrolled' : ''}`}>
      <div className="container header-inner">
        <a className="brand" href="#top">
          <img className="brand-logo" src="/app_icon.png" alt="" width={36} height={36} />
          <span>自游记</span>
        </a>
        <nav className="nav" aria-label="主导航">
          {links.map((l) => (
            <a key={l.href} href={l.href}>
              {l.label}
            </a>
          ))}
        </nav>
      </div>
    </header>
  )
}
