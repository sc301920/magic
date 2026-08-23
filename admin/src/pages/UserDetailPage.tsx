import {
  App,
  Avatar,
  Button,
  Card,
  Col,
  Descriptions,
  Form,
  Image,
  Input,
  InputNumber,
  Modal,
  Pagination,
  Row,
  Space,
  Table,
  Tabs,
  Tag,
  Typography,
} from 'antd'
import { ArrowLeftOutlined, UserOutlined } from '@ant-design/icons'
import { useCallback, useEffect, useState } from 'react'
import { useNavigate, useParams } from 'react-router-dom'
import { adminApi, money } from '@/api/admin'
import { getToken } from '@/auth/session'
import type {
  AdminOrderItem,
  AdminPhotoItem,
  AdminPostcardQuotaItem,
  AdminTravelItem,
  AdminUserItem,
  AdminWishlistItem,
} from '@/types/admin'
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

function AuthAvatar({ url, name, size = 64 }: { url?: string; name?: string; size?: number }) {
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
    <Avatar size={size} src={src} icon={<UserOutlined />} style={{ background: '#21638D' }}>
      {(name || '?').slice(0, 1)}
    </Avatar>
  )
}

function fmt(v?: string) {
  return v && dayjs(v).isValid() ? dayjs(v).format('YYYY-MM-DD HH:mm') : '-'
}

export default function UserDetailPage() {
  const { id = '' } = useParams()
  const navigate = useNavigate()
  const { message, modal } = App.useApp()
  const [user, setUser] = useState<AdminUserItem>()
  const [loadingUser, setLoadingUser] = useState(true)
  const [tab, setTab] = useState('profile')

  const [orders, setOrders] = useState<AdminOrderItem[]>([])
  const [ordersTotal, setOrdersTotal] = useState(0)
  const [ordersPage, setOrdersPage] = useState(1)
  const [ordersLoading, setOrdersLoading] = useState(false)

  const [travels, setTravels] = useState<AdminTravelItem[]>([])
  const [travelsTotal, setTravelsTotal] = useState(0)
  const [travelsPage, setTravelsPage] = useState(1)
  const [travelsLoading, setTravelsLoading] = useState(false)

  const [wishlist, setWishlist] = useState<AdminWishlistItem[]>([])
  const [wishlistTotal, setWishlistTotal] = useState(0)
  const [wishlistPage, setWishlistPage] = useState(1)
  const [wishlistLoading, setWishlistLoading] = useState(false)

  const [photos, setPhotos] = useState<AdminPhotoItem[]>([])
  const [photosTotal, setPhotosTotal] = useState(0)
  const [photosPage, setPhotosPage] = useState(1)
  const [photosLoading, setPhotosLoading] = useState(false)
  const [previews, setPreviews] = useState<Record<string, string>>({})

  const [quota, setQuota] = useState<AdminPostcardQuotaItem>()
  const [quotaLoading, setQuotaLoading] = useState(false)
  const [quotaOpen, setQuotaOpen] = useState(false)
  const [quotaForm] = Form.useForm()
  const [pwdOpen, setPwdOpen] = useState(false)
  const [pwdSaving, setPwdSaving] = useState(false)
  const [pwdForm] = Form.useForm()

  const loadUser = useCallback(async () => {
    if (!id) return
    setLoadingUser(true)
    try {
      setUser(await adminApi.getUser(id))
    } catch (e) {
      message.error(e instanceof Error ? e.message : '加载用户失败')
    } finally {
      setLoadingUser(false)
    }
  }, [id, message])

  const loadOrders = useCallback(
    async (page = 1) => {
      if (!id) return
      setOrdersLoading(true)
      try {
        const data = await adminApi.listOrders({ userId: id, page: page - 1, size: 10 })
        setOrders(data.items)
        setOrdersTotal(data.total)
        setOrdersPage(page)
      } catch (e) {
        message.error(e instanceof Error ? e.message : '加载订单失败')
      } finally {
        setOrdersLoading(false)
      }
    },
    [id, message],
  )

  const loadTravels = useCallback(
    async (page = 1) => {
      if (!id) return
      setTravelsLoading(true)
      try {
        const data = await adminApi.listTravels({
          userId: id,
          status: 'visited',
          page: page - 1,
          size: 10,
        })
        setTravels(data.items)
        setTravelsTotal(data.total)
        setTravelsPage(page)
      } catch (e) {
        message.error(e instanceof Error ? e.message : '加载城市记录失败')
      } finally {
        setTravelsLoading(false)
      }
    },
    [id, message],
  )

  const loadWishlist = useCallback(
    async (page = 1) => {
      if (!id) return
      setWishlistLoading(true)
      try {
        const data = await adminApi.listWishlist({ userId: id, page: page - 1, size: 10 })
        setWishlist(data.items)
        setWishlistTotal(data.total)
        setWishlistPage(page)
      } catch (e) {
        message.error(e instanceof Error ? e.message : '加载心愿失败')
      } finally {
        setWishlistLoading(false)
      }
    },
    [id, message],
  )

  const loadPhotos = useCallback(
    async (page = 1) => {
      if (!id) return
      setPhotosLoading(true)
      try {
        const data = await adminApi.listPhotos({ userId: id, page: page - 1, size: 12 })
        setPhotos(data.items)
        setPhotosTotal(data.total)
        setPhotosPage(page)

        const nextPreviews: Record<string, string> = {}
        await Promise.all(
          data.items.map(async (item) => {
            try {
              const res = await fetch(item.previewUrl, {
                headers: { Authorization: `Bearer ${getToken()}` },
              })
              if (!res.ok) return
              nextPreviews[item.id] = URL.createObjectURL(await res.blob())
            } catch {
              // ignore
            }
          }),
        )
        setPreviews((prev) => {
          Object.values(prev).forEach((url) => URL.revokeObjectURL(url))
          return nextPreviews
        })
      } catch (e) {
        message.error(e instanceof Error ? e.message : '加载照片失败')
      } finally {
        setPhotosLoading(false)
      }
    },
    [id, message],
  )

  const loadQuota = useCallback(async () => {
    if (!id) return
    setQuotaLoading(true)
    try {
      const data = await adminApi.listPostcardQuota({ userId: id, page: 0, size: 1 })
      setQuota(data.items[0])
    } catch (e) {
      message.error(e instanceof Error ? e.message : '加载明信片额度失败')
    } finally {
      setQuotaLoading(false)
    }
  }, [id, message])

  useEffect(() => {
    void loadUser()
  }, [loadUser])

  useEffect(() => {
    if (tab === 'orders') void loadOrders(1)
    if (tab === 'travels') void loadTravels(1)
    if (tab === 'wishlist') void loadWishlist(1)
    if (tab === 'photos') void loadPhotos(1)
    if (tab === 'postcards') void loadQuota()
  }, [tab, loadOrders, loadTravels, loadWishlist, loadPhotos, loadQuota])

  useEffect(() => {
    return () => {
      Object.values(previews).forEach((url) => URL.revokeObjectURL(url))
    }
  }, [previews])

  const toggleDisabled = () => {
    if (!user) return
    modal.confirm({
      title: user.disabled ? '确认启用该用户？' : '确认禁用该用户？',
      onOk: async () => {
        const updated = await adminApi.updateUser(user.id, { disabled: !user.disabled })
        setUser(updated)
        message.success('已更新')
      },
    })
  }

  const submitQuota = async () => {
    if (!user) return
    const values = await quotaForm.validateFields()
    const updated = await adminApi.updatePostcardQuota(user.id, values.usedCount)
    setQuota(updated)
    setQuotaOpen(false)
    message.success('已更新明信片额度')
  }

  const submitPassword = async () => {
    if (!user) return
    const values = await pwdForm.validateFields()
    setPwdSaving(true)
    try {
      const updated = await adminApi.resetUserPassword(user.id, values.newPassword)
      setUser(updated)
      setPwdOpen(false)
      pwdForm.resetFields()
      message.success('密码已更新')
    } catch (e) {
      message.error(e instanceof Error ? e.message : '修改失败')
    } finally {
      setPwdSaving(false)
    }
  }

  return (
    <Space direction="vertical" size={16} style={{ width: '100%' }}>
      <Space>
        <Button icon={<ArrowLeftOutlined />} onClick={() => navigate('/users')}>
          返回列表
        </Button>
        <Typography.Title level={4} style={{ margin: 0 }}>
          用户详情
        </Typography.Title>
      </Space>

      <Card loading={loadingUser} size="small">
        {user && (
          <Space size={16} align="start">
            <AuthAvatar url={user.avatarUrl} name={user.displayName} />
            <div>
              <Space wrap>
                <Typography.Text strong style={{ fontSize: 18 }}>
                  {user.displayName || '-'}
                </Typography.Text>
                <Tag color={user.disabled ? 'error' : 'success'}>
                  {user.disabled ? '已禁用' : '正常'}
                </Tag>
                <Tag>{platformLabel(user.clientPlatform)}</Tag>
                <Tag color="blue">Lv.{user.level ?? 0}</Tag>
              </Space>
              <div style={{ marginTop: 4, color: '#888' }}>{user.phone || '-'}</div>
              <div style={{ marginTop: 4, color: '#888' }}>ID：{user.id}</div>
            </div>
          </Space>
        )}
      </Card>

      <Tabs
        activeKey={tab}
        onChange={setTab}
        items={[
          {
            key: 'profile',
            label: '基础信息',
            children: user ? (
              <Space direction="vertical" size={16} style={{ width: '100%' }}>
                <Descriptions bordered column={2} size="middle">
                  <Descriptions.Item label="昵称">{user.displayName || '-'}</Descriptions.Item>
                  <Descriptions.Item label="手机号">{user.phone || '-'}</Descriptions.Item>
                  <Descriptions.Item label="邮箱">{user.email || '-'}</Descriptions.Item>
                  <Descriptions.Item label="角色">{user.role}</Descriptions.Item>
                  <Descriptions.Item label="平台">
                    {platformLabel(user.clientPlatform)}
                  </Descriptions.Item>
                  <Descriptions.Item label="会员">
                    <Tag>{user.subscriptionTier || 'free'}</Tag>
                  </Descriptions.Item>
                  <Descriptions.Item label="足迹等级">
                    Lv.{user.level ?? 0} · {user.levelTitle || '-'}
                  </Descriptions.Item>
                  <Descriptions.Item label="足迹城市">{user.cityCount ?? 0} 座</Descriptions.Item>
                  <Descriptions.Item label="注册完成">
                    {user.registrationCompleted ? '是' : '否'}
                  </Descriptions.Item>
                  <Descriptions.Item label="状态">
                    {user.disabled ? '已禁用' : '正常'}
                  </Descriptions.Item>
                  <Descriptions.Item label="注册时间">{fmt(user.createdAt)}</Descriptions.Item>
                  <Descriptions.Item label="注销冷静期">
                    {fmt(user.pendingDeletionAt)}
                  </Descriptions.Item>
                  <Descriptions.Item label="登录密码">
                    {user.hasPassword ? (
                      <Space>
                        <Tag color="success">已设置</Tag>
                        <Typography.Text type="secondary">
                          {user.passwordSetAt
                            ? `设置于 ${fmt(user.passwordSetAt)}`
                            : '加密存储，无法查看原文'}
                        </Typography.Text>
                      </Space>
                    ) : (
                      <Tag>未设置</Tag>
                    )}
                  </Descriptions.Item>
                </Descriptions>
                <Space>
                  <Button onClick={toggleDisabled}>{user.disabled ? '启用账号' : '禁用账号'}</Button>
                  <Button
                    type="primary"
                    onClick={() => {
                      pwdForm.resetFields()
                      setPwdOpen(true)
                    }}
                  >
                    修改登录密码
                  </Button>
                </Space>
              </Space>
            ) : null,
          },
          {
            key: 'orders',
            label: '订单',
            children: (
              <Table
                rowKey="id"
                loading={ordersLoading}
                dataSource={orders}
                pagination={{
                  current: ordersPage,
                  total: ordersTotal,
                  pageSize: 10,
                  onChange: (p) => void loadOrders(p),
                }}
                columns={[
                  { title: '套餐', dataIndex: 'tier', width: 90 },
                  {
                    title: '金额',
                    dataIndex: 'amountCents',
                    width: 100,
                    render: (v: number) => money(v),
                  },
                  { title: '状态', dataIndex: 'status', width: 100 },
                  {
                    title: '订阅起止',
                    render: (_, r) => (
                      <span>
                        {fmt(r.subscriptionPeriodStart)} ~ {fmt(r.subscriptionPeriodEnd)}
                      </span>
                    ),
                  },
                  { title: '创建时间', dataIndex: 'createdAt', width: 160, render: (v) => fmt(v) },
                ]}
              />
            ),
          },
          {
            key: 'travels',
            label: '城市记录',
            children: (
              <Table
                rowKey="id"
                loading={travelsLoading}
                dataSource={travels}
                pagination={{
                  current: travelsPage,
                  total: travelsTotal,
                  pageSize: 10,
                  onChange: (p) => void loadTravels(p),
                }}
                columns={[
                  { title: '城市', dataIndex: 'name' },
                  { title: '状态', dataIndex: 'status', width: 100 },
                  {
                    title: '出行时间',
                    render: (_, r) => (
                      <span>
                        {r.visitStartDate || '-'} ~ {r.visitEndDate || '-'}
                      </span>
                    ),
                  },
                  {
                    title: '随感',
                    dataIndex: 'thought',
                    ellipsis: true,
                    render: (v?: string) => v || '-',
                  },
                  { title: '创建时间', dataIndex: 'createdAt', width: 160, render: (v) => fmt(v) },
                ]}
              />
            ),
          },
          {
            key: 'wishlist',
            label: '心愿',
            children: (
              <Table
                rowKey="id"
                loading={wishlistLoading}
                dataSource={wishlist}
                locale={{ emptyText: '暂无心愿' }}
                pagination={{
                  current: wishlistPage,
                  total: wishlistTotal,
                  pageSize: 10,
                  onChange: (p) => void loadWishlist(p),
                }}
                columns={[
                  { title: '城市', dataIndex: 'name', width: 140 },
                  {
                    title: '想法',
                    dataIndex: 'thought',
                    ellipsis: true,
                    render: (v?: string) => v || '-',
                  },
                  {
                    title: '备注',
                    dataIndex: 'notes',
                    ellipsis: true,
                    render: (v?: string) => v || '-',
                  },
                  { title: '创建时间', dataIndex: 'createdAt', width: 160, render: (v) => fmt(v) },
                  {
                    title: '操作',
                    width: 90,
                    render: (_, row) => (
                      <Button
                        size="small"
                        danger
                        onClick={() => {
                          modal.confirm({
                            title: '确认删除该心愿？',
                            onOk: async () => {
                              await adminApi.deleteWishlist(row.id)
                              message.success('已删除')
                              await loadWishlist(wishlistPage)
                            },
                          })
                        }}
                      >
                        删除
                      </Button>
                    ),
                  },
                ]}
              />
            ),
          },
          {
            key: 'photos',
            label: '照片审核',
            children: (
              <Space direction="vertical" style={{ width: '100%' }} size={16}>
                <Row gutter={[16, 16]}>
                  {photos.map((p) => (
                    <Col key={p.id} xs={24} sm={12} md={8} lg={6}>
                      <Card
                        loading={photosLoading}
                        size="small"
                        cover={
                          previews[p.id] ? (
                            <Image
                              src={previews[p.id]}
                              height={160}
                              style={{ objectFit: 'cover' }}
                            />
                          ) : (
                            <div style={{ height: 160, background: '#f5f5f5' }} />
                          )
                        }
                        actions={[
                          <Button
                            key="pass"
                            type="link"
                            size="small"
                            onClick={async () => {
                              await adminApi.moderatePhoto(p.id, 'PASS', '人工审核：PASS')
                              message.success('已通过')
                              await loadPhotos(photosPage)
                            }}
                          >
                            通过
                          </Button>,
                          <Button
                            key="block"
                            type="link"
                            size="small"
                            danger
                            onClick={async () => {
                              await adminApi.moderatePhoto(p.id, 'BLOCK', '人工审核：BLOCK')
                              message.success('已屏蔽')
                              await loadPhotos(photosPage)
                            }}
                          >
                            屏蔽
                          </Button>,
                        ]}
                      >
                        <Card.Meta
                          title={p.locationName || '未知城市'}
                          description={
                            <Space direction="vertical" size={0}>
                              <Tag>{p.moderationStatus}</Tag>
                              <Typography.Text type="secondary" style={{ fontSize: 12 }}>
                                {fmt(p.createdAt)}
                              </Typography.Text>
                            </Space>
                          }
                        />
                      </Card>
                    </Col>
                  ))}
                </Row>
                {!photosLoading && photos.length === 0 && (
                  <Typography.Text type="secondary">暂无照片</Typography.Text>
                )}
                {photosTotal > 0 && (
                  <Pagination
                    current={photosPage}
                    total={photosTotal}
                    pageSize={12}
                    onChange={(p) => void loadPhotos(p)}
                    showSizeChanger={false}
                  />
                )}
              </Space>
            ),
          },
          {
            key: 'postcards',
            label: '明信片额度',
            children: (
              <Card loading={quotaLoading} size="small">
                {quota ? (
                  <Space direction="vertical" size={12} style={{ width: '100%' }}>
                    <Descriptions bordered column={2} size="small">
                      <Descriptions.Item label="会员">{quota.tier}</Descriptions.Item>
                      <Descriptions.Item label="周期">{quota.periodKey}</Descriptions.Item>
                      <Descriptions.Item label="额度上限">{quota.limit}</Descriptions.Item>
                      <Descriptions.Item label="已用">{quota.used}</Descriptions.Item>
                      <Descriptions.Item label="周期剩余">{quota.remaining}</Descriptions.Item>
                      <Descriptions.Item label="积分余额">{quota.creditBalance}</Descriptions.Item>
                      <Descriptions.Item label="总剩余" span={2}>
                        {quota.totalRemaining}
                      </Descriptions.Item>
                    </Descriptions>
                    <Button
                      type="primary"
                      onClick={() => {
                        quotaForm.setFieldsValue({ usedCount: quota.used })
                        setQuotaOpen(true)
                      }}
                    >
                      修改已用次数
                    </Button>
                  </Space>
                ) : (
                  !quotaLoading && <Typography.Text type="secondary">暂无额度数据</Typography.Text>
                )}
              </Card>
            ),
          },
        ]}
      />

      <Modal
        title="修改明信片已用次数"
        open={quotaOpen}
        onCancel={() => setQuotaOpen(false)}
        onOk={() => void submitQuota()}
      >
        <Form form={quotaForm} layout="vertical">
          <Form.Item
            name="usedCount"
            label="当月已用次数"
            rules={[{ required: true, message: '请输入次数' }]}
          >
            <InputNumber min={0} style={{ width: '100%' }} />
          </Form.Item>
        </Form>
      </Modal>

      <Modal
        title="修改登录密码"
        open={pwdOpen}
        confirmLoading={pwdSaving}
        onCancel={() => setPwdOpen(false)}
        onOk={() => void submitPassword()}
        destroyOnClose
      >
        <Typography.Paragraph type="secondary">
          密码经加密存储，无法查看原文。新密码至少 8 位，且包含字母和数字。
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
