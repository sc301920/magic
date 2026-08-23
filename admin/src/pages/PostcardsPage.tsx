import { App, Button, Form, Input, InputNumber, Modal, Space, Switch, Table, Tag, Typography } from 'antd'
import { useEffect, useState } from 'react'
import { adminApi } from '@/api/admin'
import type { AdminPostcardQuotaItem } from '@/types/admin'

export default function PostcardsPage() {
  const { message } = App.useApp()
  const [loading, setLoading] = useState(false)
  const [keyword, setKeyword] = useState('')
  const [page, setPage] = useState(1)
  const [total, setTotal] = useState(0)
  const [rows, setRows] = useState<AdminPostcardQuotaItem[]>([])
  const [open, setOpen] = useState(false)
  const [editing, setEditing] = useState<AdminPostcardQuotaItem>()
  const [usedCount, setUsedCount] = useState(0)
  const [form] = Form.useForm()

  const load = async (nextPage = page) => {
    setLoading(true)
    try {
      const data = await adminApi.listPostcardQuota({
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

  const openEdit = (row: AdminPostcardQuotaItem) => {
    setEditing(row)
    setUsedCount(row.used)
    form.setFieldsValue({ usedCount: row.used })
    setOpen(true)
  }

  const submit = async () => {
    if (!editing) return
    const values = await form.validateFields()
    await adminApi.updatePostcardQuota(editing.userId, values.usedCount)
    message.success('已更新当月明信片次数')
    setOpen(false)
    await load()
  }

  return (
    <Space direction="vertical" size={16} style={{ width: '100%' }}>
      <Typography.Title level={4} style={{ margin: 0 }}>
        明信片额度
      </Typography.Title>
      <Typography.Text type="secondary">
        查看并修改用户当前周期的 AI 明信片已用次数（Free 为终身周期，会员为自然月）
      </Typography.Text>
      <Space wrap>
        <Input.Search
          placeholder="昵称 / 手机号"
          allowClear
          style={{ width: 240 }}
          onSearch={(v) => {
            setKeyword(v)
            void load(1)
          }}
        />
        <Button type="primary" onClick={() => void load(1)}>
          查询
        </Button>
      </Space>
      <Table
        rowKey="userId"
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
          { title: '会员', dataIndex: 'tier', width: 80, render: (v) => <Tag>{v}</Tag> },
          { title: '周期', dataIndex: 'periodKey', width: 100 },
          { title: '套餐限额', dataIndex: 'limit', width: 90 },
          { title: '已用', dataIndex: 'used', width: 70 },
          { title: '套餐剩余', dataIndex: 'remaining', width: 90 },
          { title: '加购余额', dataIndex: 'creditBalance', width: 90 },
          { title: '总剩余', dataIndex: 'totalRemaining', width: 80 },
          {
            title: '操作',
            width: 100,
            render: (_, row) => (
              <Button size="small" onClick={() => openEdit(row)}>
                修改
              </Button>
            ),
          },
        ]}
      />
      <Modal
        title="修改当月已用次数"
        open={open}
        onCancel={() => setOpen(false)}
        onOk={() => void submit()}
      >
        {editing && (
          <Space direction="vertical" style={{ width: '100%', marginTop: 16 }}>
            <Typography.Text>
              用户：{editing.userName || editing.userPhone}（{editing.tier} / {editing.periodKey}）
            </Typography.Text>
            <Typography.Text type="secondary">
              套餐限额 {editing.limit} 张，加购余额 {editing.creditBalance} 张
            </Typography.Text>
            <Form form={form} layout="vertical">
              <Form.Item
                name="usedCount"
                label="已用次数"
                rules={[
                  { required: true, message: '请输入已用次数' },
                  {
                    validator: (_, v) =>
                      v >= 0 && v <= editing.limit
                        ? Promise.resolve()
                        : Promise.reject(new Error(`范围 0 ~ ${editing.limit}`)),
                  },
                ]}
              >
                <InputNumber
                  min={0}
                  max={editing.limit}
                  style={{ width: '100%' }}
                  value={usedCount}
                  onChange={(v) => setUsedCount(v ?? 0)}
                />
              </Form.Item>
            </Form>
            <Typography.Text type="secondary">
              修改后套餐剩余 = {editing.limit - usedCount} 张
            </Typography.Text>
          </Space>
        )}
      </Modal>
    </Space>
  )
}
