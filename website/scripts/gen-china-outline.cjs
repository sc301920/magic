const fs = require('fs')

const raw = JSON.parse(fs.readFileSync('g:/Github/magic/website/scripts/china-100000.json', 'utf8'))
console.log(raw.type, raw.features?.length)
console.log(raw.features[0].properties)
console.log(raw.features[0].geometry.type)

const minLon = 73
const maxLon = 135
const minLat = 17
const maxLat = 54
const W = 720
const H = 480

function project(lon, lat) {
  return [
    ((lon - minLon) / (maxLon - minLon)) * W,
    (1 - (lat - minLat) / (maxLat - minLat)) * H,
  ]
}

function ringsOf(geom) {
  if (!geom) return []
  if (geom.type === 'Polygon') return [geom.coordinates[0]]
  if (geom.type === 'MultiPolygon') return geom.coordinates.map((p) => p[0])
  return []
}

function distPointSeg(p, a, b) {
  const [x, y] = p
  const [x1, y1] = a
  const [x2, y2] = b
  const dx = x2 - x1
  const dy = y2 - y1
  if (dx === 0 && dy === 0) return Math.hypot(x - x1, y - y1)
  const t = Math.max(0, Math.min(1, ((x - x1) * dx + (y - y1) * dy) / (dx * dx + dy * dy)))
  return Math.hypot(x - (x1 + t * dx), y - (y1 + t * dy))
}

function simplify(pts, eps) {
  if (pts.length <= 2) return pts
  let maxD = 0
  let idx = 0
  const a = pts[0]
  const b = pts[pts.length - 1]
  for (let i = 1; i < pts.length - 1; i++) {
    const d = distPointSeg(pts[i], a, b)
    if (d > maxD) {
      maxD = d
      idx = i
    }
  }
  if (maxD > eps) {
    const left = simplify(pts.slice(0, idx + 1), eps)
    const right = simplify(pts.slice(idx), eps)
    return left.slice(0, -1).concat(right)
  }
  return [a, b]
}

function ringToPath(ring, eps) {
  let pts = ring.map(([lon, lat]) => project(lon, lat))
  if (pts.length > 1) {
    const a = pts[0]
    const b = pts[pts.length - 1]
    if (Math.hypot(a[0] - b[0], a[1] - b[1]) < 1e-6) pts = pts.slice(0, -1)
  }
  const simp = simplify(pts, eps)
  if (simp.length < 4) return ''
  return 'M ' + simp.map(([x, y]) => `${x.toFixed(1)} ${y.toFixed(1)}`).join(' L ') + ' Z'
}

function centroid(ring) {
  let sx = 0
  let sy = 0
  for (const [lon, lat] of ring) {
    sx += lon
    sy += lat
  }
  return [sx / ring.length, sy / ring.length]
}

// Build filled map from all province polygons (except disputed / far sea boxes if any)
const paths = []
const islands = []

for (const f of raw.features) {
  const name = f.properties?.name || f.properties?.NAME || ''
  const adcode = String(f.properties?.adcode || '')
  for (const ring of ringsOf(f.geometry)) {
    if (ring.length < 8) continue
    const [clon, clat] = centroid(ring)
    // South China Sea 9-dash box — skip for clean mainland look
    if (clat < 16 && clon > 105 && clon < 125) continue
    const isTaiwan = name.includes('台湾') || adcode.startsWith('71')
    const isHainan = name.includes('海南') || adcode.startsWith('46')
    const isIslandish = isTaiwan || isHainan || (clat < 21 && clon > 108 && clon < 122)
    const eps = isIslandish ? 0.35 : 0.55
    const d = ringToPath(ring, eps)
    if (!d) continue
    if (isIslandish) islands.push({ name, d, clon, clat })
    else paths.push({ name, d, n: ring.length })
  }
}

paths.sort((a, b) => b.n - a.n)

const cities = [
  { name: '北京', lon: 116.4074, lat: 39.9042, lit: true },
  { name: '哈尔滨', lon: 126.5349, lat: 45.8038, lit: true },
  { name: '上海', lon: 121.4737, lat: 31.2304, lit: true },
  { name: '杭州', lon: 120.1551, lat: 30.2741, lit: true },
  { name: '武汉', lon: 114.3055, lat: 30.5928, lit: true },
  { name: '西安', lon: 108.9398, lat: 34.3416, lit: true },
  { name: '成都', lon: 104.0665, lat: 30.5723, lit: true },
  { name: '昆明', lon: 102.8329, lat: 24.8801, lit: true },
  { name: '广州', lon: 113.2644, lat: 23.1291, lit: true },
  { name: '乌鲁木齐', lon: 87.6168, lat: 43.8256, lit: false },
  { name: '拉萨', lon: 91.1409, lat: 29.6456, lit: false },
].map((c) => {
  const [x, y] = project(c.lon, c.lat)
  return { name: c.name, x: +x.toFixed(1), y: +y.toFixed(1), lit: c.lit }
})

const out = {
  provinces: paths.map((p) => p.d),
  islands: islands.map((p) => p.d),
  cities,
}

fs.mkdirSync('g:/Github/magic/website/src/data', { recursive: true })
fs.writeFileSync('g:/Github/magic/website/src/data/china-outline.json', JSON.stringify(out))
console.log('provinces', paths.length, 'islands', islands.length)
console.log('json KB', (fs.statSync('g:/Github/magic/website/src/data/china-outline.json').size / 1024).toFixed(1))
console.log(cities.map((c) => `${c.name}:${c.x},${c.y}`).join(' '))
