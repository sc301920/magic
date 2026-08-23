import { AppleIcon, AndroidIcon } from './PlatformIcons'
import { showComingSoon } from '../utils/download'

export function Hero() {
  return (
    <section className="hero" id="top">
      <div className="container">
        <div className="hero-panel">
          <div className="hero-copy">
            <p className="brand-mark">自游记</p>
            <p className="eyebrow">城市足迹 · 旅行回忆</p>
            <h1>走过的地方，都是你的故事</h1>
            <div className="hero-actions" id="download">
              <button type="button" className="btn btn-primary" onClick={showComingSoon}>
                <AppleIcon />
                iOS 下载
              </button>
              <button type="button" className="btn btn-ghost" onClick={showComingSoon}>
                <AndroidIcon />
                安卓下载
              </button>
            </div>
          </div>
          <div className="hero-visual">
            <img className="hero-skyline" src="/hero-skyline-v2.png" alt="中国城市天际线" />
          </div>
        </div>
      </div>
    </section>
  )
}
