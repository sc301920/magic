import { App, Button, Form, Input, InputNumber, Modal, Space, Switch, Table, Tag, Typography } from 'antd'
import { useEffect, useState } from 'react'
import { adminApi } from '@/api/admin'
import type { AchievementItem } from '@/types/admin'

const APP_LEVELS = 11

export default function AchievementsPage() {
  const { message, modal } = App.useApp()
  const [loading, setLoading] = useState(false)
  const [rows, setRows] = useState<AchievementItem[]>([])
  const [open, setOpen] = useState(false)
  const [editing, setEditing] = useState<AchievementItem>()
  const [form] = Form.useForm()

  const load = async () => {
    setLoading(true)
    try {
      setRows(await adminApi.listAchievements())
    } catch (e) {
      message.error(e instanceof Error ? e.message : '加载失败')
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => {
    void load()
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [])

  const openEdit = (row: AchievementItem) => {
    setEditing(row)
    form.setFieldsValue(row)
    setOpen(true)
  }

  const submit = async () => {
    const values = await form.validateFields()
    await adminApi.upsertAchievement(values.level, values)
    message.success('已更新')
    setOpen(false)
    await load()
  }

  const resetApp = () => {
    modal.confirm({
      title: '恢复 App 默认成就？',
      content: '将用 App 当前 11 级成就体系（Lv.0～Lv.10）覆盖后台配置。',
      onOk: async () => {
        setRows(await adminApi.resetAppAchievements())
        message.success('已恢复 App 默认成就')
      },
    })
  }

  return (
    <Space direction="vertical" size={16} style={{ width: '100%' }}>
      <Space style={{ width: '100%', justifyContent: 'space-between' }} wrap>
        <div>
          <Typography.Title level={4} style={{ margin: 0 }}>
            成就系统管理
          </Typography.Title>
          <Typography.Text type="secondary">
            与 App「城市足迹成就系统」一致：Lv.0～Lv.10，共 {APP_LEVELS} 级
          </Typography.Text>
        </div>
        <Button onClick={resetApp}>恢复 App 默认</Button>
      </Space>
      <Table
        rowKey="level"
        loading={loading}
        dataSource={rows}
        pagination={false}
        columns={[
          {
            title: '等级',
            dataIndex: 'level',
            width: 80,
            render: (v: number) => <Tag color="blue">Lv.{v}</Tag>,
          },
          { title: '最低城市数', dataIndex: 'minCities', width: 110 },
          { title: '称号', dataIndex: 'title', width: 140 },
          {
            title: '描述',
            dataIndex: 'description',
            ellipsis: true,
          },
          {
            title: '图标',
            dataIndex: 'iconKey',
            width: 100,
            render: (v?: string) => (v ? <Tag>{v}</Tag> : '-'),
          },
          {
            title: '里程碑',
            dataIndex: 'milestone',
            width: 90,
            render: (v: boolean) => (v ? <Tag color="gold">是</Tag> : '否'),
          },
          {
            title: '操作',
            width: 90,
            render: (_, row) => (
              <Button size="small" onClick={() => openEdit(row)}>
                编辑
              </Button>
            ),
          },
        ]}
      />
      <Modal
        title={editing ? `编辑成就 Lv.${editing.level}` : '编辑成就'}
        open={open}
        onCancel={() => setOpen(false)}
        onOk={() => void submit()}
        destroyOnClose
      >
        <Form form={form} layout="vertical" style={{ marginTop: 16 }}>
          <Form.Item name="level" label="等级" rules={[{ required: true }]}>
            <InputNumber min={0} max={10} disabled style={{ width: '100%' }} />
          </Form.Item>
          <Form.Item name="minCities" label="最低点亮城市数" rules={[{ required: true }]}>
            <InputNumber min={0} style={{ width: '100%' }} />
          </Form.Item>
          <Form.Item name="title" label="称号" rules={[{ required: true }]}>
            <Input placeholder="如 成功出门" />
          </Form.Item>
          <Form.Item name="description" label="描述">
            <Input.TextArea rows={2} placeholder="成就副文案" />
          </Form.Item>
          <Form.Item name="iconKey" label="图标 key">
            <Input placeholder="如 footprint（与 App 资源 key 一致）" />
          </Form.Item>
          <Form.Item name="milestone" label="里程碑" valuePropName="checked">
            <Switch />
          </Form.Item>
        </Form>
      </Modal>
    </Space>
  )
}
