import { useEffect, useState } from 'react'

const WAVE_BARS = [0.35, 0.55, 0.8, 0.45, 0.95, 0.6, 0.75, 0.4, 0.88, 0.52, 0.7, 0.38]

export function AiStory() {
  const [t, setT] = useState(0)

  useEffect(() => {
    const id = window.setInterval(() => setT((v) => v + 0.08), 80)
    return () => window.clearInterval(id)
  }, [])

  return (
    <section className="section section-muted" id="voice">
      <div className="container">
        <header className="section-head center">
          <h2>说一句，点亮一座城市</h2>
          <p>语音打卡记录行程，AI 自动整理城市、日期与同行人，无需手动输入。</p>
        </header>

        <div className="voice-checkin">
          <div className="voice-phone">
            <div className="voice-phone-bar">
              <span className="voice-phone-title">AI 旅行助手</span>
            </div>

            <div className="voice-listen">
              <p className="voice-listen-status">正在聆听...</p>
              <p className="voice-listen-hint">说说你去过哪座城市，AI 帮你点亮足迹</p>

              <div className="voice-wave" aria-hidden>
                {WAVE_BARS.map((base, i) => {
                  const h = 18 + Math.sin(t + i * 0.7) * 16 * base + base * 10
                  return <span key={i} style={{ height: `${Math.max(10, h)}px` }} />
                })}
              </div>

              <div className="voice-transcript">
                <span className="voice-transcript-label">识别内容</span>
                <p>上周去了杭州西湖，和阿宁待了三天，烟雨里走过白堤。</p>
              </div>

              <button type="button" className="voice-finish-btn">
                结束录音
              </button>
            </div>
          </div>

          <div className="voice-result">
            <div className="voice-result-icon" aria-hidden>
              ✦
            </div>
            <h3>确认旅程信息</h3>
            <p className="voice-result-desc">基于您的语音记录，我们整理了以下内容</p>

            <div className="voice-fields">
              <div className="voice-field">
                <span>城市</span>
                <strong>杭州</strong>
              </div>
              <div className="voice-field">
                <span>出行日期</span>
                <strong>2024.04.12 — 04.15</strong>
              </div>
              <div className="voice-field">
                <span>同行人</span>
                <strong>阿宁</strong>
              </div>
              <div className="voice-field">
                <span>旅行随感</span>
                <strong>烟雨里走过白堤</strong>
              </div>
            </div>

            <button type="button" className="btn btn-primary voice-confirm-btn">
              确认点亮
            </button>
          </div>
        </div>
      </div>
    </section>
  )
}
