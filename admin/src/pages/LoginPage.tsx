import { App, Button, Card, Form, Input, Typography } from 'antd'
import { useNavigate } from 'react-router-dom'
import { adminApi } from '@/api/admin'
import { isLoggedIn, setAuth } from '@/auth/session'
import { useEffect } from 'react'

export default function LoginPage() {
  const navigate = useNavigate()
  const { message } = App.useApp()

  useEffect(() => {
    if (isLoggedIn()) {
      navigate('/users', { replace: true })
    }
  }, [navigate])

  return (
    <div
      style={{
        minHeight: '100vh',
        display: 'grid',
        placeItems: 'center',
        padding: 24,
        background:
          'radial-gradient(circle at top left, rgba(33,99,141,0.14), transparent 42%), linear-gradient(180deg, #f7fafc, #eef3f7)',
      }}
    >
      <Card style={{ width: 400, boxShadow: '0 12px 32px rgba(22,50,71,0.08)' }}>
        <Typography.Text style={{ color: '#21638D', fontWeight: 700 }}>自游记</Typography.Text>
        <Typography.Title level={3} style={{ marginTop: 8 }}>
          管理后台
        </Typography.Title>
        <Typography.Paragraph type="secondary">请使用管理员账号登录</Typography.Paragraph>
        <Form
          layout="vertical"
          initialValues={{ phone: '10000000000', password: 'Admin@123456' }}
          onFinish={async (values) => {
            try {
              const data = await adminApi.login(values.phone, values.password)
              setAuth(data.accessToken, data.admin)
              message.success('登录成功')
              navigate('/users', { replace: true })
            } catch (e) {
              message.error(e instanceof Error ? e.message : '登录失败')
            }
          }}
        >
          <Form.Item
            label="手机号"
            name="phone"
            rules={[{ required: true, message: '请输入手机号' }]}
          >
            <Input size="large" placeholder="管理员手机号" />
          </Form.Item>
          <Form.Item
            label="密码"
            name="password"
            rules={[{ required: true, message: '请输入密码' }]}
          >
            <Input.Password size="large" placeholder="密码" />
          </Form.Item>
          <Button type="primary" htmlType="submit" size="large" block>
            登录
          </Button>
        </Form>
        <Typography.Paragraph type="secondary" style={{ marginTop: 16, marginBottom: 0, fontSize: 12 }}>
          本地默认：10000000000 / Admin@123456
        </Typography.Paragraph>
      </Card>
    </div>
  )
}
