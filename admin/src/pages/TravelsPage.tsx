import { App, Button, Input, Select, Space, Table, Tag, Typography } from 'antd'
import { useEffect, useState } from 'react'
import { adminApi } from '@/api/admin'
import type { AdminTravelItem } from '@/types/admin'
import dayjs from 'dayjs'

export default function TravelsPage() {
  const { message } = App.useApp()
  const [loading, setLoading] = useState(false)
  const [keyword, setKeyword] = useState('')
  const [status, setStatus] = useState<string>()
  const [page, setPage] = useState(1)
  const [total, setTotal] = useState(0)
  const [rows, setRows] = useState<AdminTravelItem[]>([])

  const load = async (nextPage = page) => {
    setLoading(true)
    try {
      const data = await adminApi.listTravels({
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
        旅行记录
      </Typography.Title>
      <Space wrap>
        <Input.Search
          placeholder="城市 / 用户昵称 / 手机号"
          allowClear
          style={{ width: 280 }}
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
          options={['visited', 'wishlist', 'planned'].map((s) => ({ value: s, label: s }))}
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
        pagination={{
          current: page,
          total,
          pageSize: 20,
          onChange: (p) => void load(p),
        }}
        columns={[
          { title: '城市', dataIndex: 'name' },
          {
            title: '用户',
            render: (_, r) => (
              <div>
                <div>{r.userName || '-'}</div>
                <Typography.Text type="secondary">{r.userPhone}</Typography.Text>
              </div>
            ),
          },
          {
            title: '状态',
            dataIndex: 'status',
            render: (v: string) => <Tag>{v}</Tag>,
          },
          {
            title: '出行日期',
            render: (_, r) => `${r.visitStartDate || '-'} ~ ${r.visitEndDate || '-'}`,
          },
          {
            title: '随感',
            dataIndex: 'thought',
            render: (v?: string) => (v ? v.slice(0, 80) : '-'),
          },
          {
            title: '内容审核',
            dataIndex: 'moderationStatus',
            render: (v?: string) => (v ? <Tag>{v}</Tag> : '-'),
          },
          {
            title: '创建时间',
            dataIndex: 'createdAt',
            render: (v?: string) => (v ? dayjs(v).format('YYYY-MM-DD HH:mm') : '-'),
          },
        ]}
      />
    </Space>
  )
}
