import { App, Button, Form, Input, InputNumber, Modal, Space, Switch, Table, Tag, Typography } from 'antd'
import { useEffect, useState } from 'react'
import { adminApi } from '@/api/admin'
import type { HelpArticleItem } from '@/types/admin'
import dayjs from 'dayjs'

export default function HelpPage() {
  const { message, modal } = App.useApp()
  const [loading, setLoading] = useState(false)
  const [rows, setRows] = useState<HelpArticleItem[]>([])
  const [open, setOpen] = useState(false)
  const [editing, setEditing] = useState<HelpArticleItem | null>(null)
  const [form] = Form.useForm()

  const load = async () => {
    setLoading(true)
    try {
      setRows(await adminApi.listHelp())
    } catch (e) {
      message.error(e instanceof Error ? e.message : '加载失败')
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => {
    void load()
  }, [])

  const openEditor = (item?: HelpArticleItem) => {
    setEditing(item || null)
    form.setFieldsValue(
      item || {
        section: '常见问题',
        question: '',
        answer: '',
        sortOrder: 0,
        published: true,
      },
    )
    setOpen(true)
  }

  return (
    <Space direction="vertical" size={16} style={{ width: '100%' }}>
      <Space style={{ width: '100%', justifyContent: 'space-between' }}>
        <Typography.Title level={4} style={{ margin: 0 }}>
          帮助中心
        </Typography.Title>
        <Button type="primary" onClick={() => openEditor()}>
          新增帮助
        </Button>
      </Space>
      <Table
        rowKey="id"
        loading={loading}
        dataSource={rows}
        pagination={false}
        columns={[
          { title: '分类', dataIndex: 'section', width: 140 },
          {
            title: '问题',
            dataIndex: 'question',
            render: (v: string, r) => (
              <div>
                <div>{v}</div>
                <Typography.Text type="secondary">
                  {(r.answer || '').slice(0, 60)}
                  {(r.answer || '').length > 60 ? '…' : ''}
                </Typography.Text>
              </div>
            ),
          },
          { title: '排序', dataIndex: 'sortOrder', width: 80 },
          {
            title: '发布',
            dataIndex: 'published',
            width: 90,
            render: (v: boolean) =>
              v ? <Tag color="success">已发布</Tag> : <Tag>未发布</Tag>,
          },
          {
            title: '更新时间',
            dataIndex: 'updatedAt',
            width: 160,
            render: (v?: string) => (v ? dayjs(v).format('YYYY-MM-DD HH:mm') : '-'),
          },
          {
            title: '操作',
            width: 160,
            render: (_, row) => (
              <Space>
                <Button size="small" onClick={() => openEditor(row)}>
                  编辑
                </Button>
                <Button
                  size="small"
                  danger
                  onClick={() => {
                    modal.confirm({
                      title: '确认删除该帮助条目？',
                      onOk: async () => {
                        await adminApi.deleteHelp(row.id)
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
        title={editing ? '编辑帮助' : '新增帮助'}
        open={open}
        onCancel={() => setOpen(false)}
        onOk={() => form.submit()}
        destroyOnClose
      >
        <Form
          form={form}
          layout="vertical"
          onFinish={async (values) => {
            try {
              if (editing) {
                await adminApi.updateHelp(editing.id, values)
              } else {
                await adminApi.createHelp(values)
              }
              message.success('已保存')
              setOpen(false)
              await load()
            } catch (e) {
              message.error(e instanceof Error ? e.message : '保存失败')
            }
          }}
        >
          <Form.Item name="section" label="分类" rules={[{ required: true }]}>
            <Input />
          </Form.Item>
          <Form.Item name="question" label="问题" rules={[{ required: true }]}>
            <Input />
          </Form.Item>
          <Form.Item name="answer" label="回答" rules={[{ required: true }]}>
            <Input.TextArea rows={5} />
          </Form.Item>
          <Form.Item name="sortOrder" label="排序">
            <InputNumber style={{ width: '100%' }} />
          </Form.Item>
          <Form.Item name="published" label="发布" valuePropName="checked">
            <Switch />
          </Form.Item>
        </Form>
      </Modal>
    </Space>
  )
}
