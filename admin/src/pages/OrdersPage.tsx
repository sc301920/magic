import { App, Button, Descriptions, Input, InputNumber, Modal, Select, Space, Table, Tag, Typography } from 'antd'
import { useEffect, useState } from 'react'
import { adminApi, money } from '@/api/admin'
import type { AdminOrderItem } from '@/types/admin'
import dayjs from 'dayjs'

function fmt(v?: string) {
  return v && dayjs(v).isValid() ? dayjs(v).format('YYYY-MM-DD HH:mm') : '-'
}

export default function OrdersPage() {
  const { message, modal } = App.useApp()
  const [loading, setLoading] = useState(false)
  const [keyword, setKeyword] = useState('')
  const [status, setStatus] = useState<string>()
  const [page, setPage] = useState(1)
  const [total, setTotal] = useState(0)
  const [rows, setRows] = useState<AdminOrderItem[]>([])
  const [extendOpen, setExtendOpen] = useState(false)
  const [extendRow, setExtendRow] = useState<AdminOrderItem>()
  const [extendDays, setExtendDays] = useState(30)
  const [extendPreview, setExtendPreview] = useState<{
    previousPeriodEnd?: string
    currentPeriodEnd?: string
  }>()

  const load = async (nextPage = page) => {
    setLoading(true)
    try {
      const data = await adminApi.listOrders({
        keyword,
        status,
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

  const handleRefund = (row: AdminOrderItem) => {
    modal.confirm({
      title: '确认退款？',
      content: `将为用户 ${row.userName || row.userPhone} 的 ${row.tier} 订单执行退款，并降级为免费版。`,
      okType: 'danger',
      onOk: async () => {
        await adminApi.refundOrder(row.id)
        message.success('退款成功')
        await load()
      },
    })
  }

  const openExtend = (row: AdminOrderItem) => {
    setExtendRow(row)
    setExtendDays(30)
    setExtendPreview(undefined)
    setExtendOpen(true)
  }

  const submitExtend = async () => {
    if (!extendRow?.userId || extendDays <= 0) return
    const res = await adminApi.extendSubscription(extendRow.userId, extendDays)
    setExtendPreview({
      previousPeriodEnd: res.previousPeriodEnd,
      currentPeriodEnd: res.currentPeriodEnd,
    })
    message.success('已补时长')
    await load()
  }

  const previewEnd =
    extendRow?.subscriptionPeriodEnd && extendDays > 0
      ? dayjs(extendRow.subscriptionPeriodEnd).add(extendDays, 'day').format('YYYY-MM-DD HH:mm')
      : extendRow?.subscriptionPeriodEnd
        ? dayjs(extendRow.subscriptionPeriodEnd).format('YYYY-MM-DD HH:mm')
        : '-'

  return (
    <Space direction="vertical" size={16} style={{ width: '100%' }}>
      <Typography.Title level={4} style={{ margin: 0 }}>
        订单管理
      </Typography.Title>
      <Typography.Text type="secondary">含订阅起止时间，支持退款与补时长</Typography.Text>
      <Space wrap>
        <Input.Search
          placeholder="用户昵称 / 手机号"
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
          placeholder="状态"
          style={{ width: 160 }}
          options={['pending', 'succeeded', 'failed', 'refunded'].map((s) => ({
            value: s,
            label: s,
          }))}
          onChange={setStatus}
        />
        <Button type="primary" onClick={() => void load(1)}>
          查询
        </Button>
      </Space>
      <Table
        rowKey="id"
        loading={loading}
        dataSource={rows}
        locale={{ emptyText: '暂无订单（用户订阅成功后会写入）' }}
        scroll={{ x: 1300 }}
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
            width: 160,
            render: (_, r) => (
              <div>
                <div>{r.userName || '-'}</div>
                <Typography.Text type="secondary">{r.userPhone}</Typography.Text>
              </div>
            ),
          },
          { title: '套餐', dataIndex: 'tier', width: 80 },
          { title: '周期', dataIndex: 'billingCycle', width: 80, render: (v) => v || '-' },
          { title: '金额', dataIndex: 'amountCents', width: 100, render: (v: number) => money(v) },
          {
            title: '订阅起始',
            dataIndex: 'subscriptionPeriodStart',
            width: 150,
            render: (v?: string) => fmt(v),
          },
          {
            title: '订阅截止',
            dataIndex: 'subscriptionPeriodEnd',
            width: 150,
            render: (v?: string) => fmt(v),
          },
          { title: '渠道', dataIndex: 'paymentChannel', width: 90, render: (v) => v || '-' },
          {
            title: '状态',
            dataIndex: 'status',
            width: 100,
            render: (v: string) => (
              <Tag
                color={
                  v === 'succeeded'
                    ? 'success'
                    : v === 'failed'
                      ? 'error'
                      : v === 'refunded'
                        ? 'default'
                        : 'processing'
                }
              >
                {v}
              </Tag>
            ),
          },
          {
            title: '支付时间',
            width: 150,
            render: (_, r) => fmt(r.paidAt || r.createdAt),
          },
          {
            title: '操作',
            fixed: 'right',
            width: 180,
            render: (_, row) => (
              <Space>
                <Button
                  size="small"
                  danger
                  disabled={row.status !== 'succeeded'}
                  onClick={() => handleRefund(row)}
                >
                  退款
                </Button>
                <Button size="small" onClick={() => openExtend(row)}>
                  补时长
                </Button>
              </Space>
            ),
          },
        ]}
      />

      <Modal
        title="补时长"
        open={extendOpen}
        onCancel={() => setExtendOpen(false)}
        onOk={() => void submitExtend()}
        okText="确认补时长"
        width={520}
      >
        {extendRow && (
          <Space direction="vertical" style={{ width: '100%', marginTop: 16 }} size={12}>
            <Typography.Text>
              用户：{extendRow.userName || extendRow.userPhone} · 套餐 {extendRow.tier}
            </Typography.Text>
            <Descriptions column={1} size="small" bordered>
              <Descriptions.Item label="当前起始时间">
                {fmt(extendRow.subscriptionPeriodStart)}
              </Descriptions.Item>
              <Descriptions.Item label="当前截止时间">
                {fmt(extendRow.subscriptionPeriodEnd)}
              </Descriptions.Item>
              <Descriptions.Item label="预计延长后截止">
                {extendPreview?.currentPeriodEnd
                  ? fmt(extendPreview.currentPeriodEnd)
                  : previewEnd}
              </Descriptions.Item>
            </Descriptions>
            <Space>
              <Typography.Text>延长天数：</Typography.Text>
              <InputNumber
                min={1}
                max={3650}
                value={extendDays}
                onChange={(v) => setExtendDays(v ?? 30)}
              />
            </Space>
            {extendPreview && (
              <Typography.Text type="success">
                已更新：{fmt(extendPreview.previousPeriodEnd)} → {fmt(extendPreview.currentPeriodEnd)}
              </Typography.Text>
            )}
          </Space>
        )}
      </Modal>
    </Space>
  )
}
