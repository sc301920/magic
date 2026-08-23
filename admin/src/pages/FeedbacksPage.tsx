import { App, Button, Input, Modal, Select, Space, Table, Tag, Typography } from 'antd'
import { useEffect, useState } from 'react'
import { adminApi } from '@/api/admin'
import type { AdminFeedbackItem, AdminFeedbackMessage } from '@/types/admin'
import { notifyAdminBadgesChanged } from '@/utils/feedbackPending'
import dayjs from 'dayjs'

const STATUS_OPTIONS = [
  { value: 'OPEN', label: '待处理' },
  { value: 'REPLIED', label: '已回复' },
  { value: 'CLOSED', label: '已关闭' },
]

function statusLabel(status: string) {
  return STATUS_OPTIONS.find((o) => o.value === status)?.label ?? status
}

function statusColor(status: string) {
  if (status === 'REPLIED') return 'success'
  if (status === 'CLOSED') return 'default'
  return 'warning'
}

function isStaff(sender: string) {
  return sender?.toUpperCase() === 'STAFF'
}

function timelineOf(item: AdminFeedbackItem): AdminFeedbackMessage[] {
  if (item.messages && item.messages.length > 0) {
    return item.messages
  }
  const out: AdminFeedbackMessage[] = [
    {
      id: `${item.id}-user`,
      sender: 'USER',
      content: item.content,
      createdAt: item.createdAt,
    },
  ]
  if (item.reply?.trim()) {
    out.push({
      id: `${item.id}-staff`,
      sender: 'STAFF',
      content: item.reply.trim(),
      createdAt: item.repliedAt || item.createdAt,
    })
  }
  return out
}

function previewReply(item: AdminFeedbackItem) {
  const messages = timelineOf(item)
  for (let i = messages.length - 1; i >= 0; i--) {
    if (isStaff(messages[i].sender)) {
      return messages[i].content
    }
  }
  return item.reply || ''
}

export default function FeedbacksPage() {
  const { message } = App.useApp()
  const [loading, setLoading] = useState(false)
  const [keyword, setKeyword] = useState('')
  const [status, setStatus] = useState<string | undefined>('OPEN')
  const [page, setPage] = useState(1)
  const [total, setTotal] = useState(0)
  const [rows, setRows] = useState<AdminFeedbackItem[]>([])
  const [current, setCurrent] = useState<AdminFeedbackItem | null>(null)
  const [reply, setReply] = useState('')
  const [submitting, setSubmitting] = useState(false)

  const load = async (
    nextPage = page,
    overrides?: { keyword?: string; status?: string | undefined },
  ) => {
    setLoading(true)
    try {
      const nextKeyword = overrides?.keyword ?? keyword
      const nextStatus = overrides && 'status' in overrides ? overrides.status : status
      const data = await adminApi.listFeedbacks({
        keyword: nextKeyword || undefined,
        status: nextStatus,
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
        用户反馈
      </Typography.Title>
      <Space wrap>
        <Input.Search
          placeholder="内容 / 用户"
          allowClear
          style={{ width: 240 }}
          onSearch={(v) => {
            setKeyword(v)
            void load(1, { keyword: v })
          }}
          onChange={(e) => setKeyword(e.target.value)}
        />
        <Select
          allowClear
          placeholder="全部状态"
          style={{ width: 140 }}
          value={status}
          options={STATUS_OPTIONS}
          onChange={(v) => {
            setStatus(v)
            void load(1, { status: v })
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
          {
            title: '反馈内容',
            dataIndex: 'content',
            ellipsis: true,
            render: (v: string, r) => {
              const count = timelineOf(r).length
              return (
                <div>
                  <div>{v}</div>
                  {count > 1 && (
                    <Typography.Text type="secondary" style={{ fontSize: 12 }}>
                      共 {count} 条对话
                    </Typography.Text>
                  )}
                </div>
              )
            },
          },
          {
            title: '状态',
            dataIndex: 'status',
            width: 100,
            render: (v: string) => <Tag color={statusColor(v)}>{statusLabel(v)}</Tag>,
          },
          {
            title: '最新回复',
            width: 220,
            ellipsis: true,
            render: (_, r) => {
              const text = previewReply(r)
              return text || <Typography.Text type="secondary">未回复</Typography.Text>
            },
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
                  setReply('')
                }}
              >
                回复
              </Button>
            ),
          },
        ]}
      />

      <Modal
        title="反馈对话"
        open={Boolean(current)}
        width={640}
        confirmLoading={submitting}
        onCancel={() => {
          setCurrent(null)
          setReply('')
        }}
        onOk={async () => {
          if (!current) return
          const text = reply.trim()
          if (!text) {
            message.warning('请填写回复内容')
            return
          }
          setSubmitting(true)
          try {
            await adminApi.replyFeedback(current.id, text)
            message.success('已回复')
            setCurrent(null)
            setReply('')
            await load()
            notifyAdminBadgesChanged()
          } catch (e) {
            message.error(e instanceof Error ? e.message : '回复失败')
          } finally {
            setSubmitting(false)
          }
        }}
        okText="发送回复"
      >
        {current && (
          <Space direction="vertical" size={16} style={{ width: '100%' }}>
            <div>
              <Typography.Text type="secondary">
                {current.userName || '-'} · {current.userPhone || '-'} ·{' '}
                {statusLabel(current.status)}
              </Typography.Text>
            </div>
            <div
              style={{
                maxHeight: 360,
                overflowY: 'auto',
                padding: 12,
                background: '#f5f7fa',
                borderRadius: 8,
                display: 'flex',
                flexDirection: 'column',
                gap: 12,
              }}
            >
              {timelineOf(current).map((msg) => {
                const staff = isStaff(msg.sender)
                return (
                  <div
                    key={msg.id || `${msg.sender}-${msg.createdAt}-${msg.content}`}
                    style={{
                      display: 'flex',
                      justifyContent: staff ? 'flex-start' : 'flex-end',
                    }}
                  >
                    <div
                      style={{
                        maxWidth: '78%',
                        padding: '10px 12px',
                        borderRadius: 10,
                        background: staff ? '#fff' : '#1677ff',
                        color: staff ? '#111' : '#fff',
                        boxShadow: '0 1px 2px rgba(0,0,0,0.06)',
                      }}
                    >
                      <div
                        style={{
                          fontSize: 12,
                          marginBottom: 4,
                          opacity: 0.75,
                          color: staff ? '#888' : 'rgba(255,255,255,0.85)',
                        }}
                      >
                        {staff ? '客服' : '用户'}
                        {msg.createdAt
                          ? ` · ${dayjs(msg.createdAt).format('MM-DD HH:mm')}`
                          : ''}
                      </div>
                      <div style={{ whiteSpace: 'pre-wrap', lineHeight: 1.5 }}>{msg.content}</div>
                    </div>
                  </div>
                )
              })}
            </div>
            <Input.TextArea
              rows={4}
              value={reply}
              onChange={(e) => setReply(e.target.value)}
              placeholder="填写本次客服回复（不会覆盖历史对话）"
              maxLength={2000}
              showCount
            />
          </Space>
        )}
      </Modal>
    </Space>
  )
}
