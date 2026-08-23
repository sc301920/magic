import { Badge, Layout, Menu, Typography, Button, Space, theme } from 'antd'
import type { MenuProps } from 'antd'
import {
  UserOutlined,
  ShoppingOutlined,
  QuestionCircleOutlined,
  MessageOutlined,
  CrownOutlined,
  PictureOutlined,
  EnvironmentOutlined,
  HeartOutlined,
  SettingOutlined,
  LogoutOutlined,
  MailOutlined,
  TrophyOutlined,
  BarChartOutlined,
  AppstoreOutlined,
  CreditCardOutlined,
  RocketOutlined,
  TeamOutlined,
} from '@ant-design/icons'
import { useEffect, useMemo, useState, type ReactNode } from 'react'
import { Outlet, useLocation, useNavigate } from 'react-router-dom'
import { clearAuth, getStoredAdmin } from '@/auth/session'
import { useAdminBadges } from '@/hooks/useAdminBadges'

const { Header, Sider, Content } = Layout

const GROUP_KEYS = new Set([
  'users-center',
  'content',
  'commerce',
  'ops',
  'system',
])

function selectedKey(pathname: string) {
  if (pathname.startsWith('/system/')) return pathname
  if (pathname.startsWith('/users/')) return '/users'
  return pathname
}

function parentOpenKey(pathname: string): string | null {
  if (pathname === '/users' || pathname.startsWith('/users/') || pathname === '/wishlist') {
    return 'users-center'
  }
  if (pathname === '/travels' || pathname === '/photos') return 'content'
  if (pathname === '/orders' || pathname === '/plans' || pathname === '/postcards') {
    return 'commerce'
  }
  if (pathname === '/achievements' || pathname === '/help' || pathname === '/feedbacks') {
    return 'ops'
  }
  if (pathname.startsWith('/system/')) return 'system'
  return null
}

function withCount(label: string, count: number): ReactNode {
  if (count <= 0) return label
  return (
    <span style={{ display: 'inline-flex', alignItems: 'center', gap: 8 }}>
      {label}
      <Badge count={count} size="small" overflowCount={99} />
    </span>
  )
}

function withDot(label: string, active: boolean): ReactNode {
  if (!active) return label
  return (
    <span style={{ display: 'inline-flex', alignItems: 'center', gap: 8 }}>
      {label}
      <Badge dot />
    </span>
  )
}

export default function AdminLayout() {
  const navigate = useNavigate()
  const location = useLocation()
  const admin = getStoredAdmin()
  const { token } = theme.useToken()
  const { badges, refreshBadges } = useAdminBadges()
  const [openKeys, setOpenKeys] = useState<string[]>(() => {
    const parent = parentOpenKey(location.pathname)
    return parent ? [parent] : []
  })

  useEffect(() => {
    const parent = parentOpenKey(location.pathname)
    if (parent) {
      setOpenKeys((prev) => (prev.includes(parent) ? prev : [...prev, parent]))
    }
    // 进入相关页面时立刻刷新角标
    if (location.pathname === '/feedbacks' || location.pathname === '/photos') {
      void refreshBadges()
    }
  }, [location.pathname, refreshBadges])

  const menuItems: MenuProps['items'] = useMemo(
    () => [
      {
        key: 'users-center',
        icon: <TeamOutlined />,
        label: '用户中心',
        children: [
          { key: '/users', icon: <UserOutlined />, label: '用户管理' },
          { key: '/wishlist', icon: <HeartOutlined />, label: '心愿管理' },
        ],
      },
      {
        key: 'content',
        icon: <AppstoreOutlined />,
        label: withDot('内容管理', badges.photosPending > 0),
        children: [
          { key: '/travels', icon: <EnvironmentOutlined />, label: '旅行记录' },
          {
            key: '/photos',
            icon: <PictureOutlined />,
            label: withCount('照片审核', badges.photosPending),
          },
        ],
      },
      {
        key: 'commerce',
        icon: <CreditCardOutlined />,
        label: '订单与会员',
        children: [
          { key: '/orders', icon: <ShoppingOutlined />, label: '订单管理' },
          { key: '/plans', icon: <CrownOutlined />, label: '套餐管理' },
          { key: '/postcards', icon: <MailOutlined />, label: '明信片额度' },
        ],
      },
      {
        key: 'ops',
        icon: <RocketOutlined />,
        label: withDot('运营管理', badges.feedbacksOpen > 0),
        children: [
          { key: '/achievements', icon: <TrophyOutlined />, label: '成就管理' },
          { key: '/help', icon: <QuestionCircleOutlined />, label: '帮助中心' },
          {
            key: '/feedbacks',
            icon: <MessageOutlined />,
            label: withCount('用户反馈', badges.feedbacksOpen),
          },
        ],
      },
      { key: '/stats', icon: <BarChartOutlined />, label: '数据统计' },
      {
        key: 'system',
        icon: <SettingOutlined />,
        label: '系统管理',
        children: [
          { key: '/system/roles', label: '角色管理' },
          { key: '/system/permissions', label: '权限管理' },
          { key: '/system/versions', label: '版本管理' },
          { key: '/system/sms', label: '短信验证码' },
          { key: '/system/logs', label: '日志管理' },
        ],
      },
    ],
    [badges.feedbacksOpen, badges.photosPending],
  )

  return (
    <Layout style={{ height: '100vh', overflow: 'hidden' }}>
      <Sider
        breakpoint="lg"
        collapsedWidth={64}
        width={220}
        style={{
          height: '100vh',
          overflow: 'auto',
          position: 'sticky',
          top: 0,
          left: 0,
        }}
      >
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
            flexShrink: 0,
          }}
        >
          自游记 · 后台
        </div>
        <Menu
          theme="dark"
          mode="inline"
          selectedKeys={[selectedKey(location.pathname)]}
          openKeys={openKeys}
          onOpenChange={setOpenKeys}
          items={menuItems}
          onClick={({ key }) => {
            if (!GROUP_KEYS.has(key)) navigate(key)
          }}
        />
      </Sider>
      <Layout
        style={{
          height: '100vh',
          overflow: 'hidden',
          display: 'flex',
          flexDirection: 'column',
        }}
      >
        <Header
          style={{
            background: token.colorBgContainer,
            padding: '0 24px',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            borderBottom: `1px solid ${token.colorBorderSecondary}`,
            flexShrink: 0,
            zIndex: 10,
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
        <Content
          style={{
            flex: 1,
            overflow: 'auto',
            margin: 24,
            minHeight: 0,
          }}
        >
          <div
            style={{
              background: token.colorBgContainer,
              borderRadius: token.borderRadiusLG,
              padding: 24,
              minHeight: '100%',
            }}
          >
            <Outlet />
          </div>
        </Content>
      </Layout>
    </Layout>
  )
}
