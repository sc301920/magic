export function PhoneMockup() {
  return (
    <div className="phone" aria-hidden>
      <div className="phone-bezel">
        <div className="phone-screen">
          <div className="map-ui">
            <div className="map-glow" />
            <svg className="map-routes" viewBox="0 0 280 520" fill="none">
              <path
                d="M48 390 C90 300, 120 250, 150 210 C180 170, 210 140, 230 90"
                stroke="rgba(33,99,141,0.55)"
                strokeWidth="3"
                strokeLinecap="round"
              />
              <path
                d="M70 420 C110 360, 160 320, 200 260"
                stroke="rgba(91,163,217,0.7)"
                strokeWidth="2.5"
                strokeLinecap="round"
                strokeDasharray="6 8"
              />
              <circle cx="48" cy="390" r="7" fill="#21638D" />
              <circle cx="150" cy="210" r="7" fill="#21638D" />
              <circle cx="230" cy="90" r="7" fill="#5BA3D9" />
              <circle cx="200" cy="260" r="6" fill="#5BA3D9" />
              <circle cx="70" cy="420" r="6" fill="#21638D" />
            </svg>
            <div className="map-chip map-chip-a">杭州</div>
            <div className="map-chip map-chip-b">成都</div>
            <div className="map-chip map-chip-c">大理</div>
            <div className="map-panel">
              <strong>本周足迹</strong>
              <span>新点亮 3 座城市</span>
            </div>
          </div>
        </div>
      </div>
    </div>
  )
}
