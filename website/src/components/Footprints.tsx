const cities = [
  { name: '北京', x: 478, y: 168, lit: true },
  { name: '哈尔滨', x: 545, y: 95, lit: true },
  { name: '上海', x: 530, y: 268, lit: true },
  { name: '杭州', x: 515, y: 295, lit: true },
  { name: '武汉', x: 455, y: 275, lit: true },
  { name: '西安', x: 390, y: 245, lit: true },
  { name: '成都', x: 335, y: 300, lit: true },
  { name: '昆明', x: 320, y: 360, lit: true },
  { name: '广州', x: 450, y: 385, lit: true },
  { name: '乌鲁木齐', x: 195, y: 145, lit: false },
  { name: '拉萨', x: 230, y: 290, lit: false },
] as const

const routes: Array<[number, number, number, number]> = [
  [478, 168, 530, 268], // 北京-上海
  [530, 268, 515, 295], // 上海-杭州
  [515, 295, 455, 275], // 杭州-武汉
  [455, 275, 390, 245], // 武汉-西安
  [390, 245, 335, 300], // 西安-成都
  [335, 300, 320, 360], // 成都-昆明
  [320, 360, 450, 385], // 昆明-广州
  [478, 168, 545, 95], // 北京-哈尔滨
]

function arcPath(x1: number, y1: number, x2: number, y2: number) {
  const mx = (x1 + x2) / 2
  const my = (y1 + y2) / 2
  const dx = x2 - x1
  const dy = y2 - y1
  const cx = mx - dy * 0.18
  const cy = my + dx * 0.12
  return `M ${x1} ${y1} Q ${cx} ${cy} ${x2} ${y2}`
}

export function Footprints() {
  return (
    <section className="section" id="features">
      <div className="container">
        <header className="section-head center">
          <h2>足迹，完美留存</h2>
          <p>在地图上点亮走过的城市，串联日期、同行人与旅行随感，形成属于你的中国足迹。</p>
        </header>

        <div className="footprint-stage">
          <div className="footprint-map">
            <svg
              className="china-map"
              viewBox="0 0 720 480"
              role="img"
              aria-label="中国足迹地图：点亮城市与旅途连线"
            >
              <defs>
                <linearGradient id="routeGrad" x1="0" y1="0" x2="1" y2="1">
                  <stop offset="0%" stopColor="#5BA3D9" />
                  <stop offset="100%" stopColor="#21638D" />
                </linearGradient>
                <filter id="softGlow" x="-40%" y="-40%" width="180%" height="180%">
                  <feGaussianBlur stdDeviation="3" result="blur" />
                  <feMerge>
                    <feMergeNode in="blur" />
                    <feMergeNode in="SourceGraphic" />
                  </feMerge>
                </filter>
              </defs>

              {/* 中国大陆简化轮廓（示意，非精确国界） */}
              <path
                className="china-land"
                d="M188 168
                   C210 120, 255 95, 310 88
                   C360 82, 410 78, 455 95
                   C500 112, 535 95, 565 108
                   C590 118, 605 145, 598 175
                   C590 210, 575 235, 560 248
                   C548 258, 555 275, 560 295
                   C568 330, 555 360, 530 378
                   C500 400, 470 415, 440 422
                   C405 430, 375 418, 350 405
                   C320 388, 300 395, 285 410
                   C268 425, 245 430, 225 415
                   C205 400, 195 370, 185 345
                   C172 310, 155 285, 148 255
                   C140 220, 155 190, 188 168 Z"
              />
              {/* 海南 */}
              <ellipse cx="430" cy="445" rx="18" ry="12" className="china-land island" />
              {/* 台湾 */}
              <ellipse cx="575" cy="355" rx="10" ry="22" className="china-land island" />

              {routes.map(([x1, y1, x2, y2], i) => (
                <path
                  key={i}
                  d={arcPath(x1, y1, x2, y2)}
                  fill="none"
                  stroke="url(#routeGrad)"
                  strokeWidth={i % 2 === 0 ? 2.6 : 2}
                  strokeLinecap="round"
                  strokeDasharray={i % 3 === 1 ? '5 7' : undefined}
                  opacity={0.85}
                />
              ))}

              {cities.map((c) => (
                <g key={c.name} transform={`translate(${c.x}, ${c.y})`}>
                  {c.lit ? (
                    <>
                      <circle r="11" fill="#21638D" opacity="0.12" filter="url(#softGlow)" />
                      <circle r="5.5" fill="#21638D" />
                      <circle r="2" fill="#fff" />
                      <text className="city-label lit" x="10" y="4">
                        {c.name}
                      </text>
                    </>
                  ) : (
                    <>
                      <circle r="3.5" fill="#A8BBCB" />
                      <text className="city-label dim" x="8" y="4">
                        {c.name}
                      </text>
                    </>
                  )}
                </g>
              ))}
            </svg>

            <aside className="trip-card">
              <div className="trip-card-top">
                <span className="trip-city">杭州</span>
                <span className="trip-status">已点亮</span>
              </div>
              <p className="trip-date">2024.04.12 — 04.15</p>
              <p className="trip-mates">同行人 · 阿宁、小周</p>
              <p className="trip-note">烟雨里走过白堤，把春天写进随感。</p>
            </aside>
          </div>
          <p className="footprint-caption">探索中国 · 点亮你的足迹地图</p>
        </div>

        <div className="feature-row">
          <article>
            <h3>一键点亮城市</h3>
            <p>点击地图行政区或搜索添加，记录出行日期与同行人。</p>
          </article>
          <article>
            <h3>旅行随感</h3>
            <p>在城市详情写下故事，云端同步，随时回看与修改。</p>
          </article>
          <article>
            <h3>精彩瞬间</h3>
            <p>上传旅途照片，自动审核与整理，安全留存每一帧。</p>
          </article>
        </div>
      </div>
    </section>
  )
}
