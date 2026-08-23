export function SiteFooter() {
  return (
    <footer className="site-footer" id="about">
      <div className="container footer-grid">
        <div className="footer-brand">
          <strong>自游记</strong>
          <p>数字时代，更有温度的旅行回忆档案馆。</p>
        </div>
        <div>
          <h4>联系方式</h4>
          <p className="footer-contact">邮箱：</p>
        </div>
        <div>
          <h4>支持</h4>
          <a href="/legal/privacy.html">隐私政策</a>
          <a href="/legal/terms.html">用户协议</a>
        </div>
      </div>
      <div className="container footer-bottom">
        <span>© {new Date().getFullYear()} 自游记. 保留所有权利。</span>
        <span>京 ICP 备 XXXXXXXX 号</span>
      </div>
    </footer>
  )
}
