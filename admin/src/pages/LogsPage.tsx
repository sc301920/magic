import { App, Button, Input, InputNumber, Select, Space, Table, Tag, Typography } from 'antd'
import { useEffect, useState } from 'react'
import { adminApi } from '@/api/admin'
import type { AdminRequestLogItem } from '@/types/admin'
import dayjs from 'dayjs'

const METHODS = ['GET', 'POST', 'PUT', 'PATCH', 'DELETE']

export default function LogsPage() {
  const { message } = App.useApp()
  const [loading, setLoading] = useState(false)
  const [method, setMethod] = useState<string>()
  const [path, setPath] = useState('')
  const [statusCode, setStatusCode] = useState<number>()
  const [page, setPage] = useState(1)
  const [total, setTotal] = useState(0)
  const [rows, setRows] = useState<AdminRequestLogItem[]>([])

  const load = async (nextPage = page) => {
    setLoading(true)
    try {
      const data = await adminApi.listLogs({
        method,
        path: path || undefined,
        statusCode,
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

  const statusColor = (code: number) => {
    if (code >= 500) return 'error'
    if (code >= 400) return 'warning'
    if (code >= 200 && code < 300) return 'success'
    return 'default'
  }

  return (
    <Space direction="vertical" size={16} style={{ width: '100%' }}>
      <Typography.Title level={4} style={{ margin: 0 }}>
        日志管理
      </Typography.Title>
      <Typography.Text type="secondary">查看所有 API 请求日志（/v1/**）</Typography.Text>
      <Space wrap>
        <Select
          allowClear
          placeholder="方法"
          style={{ width: 120 }}
          options={METHODS.map((m) => ({ value: m, label: m }))}
          onChange={setMethod}
        />
        <Input
          placeholder="路径关键词"
          allowClear
          style={{ width: 220 }}
          value={path}
          onChange={(e) => setPath(e.target.value)}
        />
        <InputNumber
          placeholder="状态码"
          min={100}
          max={599}
          style={{ width: 120 }}
          onChange={(v) => setStatusCode(v ?? undefined)}
        />
        <Button type="primary" onClick={() => void load(1)}>
          查询
        </Button>
      </Space>
      <Table
        rowKey="id"
        loading={loading}
        dataSource={rows}
        scroll={{ x: 1200 }}
        pagination={{
          current: page,
          total,
          pageSize: 20,
          onChange: (p) => void load(p),
        }}
        columns={[
          {
            title: '时间',
            width: 160,
            render: (_, r) =>
              r.createdAt ? dayjs(r.createdAt).format('YYYY-MM-DD HH:mm:ss') : '-',
          },
          {
            title: '方法',
            dataIndex: 'method',
            width: 80,
            render: (v: string) => <Tag>{v}</Tag>,
          },
          {
            title: '路径',
            dataIndex: 'path',
            ellipsis: true,
          },
          {
            title: 'Query',
            dataIndex: 'queryString',
            width: 180,
            ellipsis: true,
            render: (v?: string) => v || '-',
          },
          {
            title: '状态',
            dataIndex: 'statusCode',
            width: 80,
            render: (v: number) => <Tag color={statusColor(v)}>{v}</Tag>,
          },
          {
            title: '耗时',
            dataIndex: 'durationMs',
            width: 90,
            render: (v: number) => `${v} ms`,
          },
          {
            title: '用户 ID',
            dataIndex: 'userId',
            width: 280,
            ellipsis: true,
            render: (v?: string) => v || '-',
          },
          {
            title: 'IP',
            dataIndex: 'clientIp',
            width: 130,
            render: (v?: string) => v || '-',
          },
        ]}
      />
    </Space>
  )
}
