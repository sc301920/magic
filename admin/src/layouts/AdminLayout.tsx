import { Layout, Menu, Typography, Button, Space, theme } from 'antd'
import {
  UserOutlined,
  ShoppingOutlined,
  QuestionCircleOutlined,
  MessageOutlined,
  CrownOutlined,
  PictureOutlined,
  EnvironmentOutlined,
  LogoutOutlined,
} from '@ant-design/icons'
import { Outlet, useLocation, useNavigate } from 'react-router-dom'
import { clearAuth, getStoredAdmin } from '@/auth/session'

const { Header, Sider, Content } = Layout

const menuItems = [
  { key: '/users', icon: <UserOutlined />, label: '用户管理' },
  { key: '/orders', icon: <ShoppingOutlined />, label: '用户订单' },
  { key: '/help', icon: <QuestionCircleOutlined />, label: '帮助列表' },
  { key: '/feedbacks', icon: <MessageOutlined />, label: '反馈列表' },
  { key: '/plans', icon: <CrownOutlined />, label: '订阅套餐' },
  { key: '/photos', icon: <PictureOutlined />, label: '照片审核' },
  { key: '/travels', icon: <EnvironmentOutlined />, label: '旅行记录' },
]

export default function AdminLayout() {
  const navigate = useNavigate()
  const location = useLocation()
  const admin = getStoredAdmin()
  const { token } = theme.useToken()

  return (
    <Layout style={{ minHeight: '100vh' }}>
      <Sider breakpoint="lg" collapsedWidth={64} width={220}>
        <div
          style={{
            height: 56,
            margin: 12,
            display: 'flex',
            alignItems: 'center',
            color: '#fff',
            fontWeight: 700,
            fontSize: 16,
            letterSpacing: 0.5,
          }}
        >
          自游记 · 后台
        </div>
        <Menu
          theme="dark"
          mode="inline"
          selectedKeys={[location.pathname]}
          items={menuItems}
          onClick={({ key }) => navigate(key)}
        />
      </Sider>
      <Layout>
        <Header
          style={{
            background: token.colorBgContainer,
            padding: '0 24px',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            borderBottom: `1px solid ${token.colorBorderSecondary}`,
          }}
        >
          <Typography.Text type="secondary">运营管理控制台</Typography.Text>
          <Space>
            <Typography.Text>
              {admin?.displayName || '管理员'}
              {admin?.phone ? `（${admin.phone}）` : ''}
            </Typography.Text>
            <Button
              icon={<LogoutOutlined />}
              onClick={() => {
                clearAuth()
                navigate('/login', { replace: true })
              }}
            >
              退出
            </Button>
          </Space>
        </Header>
        <Content style={{ margin: 24 }}>
          <div
            style={{
              background: token.colorBgContainer,
              borderRadius: token.borderRadiusLG,
              padding: 24,
              minHeight: 360,
            }}
          >
            <Outlet />
          </div>
        </Content>
      </Layout>
    </Layout>
  )
}
