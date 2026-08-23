import { App, Button, Input, Space, Table, Typography } from 'antd'
import { useEffect, useState } from 'react'
import { adminApi } from '@/api/admin'
import type { AdminWishlistItem } from '@/types/admin'
import dayjs from 'dayjs'

export default function WishlistPage() {
  const { message, modal } = App.useApp()
  const [loading, setLoading] = useState(false)
  const [keyword, setKeyword] = useState('')
  const [page, setPage] = useState(1)
  const [total, setTotal] = useState(0)
  const [rows, setRows] = useState<AdminWishlistItem[]>([])

  const load = async (nextPage = page) => {
    setLoading(true)
    try {
      const data = await adminApi.listWishlist({
        keyword,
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
        心愿管理
      </Typography.Title>
      <Typography.Text type="secondary">管理所有 App 用户的心愿清单（想去城市）</Typography.Text>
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
        <Button type="primary" onClick={() => void load(1)}>
          查询
        </Button>
      </Space>
      <Table
        rowKey="id"
        loading={loading}
        dataSource={rows}
        locale={{ emptyText: '暂无心愿记录' }}
        pagination={{
          current: page,
          total,
          pageSize: 20,
          onChange: (p) => void load(p),
        }}
        columns={[
          { title: '城市', dataIndex: 'name', width: 120 },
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
            title: '备注',
            dataIndex: 'notes',
            ellipsis: true,
            render: (v?: string) => v || '-',
          },
          {
            title: '随想',
            dataIndex: 'thought',
            ellipsis: true,
            render: (v?: string) => (v ? v.slice(0, 80) : '-'),
          },
          {
            title: '创建时间',
            dataIndex: 'createdAt',
            width: 160,
            render: (v?: string) => (v ? dayjs(v).format('YYYY-MM-DD HH:mm') : '-'),
          },
          {
            title: '操作',
            width: 100,
            render: (_, row) => (
              <Button
                size="small"
                danger
                onClick={() => {
                  modal.confirm({
                    title: `确认删除「${row.name}」心愿？`,
                    onOk: async () => {
                      await adminApi.deleteWishlist(row.id)
                      message.success('已删除')
                      await load()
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
    </Space>
  )
}
