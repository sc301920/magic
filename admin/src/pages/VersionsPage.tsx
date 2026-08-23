import { App, Button, Form, Input, InputNumber, Modal, Select, Space, Switch, Table, Tag, Typography } from 'antd'
import { useEffect, useState } from 'react'
import { adminApi } from '@/api/admin'
import type { ClientVersionItem } from '@/types/admin'
import dayjs from 'dayjs'

const PLATFORMS = [
  { value: 'APP', label: 'App' },
  { value: 'MINIPROGRAM', label: '小程序' },
]

export default function VersionsPage() {
  const { message, modal } = App.useApp()
  const [loading, setLoading] = useState(false)
  const [platform, setPlatform] = useState<string>()
  const [rows, setRows] = useState<ClientVersionItem[]>([])
  const [open, setOpen] = useState(false)
  const [editing, setEditing] = useState<ClientVersionItem>()
  const [form] = Form.useForm()

  const load = async () => {
    setLoading(true)
    try {
      setRows(await adminApi.listVersions(platform))
    } catch (e) {
      message.error(e instanceof Error ? e.message : '加载失败')
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => {
    void load()
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [platform])

  const openCreate = () => {
    setEditing(undefined)
    form.resetFields()
    form.setFieldsValue({ platform: platform || 'APP', active: true, forceUpdate: false, versionCode: 100 })
    setOpen(true)
  }

  const openEdit = (row: ClientVersionItem) => {
    setEditing(row)
    form.setFieldsValue(row)
    setOpen(true)
  }

  const submit = async () => {
    const values = await form.validateFields()
    if (editing) {
      await adminApi.updateVersion(editing.id, values)
      message.success('已更新')
    } else {
      await adminApi.createVersion(values)
      message.success('已创建')
    }
    setOpen(false)
    await load()
  }

  return (
    <Space direction="vertical" size={16} style={{ width: '100%' }}>
      <Space style={{ width: '100%', justifyContent: 'space-between' }}>
        <div>
          <Typography.Title level={4} style={{ margin: 0 }}>
            版本管理
          </Typography.Title>
          <Typography.Text type="secondary">分 App 与小程序管理发版信息</Typography.Text>
        </div>
        <Button type="primary" onClick={openCreate}>
          发布版本
        </Button>
      </Space>
      <Select
        allowClear
        placeholder="平台筛选"
        style={{ width: 160 }}
        options={PLATFORMS}
        onChange={setPlatform}
      />
      <Table
        rowKey="id"
        loading={loading}
        dataSource={rows}
        columns={[
          {
            title: '平台',
            dataIndex: 'platform',
            width: 100,
            render: (v: string) => (
              <Tag color={v === 'APP' ? 'blue' : 'green'}>
                {v === 'APP' ? 'App' : '小程序'}
              </Tag>
            ),
          },
          { title: '版本名', dataIndex: 'versionName', width: 100 },
          { title: '版本号', dataIndex: 'versionCode', width: 90 },
          {
            title: '最低支持',
            dataIndex: 'minSupportedCode',
            width: 90,
            render: (v?: number) => v ?? '-',
          },
          {
            title: '强制更新',
            dataIndex: 'forceUpdate',
            width: 90,
            render: (v: boolean) => (v ? <Tag color="error">是</Tag> : '否'),
          },
          {
            title: '状态',
            dataIndex: 'active',
            width: 80,
            render: (v: boolean) => (v ? <Tag color="success">启用</Tag> : <Tag>停用</Tag>),
          },
          {
            title: '发布时间',
            width: 160,
            render: (_, r) =>
              r.publishedAt ? dayjs(r.publishedAt).format('YYYY-MM-DD HH:mm') : '-',
          },
          {
            title: '更新说明',
            dataIndex: 'releaseNotes',
            ellipsis: true,
            render: (v?: string) => v || '-',
          },
          {
            title: '操作',
            width: 140,
            render: (_, row) => (
              <Space>
                <Button size="small" onClick={() => openEdit(row)}>
                  编辑
                </Button>
                <Button
                  size="small"
                  danger
                  onClick={() => {
                    modal.confirm({
                      title: '确认删除该版本记录？',
                      onOk: async () => {
                        await adminApi.deleteVersion(row.id)
                        message.success('已删除')
                        await load()
                      },
                    })
                  }}
                >
                  删除
                </Button>
              </Space>
            ),
          },
        ]}
      />
      <Modal
        title={editing ? '编辑版本' : '发布版本'}
        open={open}
        onCancel={() => setOpen(false)}
        onOk={() => void submit()}
        width={520}
        destroyOnClose
      >
        <Form form={form} layout="vertical" style={{ marginTop: 16 }}>
          <Form.Item name="platform" label="平台" rules={[{ required: true }]}>
            <Select options={PLATFORMS} />
          </Form.Item>
          <Form.Item name="versionName" label="版本名" rules={[{ required: true }]}>
            <Input placeholder="如 1.0.0" />
          </Form.Item>
          <Form.Item name="versionCode" label="版本号（整数）" rules={[{ required: true }]}>
            <InputNumber min={1} style={{ width: '100%' }} />
          </Form.Item>
          <Form.Item name="minSupportedCode" label="最低支持版本号">
            <InputNumber min={1} style={{ width: '100%' }} />
          </Form.Item>
          <Form.Item name="downloadUrl" label="下载/跳转链接">
            <Input placeholder="App Store / 小程序路径" />
          </Form.Item>
          <Form.Item name="releaseNotes" label="更新说明">
            <Input.TextArea rows={3} />
          </Form.Item>
          <Form.Item name="forceUpdate" label="强制更新" valuePropName="checked">
            <Switch />
          </Form.Item>
          <Form.Item name="active" label="启用" valuePropName="checked">
            <Switch />
          </Form.Item>
        </Form>
      </Modal>
    </Space>
  )
}
