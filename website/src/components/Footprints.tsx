import { useMemo, useState } from 'react'
import outline from '../data/china-outline.json'

type CityPoint = {
  name: string
  x: number
  y: number
  lit: boolean
}

type TripDemo = {
  name: string
  photo: string
  date: string
  mates: string
  note: string
}

const trips: TripDemo[] = [
  {
    name: '北京',
    photo: '/footprints/beijing.png',
    date: '2023.10.01 — 10.05',
    mates: '同行人 · 阿宁',
    note: '天安门前的阳光，把秋天写进随感。',
  },
  {
    name: '杭州',
    photo: '/footprints/hangzhou.png',
    date: '2024.04.12 — 04.15',
    mates: '同行人 · 阿宁',
    note: '烟雨里走过白堤，把春天写进随感。',
  },
  {
    name: '成都',
    photo: '/footprints/chengdu.png',
    date: '2024.08.18 — 08.21',
    mates: '同行人 · 阿宁',
    note: '宽窄巷子的灯火，把夜晚留给了慢下来的自己。',
  },
]

const cityPos = new Map(
  (outline.cities as CityPoint[]).map((c) => [c.name, { x: c.x, y: c.y }] as const),
)

const markers = trips
  .map((t) => {
    const pos = cityPos.get(t.name)
    if (!pos) return null
    return { ...t, ...pos }
  })
  .filter(
    (c): c is TripDemo & { x: number; y: number } => c != null,
  )

const provinces = (outline as { provinces?: string[] }).provinces ?? []
const islands = (outline as { islands?: string[] }).islands ?? []
const mainlandFallback = (outline as { mainland?: string }).mainland
const taiwanFallback = (outline as { taiwan?: string }).taiwan
const hainanFallback = (outline as { hainan?: string }).hainan

const landPaths =
  provinces.length > 0 ? provinces : mainlandFallback ? [mainlandFallback] : []

const islandPaths =
  islands.length > 0
    ? islands
    : [taiwanFallback, hainanFallback].filter((d): d is string => Boolean(d))

const NORMAL = 40
const ACTIVE = 52

export function Footprints() {
  const [activeName, setActiveName] = useState('杭州')
  const active = useMemo(
    () => markers.find((m) => m.name === activeName) ?? markers[0],
    [activeName],
  )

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
              aria-label="中国足迹地图：点击照片查看城市足迹"
            >
              <defs>
                <linearGradient id="landFill" x1="0" y1="0" x2="0" y2="1">
                  <stop offset="0%" stopColor="#eaf1fb" />
                  <stop offset="100%" stopColor="#c5d7f0" />
                </linearGradient>
                <filter id="markerShadow" x="-60%" y="-60%" width="220%" height="220%">
                  <feDropShadow dx="0" dy="2" stdDeviation="2" floodColor="#000" floodOpacity="0.12" />
                  <feDropShadow dx="0" dy="6" stdDeviation="5" floodColor="#4a6488" floodOpacity="0.28" />
                </filter>
                {markers.map((m) => {
                  const isActive = m.name === active.name
                  const size = isActive ? ACTIVE : NORMAL
                  const pad = 2.5
                  const inner = size - pad * 2
                  const r = isActive ? 12 : 10
                  return (
                    <clipPath key={`clip-${m.name}`} id={`clip-${m.name}`}>
                      <rect
                        x={pad}
                        y={pad}
                        width={inner}
                        height={inner}
                        rx={Math.max(6, r - 2)}
                        ry={Math.max(6, r - 2)}
                      />
                    </clipPath>
                  )
                })}
              </defs>

              <g className="china-provinces">
                {landPaths.map((d, i) => (
                  <path key={`p-${i}`} className="china-land" d={d} fill="url(#landFill)" />
                ))}
                {islandPaths.map((d, i) => (
                  <path
                    key={`i-${i}`}
                    className="china-land island"
                    d={d}
                    fill="url(#landFill)"
                  />
                ))}
              </g>

              {[...markers].sort((a, b) => {
                if (a.name === active.name) return 1
                if (b.name === active.name) return -1
                return 0
              }).map((m) => {
                const isActive = m.name === active.name
                const size = isActive ? ACTIVE : NORMAL
                const half = size / 2
                const pad = 2.5
                const inner = size - pad * 2
                const r = isActive ? 12 : 10
                return (
                  <g
                    key={m.name}
                    className="map-photo-marker"
                    transform={`translate(${m.x - half}, ${m.y - half})`}
                    filter="url(#markerShadow)"
                    role="button"
                    tabIndex={0}
                    aria-label={`查看${m.name}`}
                    aria-pressed={isActive}
                    onClick={() => setActiveName(m.name)}
                    onKeyDown={(e) => {
                      if (e.key === 'Enter' || e.key === ' ') {
                        e.preventDefault()
                        setActiveName(m.name)
                      }
                    }}
                  >
                    <title>{m.name}</title>
                    <rect width={size} height={size} rx={r} ry={r} fill="#fff" />
                    <image
                      href={m.photo}
                      x={pad}
                      y={pad}
                      width={inner}
                      height={inner}
                      preserveAspectRatio="xMidYMid slice"
                      clipPath={`url(#clip-${m.name})`}
                      style={{ pointerEvents: 'none' }}
                    />
                    {/* 扩大点击区域 */}
                    <rect
                      width={size}
                      height={size}
                      rx={r}
                      ry={r}
                      fill="transparent"
                      className="map-photo-hit"
                    />
                  </g>
                )
              })}
            </svg>

            <aside className="trip-card" key={active.name}>
              <div
                className="trip-card-cover"
                style={{ backgroundImage: `url(${active.photo})` }}
              />
              <div className="trip-card-body">
                <div className="trip-card-top">
                  <span className="trip-city">{active.name}</span>
                </div>
                <p className="trip-date">{active.date}</p>
                <p className="trip-mates">{active.mates}</p>
                <p className="trip-note">{active.note}</p>
              </div>
            </aside>
          </div>
          <p className="footprint-caption">探索中国 · 点亮你的足迹地图 · 点击照片切换查看</p>
        </div>
      </div>
    </section>
  )
}
