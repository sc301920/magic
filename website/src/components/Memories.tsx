export function Memories() {
  return (
    <section className="section" id="memories">
      <div className="container">
        <header className="section-head">
          <h2>纯粹的记忆</h2>
          <p>
            城市详情支持照片上传与云端记忆存储，把精彩瞬间和旅行随感一起收进足迹，随时回看、随时续写。
          </p>
          <ul className="memory-points">
            <li>一键上传旅途照片，自动整理进对应城市</li>
            <li>随感与影像一起保存，形成可回望的叙事</li>
            <li>登录后云端同步，换设备也不丢回忆</li>
          </ul>
        </header>
        <div className="memory-grid">
          <figure
            className="memory-large"
            style={{
              backgroundImage:
                'url(https://images.unsplash.com/photo-1505761671935-60b3a7427bad?auto=format&fit=crop&w=1200&q=80)',
            }}
          >
            <figcaption>里昂 / 清晨的寂静</figcaption>
          </figure>
          <div className="memory-stack">
            <figure
              className="memory-wide"
              style={{
                backgroundImage:
                  'url(https://images.unsplash.com/photo-1495474472287-4d71bcdd2085?auto=format&fit=crop&w=1200&q=80)',
              }}
            />
            <aside className="memory-quote">
              <span className="quote-mark">“</span>
              <p>最美好的时光，往往在我们把它们变成回忆时，才真正完整。</p>
              <span className="quote-meta">记录 · 2024</span>
            </aside>
          </div>
        </div>
      </div>
    </section>
  )
}
