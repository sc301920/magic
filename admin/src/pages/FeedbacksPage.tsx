import { App, Button, Input, Modal, Select, Space, Table, Tag, Typography } from 'antd'
import { useEffect, useState } from 'react'
import { adminApi } from '@/api/admin'
import type { AdminFeedbackItem } from '@/types/admin'
import dayjs from 'dayjs'

export default function FeedbacksPage() {
  const { message } = App.useApp()
  const [loading, setLoading] = useState(false)
  const [keyword, setKeyword] = useState('')
  const [status, setStatus] = useState<string>()
  const [page, setPage] = useState(1)
  const [total, setTotal] = useState(0)
  const [rows, setRows] = useState<AdminFeedbackItem[]>([])
  const [current, setCurrent] = useState<AdminFeedbackItem | null>(null)
  const [reply, setReply] = useState('')

  const load = async (nextPage = page) => {
    setLoading(true)
    try {
      const data = await adminApi.listFeedbacks({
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
        反馈列表
      </Typography.Title>
      <Space wrap>
        <Input.Search
          placeholder="内容 / 用户"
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
          style={{ width: 140 }}
          options={['OPEN', 'REPLIED', 'CLOSED'].map((s) => ({ value: s, label: s }))}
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
          {
            title: '用户',
            render: (_, r) => (
              <div>
                <div>{r.userName || '-'}</div>
                <Typography.Text type="secondary">{r.userPhone}</Typography.Text>
              </div>
            ),
          },
          { title: '反馈内容', dataIndex: 'content' },
          {
            title: '状态',
            dataIndex: 'status',
            width: 100,
            render: (v: string) => (
              <Tag color={v === 'REPLIED' ? 'success' : 'processing'}>{v}</Tag>
            ),
          },
          {
            title: '客服回复',
            dataIndex: 'reply',
            render: (v?: string) => v || <Typography.Text type="secondary">未回复</Typography.Text>,
          },
          {
            title: '时间',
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
                onClick={() => {
                  setCurrent(row)
                  setReply(row.reply || '')
                }}
              >
                回复
              </Button>
            ),
          },
        ]}
      />

      <Modal
        title="回复反馈"
        open={Boolean(current)}
        onCancel={() => setCurrent(null)}
        onOk={async () => {
          if (!current) return
          try {
            await adminApi.replyFeedback(current.id, reply)
            message.success('已回复')
            setCurrent(null)
            await load()
          } catch (e) {
            message.error(e instanceof Error ? e.message : '回复失败')
          }
        }}
      >
        <Typography.Paragraph>{current?.content}</Typography.Paragraph>
        <Input.TextArea
          rows={5}
          value={reply}
          onChange={(e) => setReply(e.target.value)}
          placeholder="填写客服回复"
        />
      </Modal>
    </Space>
  )
}
