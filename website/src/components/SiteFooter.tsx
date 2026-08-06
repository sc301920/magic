export function SiteFooter() {
  return (
    <footer className="site-footer" id="about">
      <div className="container footer-grid">
        <div className="footer-brand">
          <strong>自游记</strong>
          <p>数字时代，更有温度的旅行回忆档案馆。</p>
        </div>
        <div>
          <h4>产品</h4>
          <a href="#features">功能介绍</a>
          <a href="#voice">语音记录</a>
          <a href="#recommend">AI 推荐</a>
        </div>
        <div>
          <h4>服务</h4>
          <a href="#download">下载 App</a>
          <a href="#memories">旅行日记</a>
          <a href="#recommend">下一站推荐</a>
        </div>
        <div>
          <h4>支持</h4>
          <a href="/legal/privacy.html">隐私政策</a>
          <a href="/legal/terms.html">用户协议</a>
          <a href="mailto:support@ziyouji.app">在线支持</a>
        </div>
      </div>
      <div className="container footer-bottom">
        <span>© {new Date().getFullYear()} 自游记. 保留所有权利。</span>
        <span>京 ICP 备 XXXXXXXX 号</span>
      </div>
    </footer>
  )
}
