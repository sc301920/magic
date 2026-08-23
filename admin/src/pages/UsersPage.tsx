import { App, Avatar, Button, Form, Input, Modal, Select, Space, Table, Tag, Typography } from 'antd'
import { UserOutlined } from '@ant-design/icons'
import { useEffect, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { adminApi } from '@/api/admin'
import { getToken } from '@/auth/session'
import type { AdminUserItem } from '@/types/admin'
import dayjs from 'dayjs'

function platformLabel(p?: string) {
  switch (p?.toUpperCase()) {
    case 'APP':
      return 'App'
    case 'MINIPROGRAM':
      return '小程序'
    case 'WEB':
      return 'Web'
    default:
      return '未知'
  }
}

function platformColor(p?: string) {
  switch (p?.toUpperCase()) {
    case 'APP':
      return 'blue'
    case 'MINIPROGRAM':
      return 'green'
    case 'WEB':
      return 'purple'
    default:
      return 'default'
  }
}

function AuthAvatar({ url, name }: { url?: string; name?: string }) {
  const [src, setSrc] = useState<string>()

  useEffect(() => {
    let objectUrl: string | undefined
    let cancelled = false
    if (!url) {
      setSrc(undefined)
      return
    }
    void (async () => {
      try {
        const res = await fetch(url, {
          headers: { Authorization: `Bearer ${getToken()}` },
        })
        if (!res.ok) return
        objectUrl = URL.createObjectURL(await res.blob())
        if (!cancelled) setSrc(objectUrl)
      } catch {
        // ignore
      }
    })()
    return () => {
      cancelled = true
      if (objectUrl) URL.revokeObjectURL(objectUrl)
    }
  }, [url])

  return (
    <Avatar src={src} icon={<UserOutlined />} style={{ background: '#21638D' }}>
      {(name || '?').slice(0, 1)}
    </Avatar>
  )
}

export default function UsersPage() {
  const { message, modal } = App.useApp()
  const navigate = useNavigate()
  const [loading, setLoading] = useState(false)
  const [keyword, setKeyword] = useState('')
  const [platform, setPlatform] = useState<string>()
  const [page, setPage] = useState(1)
  const [total, setTotal] = useState(0)
  const [rows, setRows] = useState<AdminUserItem[]>([])
  const [pwdOpen, setPwdOpen] = useState(false)
  const [pwdUser, setPwdUser] = useState<AdminUserItem>()
  const [pwdSaving, setPwdSaving] = useState(false)
  const [pwdForm] = Form.useForm()

  const load = async (nextPage = page) => {
    setLoading(true)
    try {
      const data = await adminApi.listUsers({
        keyword,
        appOnly: true,
        platform,
        page: nextPage - 1,
        size: 20,
      })
      setRows(data.items)
      setTotal(data.total)
      setPage(nextPage)
    } catch (e) {
      message.error(e instanceof Error ? e.message : '加载失败')
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => {
    void load(1)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [])

  return (
    <Space direction="vertical" size={16} style={{ width: '100%' }}>
      <Typography.Title level={4} style={{ margin: 0 }}>
        用户管理
      </Typography.Title>
      <Typography.Text type="secondary">
        App 真实注册用户（含平台、头像、手机号、足迹等级等）
      </Typography.Text>
      <Space wrap>
        <Input.Search
          placeholder="昵称 / 手机号"
          allowClear
          style={{ width: 240 }}
          onSearch={(v) => {
            setKeyword(v)
            void load(1)
          }}
          onChange={(e) => setKeyword(e.target.value)}
        />
        <Select
          allowClear
          placeholder="平台"
          style={{ width: 140 }}
          options={[
            { value: 'APP', label: 'App' },
            { value: 'MINIPROGRAM', label: '小程序' },
            { value: 'WEB', label: 'Web' },
          ]}
          onChange={(v) => setPlatform(v)}
        />
        <Button type="primary" onClick={() => void load(1)}>
          查询
        </Button>
      </Space>
      <Table
        rowKey="id"
        loading={loading}
        dataSource={rows}
        scroll={{ x: 1100 }}
        pagination={{
          current: page,
          total,
          pageSize: 20,
          onChange: (p) => void load(p),
        }}
        columns={[
          {
            title: '用户',
            fixed: 'left',
            width: 220,
            render: (_, row) => (
              <Space>
                <AuthAvatar url={row.avatarUrl} name={row.displayName} />
                <div>
                  <div>{row.displayName || '-'}</div>
                  <Typography.Text type="secondary" style={{ fontSize: 12 }}>
                    {row.phone || '-'}
                  </Typography.Text>
                </div>
              </Space>
            ),
          },
          {
            title: '平台',
            dataIndex: 'clientPlatform',
            width: 100,
            render: (v?: string) => (
              <Tag color={platformColor(v)}>{platformLabel(v)}</Tag>
            ),
          },
          {
            title: '等级',
            width: 160,
            render: (_, row) => (
              <div>
                <Tag color="blue">Lv.{row.level ?? 0}</Tag>
                <div style={{ marginTop: 4 }}>{row.levelTitle || '准备出发'}</div>
              </div>
            ),
          },
          {
            title: '足迹城市',
            dataIndex: 'cityCount',
            width: 100,
            render: (v?: number) => `${v ?? 0} 座`,
          },
          {
            title: '会员',
            dataIndex: 'subscriptionTier',
            width: 100,
            render: (v?: string) => <Tag>{v || 'free'}</Tag>,
          },
          {
            title: '状态',
            dataIndex: 'disabled',
            width: 90,
            render: (v: boolean) =>
              v ? <Tag color="error">已禁用</Tag> : <Tag color="success">正常</Tag>,
          },
          {
            title: '注册时间',
            dataIndex: 'createdAt',
            width: 160,
            render: (v?: string) => (v ? dayjs(v).format('YYYY-MM-DD HH:mm') : '-'),
          },
          {
            title: '操作',
            fixed: 'right',
            width: 220,
            render: (_, row) => (
              <Space>
                <Button size="small" type="link" onClick={() => navigate(`/users/${row.id}`)}>
                  详情
                </Button>
                <Button
                  size="small"
                  type="link"
                  onClick={() => {
                    setPwdUser(row)
                    pwdForm.resetFields()
                    setPwdOpen(true)
                  }}
                >
                  改密
                </Button>
                <Button
                  size="small"
                  onClick={() => {
                    modal.confirm({
                      title: row.disabled ? '确认启用该用户？' : '确认禁用该用户？',
                      onOk: async () => {
                        await adminApi.updateUser(row.id, { disabled: !row.disabled })
                        message.success('已更新')
                        await load()
                      },
                    })
                  }}
                >
                  {row.disabled ? '启用' : '禁用'}
                </Button>
              </Space>
            ),
          },
        ]}
      />

      <Modal
        title={pwdUser ? `修改登录密码 · ${pwdUser.displayName || pwdUser.phone}` : '修改登录密码'}
        open={pwdOpen}
        confirmLoading={pwdSaving}
        onCancel={() => setPwdOpen(false)}
        onOk={async () => {
          const values = await pwdForm.validateFields()
          if (!pwdUser) return
          setPwdSaving(true)
          try {
            await adminApi.resetUserPassword(pwdUser.id, values.newPassword)
            message.success('密码已更新')
            setPwdOpen(false)
            await load()
          } catch (e) {
            message.error(e instanceof Error ? e.message : '修改失败')
          } finally {
            setPwdSaving(false)
          }
        }}
        destroyOnClose
      >
        <Typography.Paragraph type="secondary" style={{ marginBottom: 12 }}>
          登录密码经加密存储，无法查看原文。可在此设置新密码（至少 8 位，含字母和数字）。
          {pwdUser?.hasPassword
            ? ` 当前已设置密码${pwdUser.passwordSetAt ? `（${dayjs(pwdUser.passwordSetAt).format('YYYY-MM-DD HH:mm')}）` : ''}。`
            : ' 当前用户尚未设置密码。'}
        </Typography.Paragraph>
        <Form form={pwdForm} layout="vertical">
          <Form.Item
            name="newPassword"
            label="新密码"
            rules={[
              { required: true, message: '请输入新密码' },
              {
                pattern: /^(?=.*[A-Za-z])(?=.*\d).{8,}$/,
                message: '至少 8 位，且包含字母和数字',
              },
            ]}
          >
            <Input.Password placeholder="新登录密码" autoComplete="new-password" />
          </Form.Item>
          <Form.Item
            name="confirmPassword"
            label="确认密码"
            dependencies={['newPassword']}
            rules={[
              { required: true, message: '请再次输入密码' },
              ({ getFieldValue }) => ({
                validator(_, value) {
                  if (!value || getFieldValue('newPassword') === value) {
                    return Promise.resolve()
                  }
                  return Promise.reject(new Error('两次输入的密码不一致'))
                },
              }),
            ]}
          >
            <Input.Password placeholder="再次输入新密码" autoComplete="new-password" />
          </Form.Item>
        </Form>
      </Modal>
    </Space>
  )
}
