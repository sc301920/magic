import { App, Button, Input, Select, Space, Table, Tag, Typography } from 'antd'
import { useEffect, useState } from 'react'
import { adminApi, money } from '@/api/admin'
import type { AdminOrderItem } from '@/types/admin'
import dayjs from 'dayjs'

export default function OrdersPage() {
  const { message } = App.useApp()
  const [loading, setLoading] = useState(false)
  const [keyword, setKeyword] = useState('')
  const [status, setStatus] = useState<string>()
  const [page, setPage] = useState(1)
  const [total, setTotal] = useState(0)
  const [rows, setRows] = useState<AdminOrderItem[]>([])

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

  return (
    <Space direction="vertical" size={16} style={{ width: '100%' }}>
      <Typography.Title level={4} style={{ margin: 0 }}>
        用户订单
      </Typography.Title>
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
        pagination={{
          current: page,
          total,
          pageSize: 20,
          onChange: (p) => void load(p),
        }}
        columns={[
          {
            title: '用户',
            render: (_, r) => (
              <div>
                <div>{r.userName || '-'}</div>
                <Typography.Text type="secondary">{r.userPhone}</Typography.Text>
              </div>
            ),
          },
          { title: '套餐', dataIndex: 'tier' },
          { title: '周期', dataIndex: 'billingCycle', render: (v) => v || '-' },
          { title: '金额', dataIndex: 'amountCents', render: (v: number) => money(v) },
          { title: '渠道', dataIndex: 'paymentChannel', render: (v) => v || '-' },
          {
            title: '状态',
            dataIndex: 'status',
            render: (v: string) => (
              <Tag color={v === 'succeeded' ? 'success' : v === 'failed' ? 'error' : 'processing'}>
                {v}
              </Tag>
            ),
          },
          {
            title: '支付时间',
            render: (_, r) =>
              dayjs(r.paidAt || r.createdAt).isValid()
                ? dayjs(r.paidAt || r.createdAt).format('YYYY-MM-DD HH:mm')
                : '-',
          },
        ]}
      />
    </Space>
  )
}
