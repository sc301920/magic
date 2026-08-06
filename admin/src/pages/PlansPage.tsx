import { App, Button, Card, Col, Form, Input, InputNumber, Modal, Row, Space, Switch, Tag, Typography } from 'antd'
import { useEffect, useState } from 'react'
import { adminApi, money } from '@/api/admin'
import type { AdminPlanItem } from '@/types/admin'

export default function PlansPage() {
  const { message } = App.useApp()
  const [loading, setLoading] = useState(false)
  const [plans, setPlans] = useState<AdminPlanItem[]>([])
  const [editing, setEditing] = useState<AdminPlanItem | null>(null)
  const [form] = Form.useForm()

  const load = async () => {
    setLoading(true)
    try {
      setPlans(await adminApi.listPlans())
    } catch (e) {
      message.error(e instanceof Error ? e.message : '加载失败')
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => {
    void load()
  }, [])

  return (
    <Space direction="vertical" size={16} style={{ width: '100%' }}>
      <Typography.Title level={4} style={{ margin: 0 }}>
        订阅套餐配置
      </Typography.Title>
      <Row gutter={[16, 16]}>
        {plans.map((p) => (
          <Col xs={24} md={12} xl={8} key={p.tier}>
            <Card loading={loading} title={<Space>{p.name}<Tag>{p.tier}</Tag></Space>}>
              <Typography.Paragraph type="secondary">{p.tagline || '—'}</Typography.Paragraph>
              <p>年费 {money(p.yearlyPriceCents)} / 月费 {money(p.monthlyPriceCents)}</p>
              <p>每城照片：{p.maxPhotosPerLocation ?? '不限'} · 海报模板：{p.posterTemplates}</p>
              <p>状态：{p.active ? <Tag color="success">上架</Tag> : <Tag>下架</Tag>}</p>
              <Button
                type="primary"
                onClick={() => {
                  setEditing(p)
                  form.setFieldsValue(p)
                }}
              >
                编辑配置
              </Button>
            </Card>
          </Col>
        ))}
      </Row>

      <Modal
        title={editing ? `编辑套餐 ${editing.tier}` : '编辑套餐'}
        open={Boolean(editing)}
        onCancel={() => setEditing(null)}
        onOk={() => form.submit()}
        destroyOnClose
        width={560}
      >
        <Form
          form={form}
          layout="vertical"
          onFinish={async (values) => {
            if (!editing) return
            try {
              await adminApi.updatePlan(editing.tier, values)
              message.success('已保存')
              setEditing(null)
              await load()
            } catch (e) {
              message.error(e instanceof Error ? e.message : '保存失败')
            }
          }}
        >
          <Form.Item name="name" label="名称" rules={[{ required: true }]}>
            <Input />
          </Form.Item>
          <Form.Item name="tagline" label="标语">
            <Input />
          </Form.Item>
          <Form.Item name="yearlyPriceCents" label="年费（分）">
            <InputNumber style={{ width: '100%' }} />
          </Form.Item>
          <Form.Item name="monthlyPriceCents" label="月费（分）">
            <InputNumber style={{ width: '100%' }} />
          </Form.Item>
          <Form.Item name="originalYearlyPriceCents" label="原价年费（分）">
            <InputNumber style={{ width: '100%' }} />
          </Form.Item>
          <Form.Item name="maxPhotosPerLocation" label="每城照片上限">
            <InputNumber style={{ width: '100%' }} />
          </Form.Item>
          <Form.Item name="posterTemplates" label="海报模板数（-1=全部）">
            <InputNumber style={{ width: '100%' }} />
          </Form.Item>
          <Form.Item name="aiTravelSummary" label="AI 旅行摘要" valuePropName="checked">
            <Switch />
          </Form.Item>
          <Form.Item name="active" label="上架" valuePropName="checked">
            <Switch />
          </Form.Item>
        </Form>
      </Modal>
    </Space>
  )
}
