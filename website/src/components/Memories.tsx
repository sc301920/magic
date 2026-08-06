export function Memories() {
  return (
    <section className="section" id="memories">
      <div className="container">
        <header className="section-head">
          <h2>纯粹的记忆</h2>
          <p>城市详情里收藏精彩瞬间与旅行随感，把零散照片整理成可回望的叙事。</p>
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
