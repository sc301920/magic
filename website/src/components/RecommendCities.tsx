const cities = [
  {
    name: '大理',
    reason: '匹配你偏爱的慢旅行节奏',
    season: '适合春季前往',
    image:
      'https://images.unsplash.com/photo-1547981609-4b6bfe67ca0b?auto=format&fit=crop&w=900&q=80',
  },
  {
    name: '厦门',
    reason: '与已点亮的沿海城市气质相近',
    season: '适合初秋前往',
    image:
      'https://images.unsplash.com/photo-1559592413-7cec4d0cae2b?auto=format&fit=crop&w=900&q=80',
  },
  {
    name: '西安',
    reason: '补全中西部足迹的下一站',
    season: '适合深秋前往',
    image:
      'https://images.unsplash.com/photo-1508804185872-d7aad8140002?auto=format&fit=crop&w=900&q=80',
  },
]

export function RecommendCities() {
  return (
    <section className="section section-muted" id="recommend">
      <div className="container">
        <header className="section-head">
          <h2>AI 推荐城市</h2>
          <p>根据你的足迹与偏好，智能推荐下一站，附带推荐理由与最佳季节。</p>
        </header>
        <div className="recommend-grid">
          {cities.map((c) => (
            <article className="recommend-card" key={c.name}>
              <div
                className="recommend-cover"
                style={{ backgroundImage: `url(${c.image})` }}
                role="img"
                aria-label={c.name}
              />
              <div className="recommend-meta">
                <div className="recommend-title-row">
                  <h3>{c.name}</h3>
                  <span className="recommend-badge">AI 推荐</span>
                </div>
                <p>{c.reason}</p>
                <p className="recommend-season">{c.season}</p>
              </div>
            </article>
          ))}
        </div>
      </div>
    </section>
  )
}
