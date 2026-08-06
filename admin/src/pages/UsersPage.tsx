import { App, Avatar, Button, Input, Select, Space, Table, Tag, Typography } from 'antd'
import { UserOutlined } from '@ant-design/icons'
import { useEffect, useState } from 'react'
import { adminApi } from '@/api/admin'
import { getToken } from '@/auth/session'
import type { AdminUserItem } from '@/types/admin'
import dayjs from 'dayjs'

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
  const [loading, setLoading] = useState(false)
  const [keyword, setKeyword] = useState('')
  const [role, setRole] = useState<string>()
  const [page, setPage] = useState(1)
  const [total, setTotal] = useState(0)
  const [rows, setRows] = useState<AdminUserItem[]>([])

  const load = async (nextPage = page) => {
    setLoading(true)
    try {
      const data = await adminApi.listUsers({
        keyword,
        role,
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
      <Typography.Text type="secondary">App 注册用户列表（含昵称、头像、手机号、注册时间、足迹等级等）</Typography.Text>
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
          placeholder="角色"
          style={{ width: 140 }}
          options={[
            { value: 'USER', label: 'USER' },
            { value: 'ADMIN', label: 'ADMIN' },
          ]}
          onChange={(v) => {
            setRole(v)
          }}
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
            title: '角色',
            dataIndex: 'role',
            width: 90,
            render: (v) => <Tag color={v === 'ADMIN' ? 'blue' : 'default'}>{v}</Tag>,
          },
          {
            title: '状态',
            dataIndex: 'disabled',
            width: 90,
            render: (v: boolean) =>
              v ? <Tag color="error">已禁用</Tag> : <Tag color="success">正常</Tag>,
          },
          {
            title: '注册完成',
            dataIndex: 'registrationCompleted',
            width: 90,
            render: (v: boolean) => (v ? '是' : '否'),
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
            width: 160,
            render: (_, row) => (
              <Space>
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
                <Button
                  size="small"
                  onClick={() => {
                    const next = row.role === 'ADMIN' ? 'USER' : 'ADMIN'
                    modal.confirm({
                      title: `确认将角色改为 ${next}？`,
                      onOk: async () => {
                        await adminApi.updateUser(row.id, { role: next })
                        message.success('已更新')
                        await load()
                      },
                    })
                  }}
                >
                  切角色
                </Button>
              </Space>
            ),
          },
        ]}
      />
    </Space>
  )
}
