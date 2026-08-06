import { useEffect, useState } from 'react'

export function AiStory() {
  const [playing, setPlaying] = useState(false)
  const [progress, setProgress] = useState(18)

  useEffect(() => {
    if (!playing) return
    const timer = window.setInterval(() => {
      setProgress((p) => (p >= 96 ? 8 : p + 1.2))
    }, 180)
    return () => window.clearInterval(timer)
  }, [playing])

  return (
    <section className="section section-muted" id="voice">
      <div className="container">
        <header className="section-head center">
          <h2>用声音留下这段旅程</h2>
          <p>在城市详情里录下现场感言，把当时的语气与情绪一并收藏，随时回放。</p>
        </header>
        <div className="ai-card">
          <div className="ai-copy">
            <div className="tag-row">
              <span className="tag">语音记录</span>
              <span className="tag tag-soft">现场原声</span>
            </div>
            <h3>杭州的春天</h3>
            <blockquote>雾未散，湖面像一封还没拆开的信。</blockquote>
            <div className="audio-player">
              <button
                type="button"
                className="audio-play"
                aria-label={playing ? '暂停' : '播放'}
                onClick={() => setPlaying((v) => !v)}
              >
                {playing ? '❚❚' : '▶'}
              </button>
              <div className="audio-track">
                <div className="audio-bar" style={{ width: `${progress}%` }} />
              </div>
              <div className="audio-time">
                <span>0:{String(Math.floor(progress * 0.42)).padStart(2, '0')}</span>
                <span>0:48</span>
              </div>
            </div>
          </div>
          <div
            className="ai-photo"
            style={{
              backgroundImage:
                'url(https://images.unsplash.com/photo-1559592413-7cec4d0cae2b?auto=format&fit=crop&w=1200&q=80)',
            }}
            role="img"
            aria-label="杭州西湖春日景色"
          />
        </div>
      </div>
    </section>
  )
}
