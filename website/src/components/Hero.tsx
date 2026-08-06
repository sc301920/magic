import { PhoneMockup } from './PhoneMockup'

export function Hero() {
  return (
    <section className="hero" id="top">
      <div className="hero-atmosphere" aria-hidden />
      <div className="container hero-grid">
        <div className="hero-copy">
          <p className="brand-mark">自游记</p>
          <p className="eyebrow">城市足迹 × 旅行回忆</p>
          <h1>把走过的城市，写成自己的旅行地图</h1>
          <p className="lead">
            点亮足迹、写下随感、录下语音、收藏精彩瞬间。AI 还能根据你的足迹，推荐下一站目的地。
          </p>
          <div className="hero-actions" id="download">
            <a className="btn btn-primary" href="#download">
              <span className="icon-download" aria-hidden />
              下载自游记
            </a>
            <a className="btn btn-ghost" href="#features">
              <span className="icon-play" aria-hidden />
              了解功能
            </a>
          </div>
        </div>
        <div className="hero-visual">
          <PhoneMockup />
        </div>
      </div>
    </section>
  )
}
