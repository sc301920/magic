import { App, Button, Input, Select, Space, Table, Tabs, Tag, Typography } from 'antd'
import { useEffect, useState } from 'react'
import { adminApi } from '@/api/admin'
import type { AdminSmsOtpItem, AdminSmsSendLogItem } from '@/types/admin'
import dayjs from 'dayjs'

const PURPOSES = [
  { value: 'login', label: '登录' },
  { value: 'reset_password', label: '重置密码' },
]

function purposeLabel(p?: string) {
  return PURPOSES.find((x) => x.value === p)?.label || p || '-'
}

function otpStatusTag(status: string) {
  switch (status) {
    case 'VALID':
      return <Tag color="success">有效</Tag>
    case 'EXPIRED':
      return <Tag color="default">已过期</Tag>
    case 'CONSUMED':
      return <Tag color="blue">已使用</Tag>
    default:
      return <Tag>{status}</Tag>
  }
}

function fmt(v?: string) {
  return v && dayjs(v).isValid() ? dayjs(v).format('YYYY-MM-DD HH:mm:ss') : '-'
}

export default function SmsPage() {
  const { message } = App.useApp()
  const [tab, setTab] = useState('otps')

  const [otpPhone, setOtpPhone] = useState('')
  const [otpPurpose, setOtpPurpose] = useState<string>()
  const [otpLoading, setOtpLoading] = useState(false)
  const [otpPage, setOtpPage] = useState(1)
  const [otpTotal, setOtpTotal] = useState(0)
  const [otpRows, setOtpRows] = useState<AdminSmsOtpItem[]>([])

  const [logPhone, setLogPhone] = useState('')
  const [logPurpose, setLogPurpose] = useState<string>()
  const [logSuccess, setLogSuccess] = useState<boolean>()
  const [logLoading, setLogLoading] = useState(false)
  const [logPage, setLogPage] = useState(1)
  const [logTotal, setLogTotal] = useState(0)
  const [logRows, setLogRows] = useState<AdminSmsSendLogItem[]>([])

  const loadOtps = async (nextPage = otpPage) => {
    setOtpLoading(true)
    try {
      const data = await adminApi.listSmsOtps({
        phone: otpPhone || undefined,
        purpose: otpPurpose,
        page: nextPage - 1,
        size: 20,
      })
      setOtpRows(data.items)
      setOtpTotal(data.total)
      setOtpPage(nextPage)
    } catch (e) {
      message.error(e instanceof Error ? e.message : '加载失败')
    } finally {
      setOtpLoading(false)
    }
  }

  const loadLogs = async (nextPage = logPage) => {
    setLogLoading(true)
    try {
      const data = await adminApi.listSmsLogs({
        phone: logPhone || undefined,
        purpose: logPurpose,
        success: logSuccess,
        page: nextPage - 1,
        size: 20,
      })
      setLogRows(data.items)
      setLogTotal(data.total)
      setLogPage(nextPage)
    } catch (e) {
      message.error(e instanceof Error ? e.message : '加载失败')
    } finally {
      setLogLoading(false)
    }
  }

  useEffect(() => {
    void loadOtps(1)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [])

  useEffect(() => {
    if (tab === 'logs' && logRows.length === 0) void loadLogs(1)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [tab])

  return (
    <Space direction="vertical" size={16} style={{ width: '100%' }}>
      <div>
        <Typography.Title level={4} style={{ margin: 0 }}>
          短信验证码管理
        </Typography.Title>
        <Typography.Text type="secondary">
          查看验证码发送记录。明文验证码仅在本地/开发环境（开启 plaintext 日志）可见。
        </Typography.Text>
      </div>

      <Tabs
        activeKey={tab}
        onChange={setTab}
        items={[
          {
            key: 'otps',
            label: '验证码记录',
            children: (
              <Space direction="vertical" size={16} style={{ width: '100%' }}>
                <Space wrap>
                  <Input
                    placeholder="手机号"
                    allowClear
                    style={{ width: 200 }}
                    value={otpPhone}
                    onChange={(e) => setOtpPhone(e.target.value)}
                  />
                  <Select
                    allowClear
                    placeholder="用途"
                    style={{ width: 140 }}
                    options={PURPOSES}
                    value={otpPurpose}
                    onChange={setOtpPurpose}
                  />
                  <Button type="primary" onClick={() => void loadOtps(1)}>
                    查询
                  </Button>
                </Space>
                <Table
                  rowKey="id"
                  loading={otpLoading}
                  dataSource={otpRows}
                  pagination={{
                    current: otpPage,
                    total: otpTotal,
                    pageSize: 20,
                    onChange: (p) => void loadOtps(p),
                  }}
                  columns={[
                    {
                      title: '手机号',
                      dataIndex: 'phone',
                      width: 160,
                    },
                    {
                      title: '用途',
                      dataIndex: 'purpose',
                      width: 110,
                      render: (v?: string) => purposeLabel(v),
                    },
                    {
                      title: '验证码',
                      dataIndex: 'code',
                      width: 100,
                      render: (v?: string) =>
                        v ? (
                          <Typography.Text copyable code>
                            {v}
                          </Typography.Text>
                        ) : (
                          <Typography.Text type="secondary">不可见</Typography.Text>
                        ),
                    },
                    {
                      title: '状态',
                      dataIndex: 'status',
                      width: 100,
                      render: (v: string) => otpStatusTag(v),
                    },
                    {
                      title: '尝试',
                      width: 90,
                      render: (_, row) => `${row.attempts}/${row.maxAttempts}`,
                    },
                    {
                      title: '过期时间',
                      dataIndex: 'expiresAt',
                      width: 170,
                      render: fmt,
                    },
                    {
                      title: '使用时间',
                      dataIndex: 'consumedAt',
                      width: 170,
                      render: fmt,
                    },
                    {
                      title: '发送时间',
                      dataIndex: 'createdAt',
                      width: 170,
                      render: fmt,
                    },
                  ]}
                  scroll={{ x: 1100 }}
                />
              </Space>
            ),
          },
          {
            key: 'logs',
            label: '发送日志',
            children: (
              <Space direction="vertical" size={16} style={{ width: '100%' }}>
                <Space wrap>
                  <Input
                    placeholder="手机号"
                    allowClear
                    style={{ width: 200 }}
                    value={logPhone}
                    onChange={(e) => setLogPhone(e.target.value)}
                  />
                  <Select
                    allowClear
                    placeholder="用途"
                    style={{ width: 140 }}
                    options={PURPOSES}
                    value={logPurpose}
                    onChange={setLogPurpose}
                  />
                  <Select
                    allowClear
                    placeholder="结果"
                    style={{ width: 120 }}
                    options={[
                      { value: true, label: '成功' },
                      { value: false, label: '失败' },
                    ]}
                    value={logSuccess}
                    onChange={setLogSuccess}
                  />
                  <Button type="primary" onClick={() => void loadLogs(1)}>
                    查询
                  </Button>
                </Space>
                <Table
                  rowKey="id"
                  loading={logLoading}
                  dataSource={logRows}
                  pagination={{
                    current: logPage,
                    total: logTotal,
                    pageSize: 20,
                    onChange: (p) => void loadLogs(p),
                  }}
                  columns={[
                    { title: '手机号', dataIndex: 'phone', width: 160 },
                    {
                      title: '用途',
                      dataIndex: 'purpose',
                      width: 110,
                      render: (v?: string) => purposeLabel(v),
                    },
                    {
                      title: '结果',
                      dataIndex: 'success',
                      width: 90,
                      render: (v: boolean) =>
                        v ? <Tag color="success">成功</Tag> : <Tag color="error">失败</Tag>,
                    },
                    {
                      title: '失败原因',
                      dataIndex: 'failureReason',
                      ellipsis: true,
                      render: (v?: string) => v || '-',
                    },
                    {
                      title: '验证码 ID',
                      dataIndex: 'otpRequestId',
                      width: 280,
                      ellipsis: true,
                      render: (v?: string) => v || '-',
                    },
                    {
                      title: '时间',
                      dataIndex: 'createdAt',
                      width: 170,
                      render: fmt,
                    },
                  ]}
                  scroll={{ x: 1000 }}
                />
              </Space>
            ),
          },
        ]}
      />
    </Space>
  )
}
