import { App, Button, Checkbox, Drawer, Form, Input, Modal, Space, Table, Tag, Typography } from 'antd'
import { useEffect, useState } from 'react'
import { adminApi } from '@/api/admin'
import type { AdminRoleItem, RoutePermissionItem } from '@/types/admin'
import dayjs from 'dayjs'

type RoleForm = {
  code: string
  name: string
  description?: string
  permissions: string[]
  allPermissions?: boolean
}

export default function RolesPage() {
  const { message, modal } = App.useApp()
  const [loading, setLoading] = useState(false)
  const [rows, setRows] = useState<AdminRoleItem[]>([])
  const [permissions, setPermissions] = useState<RoutePermissionItem[]>([])
  const [open, setOpen] = useState(false)
  const [permOpen, setPermOpen] = useState(false)
  const [editing, setEditing] = useState<AdminRoleItem>()
  const [permRole, setPermRole] = useState<AdminRoleItem>()
  const [permSelected, setPermSelected] = useState<string[]>([])
  const [permAll, setPermAll] = useState(false)
  const [form] = Form.useForm<RoleForm>()

  const load = async () => {
    setLoading(true)
    try {
      const [roles, perms] = await Promise.all([
        adminApi.listRoles(),
        adminApi.listRoutePermissions(),
      ])
      setRows(roles)
      setPermissions(perms)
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

  const openCreate = () => {
    setEditing(undefined)
    form.resetFields()
    form.setFieldsValue({ permissions: [], allPermissions: false })
    setOpen(true)
  }

  const openEdit = (row: AdminRoleItem) => {
    setEditing(row)
    const all = row.permissions.includes('*')
    form.setFieldsValue({
      code: row.code,
      name: row.name,
      description: row.description,
      permissions: all ? permissions.map((p) => p.key) : row.permissions,
      allPermissions: all,
    })
    setOpen(true)
  }

  const submit = async () => {
    const values = await form.validateFields()
    const body = {
      code: values.code.trim(),
      name: values.name.trim(),
      description: values.description?.trim(),
      permissions: values.allPermissions ? ['*'] : values.permissions,
    }
    if (editing) {
      await adminApi.updateRole(editing.id, body)
      message.success('角色已更新')
    } else {
      await adminApi.createRole(body)
      message.success('角色已创建')
    }
    setOpen(false)
    await load()
  }

  const permLabel = (key: string) =>
    permissions.find((p) => p.key === key)?.label || key

  const openPermDrawer = (row: AdminRoleItem) => {
    const all = row.permissions.includes('*')
    setPermRole(row)
    setPermAll(all)
    setPermSelected(all ? permissions.map((p) => p.key) : row.permissions)
    setPermOpen(true)
  }

  const savePermissions = async () => {
    if (!permRole) return
    await adminApi.updateRole(permRole.id, {
      code: permRole.code,
      name: permRole.name,
      description: permRole.description,
      permissions: permAll ? ['*'] : permSelected,
    })
    message.success('权限已更新')
    setPermOpen(false)
    await load()
  }

  return (
    <Space direction="vertical" size={16} style={{ width: '100%' }}>
      <Space style={{ width: '100%', justifyContent: 'space-between' }}>
        <div>
          <Typography.Title level={4} style={{ margin: 0 }}>
            角色管理
          </Typography.Title>
          <Typography.Text type="secondary">
            配置管理后台角色及其可访问的路由权限
          </Typography.Text>
        </div>
        <Button type="primary" onClick={openCreate}>
          新建角色
        </Button>
      </Space>

      <Table
        rowKey="id"
        loading={loading}
        dataSource={rows}
        pagination={false}
        columns={[
          { title: '编码', dataIndex: 'code', width: 140 },
          { title: '名称', dataIndex: 'name', width: 140 },
          {
            title: '路由权限',
            render: (_, row) =>
              row.permissions.includes('*') ? (
                <Tag color="blue">全部权限</Tag>
              ) : (
                <Space wrap size={[4, 4]}>
                  {row.permissions.map((k) => (
                    <Tag key={k}>{permLabel(k)}</Tag>
                  ))}
                </Space>
              ),
          },
          {
            title: '类型',
            width: 100,
            render: (_, row) =>
              row.systemRole ? <Tag>系统内置</Tag> : <Tag color="default">自定义</Tag>,
          },
          {
            title: '更新时间',
            width: 160,
            render: (_, row) =>
              row.updatedAt ? dayjs(row.updatedAt).format('YYYY-MM-DD HH:mm') : '-',
          },
          {
            title: '操作',
            width: 220,
            render: (_, row) => (
              <Space>
                <Button size="small" type="primary" ghost onClick={() => openPermDrawer(row)}>
                  配置权限
                </Button>
                <Button size="small" onClick={() => openEdit(row)}>
                  编辑
                </Button>
                <Button
                  size="small"
                  danger
                  disabled={row.systemRole}
                  onClick={() => {
                    modal.confirm({
                      title: '确认删除该角色？',
                      onOk: async () => {
                        await adminApi.deleteRole(row.id)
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
        title={editing ? '编辑角色' : '新建角色'}
        open={open}
        onCancel={() => setOpen(false)}
        onOk={() => void submit()}
        width={560}
        destroyOnClose
      >
        <Form form={form} layout="vertical" style={{ marginTop: 16 }}>
          <Form.Item
            name="code"
            label="角色编码"
            rules={[{ required: true, message: '请输入角色编码' }]}
          >
            <Input placeholder="如 OPERATOR" disabled={!!editing?.systemRole} />
          </Form.Item>
          <Form.Item
            name="name"
            label="角色名称"
            rules={[{ required: true, message: '请输入角色名称' }]}
          >
            <Input placeholder="如 运营人员" />
          </Form.Item>
          <Form.Item name="description" label="描述">
            <Input.TextArea rows={2} placeholder="可选" />
          </Form.Item>
          <Form.Item name="allPermissions" valuePropName="checked">
            <Checkbox
              onChange={(e) => {
                if (e.target.checked) {
                  form.setFieldValue(
                    'permissions',
                    permissions.map((p) => p.key),
                  )
                }
              }}
            >
              全部权限（*）
            </Checkbox>
          </Form.Item>
          <Form.Item noStyle shouldUpdate={(prev, cur) => prev.allPermissions !== cur.allPermissions}>
            {({ getFieldValue }) =>
              !getFieldValue('allPermissions') ? (
                <Form.Item
                  name="permissions"
                  label="路由权限"
                  rules={[{ required: true, message: '请至少选择一个权限' }]}
                >
                  <Checkbox.Group style={{ display: 'flex', flexDirection: 'column', gap: 8 }}>
                    {permissions.map((p) => (
                      <Checkbox key={p.key} value={p.key}>
                        {p.label}
                      </Checkbox>
                    ))}
                  </Checkbox.Group>
                </Form.Item>
              ) : null
            }
          </Form.Item>
        </Form>
      </Modal>

      <Drawer
        title={permRole ? `配置权限 · ${permRole.name}` : '配置权限'}
        open={permOpen}
        onClose={() => setPermOpen(false)}
        width={420}
        extra={
          <Button type="primary" onClick={() => void savePermissions()}>
            保存
          </Button>
        }
      >
        <Space direction="vertical" style={{ width: '100%' }} size={16}>
          <Checkbox
            checked={permAll}
            onChange={(e) => {
              setPermAll(e.target.checked)
              if (e.target.checked) {
                setPermSelected(permissions.map((p) => p.key))
              }
            }}
          >
            全部权限（*）
          </Checkbox>
          {!permAll && (
            <Checkbox.Group
              value={permSelected}
              onChange={(v) => setPermSelected(v as string[])}
              style={{ display: 'flex', flexDirection: 'column', gap: 10 }}
            >
              {permissions.map((p) => (
                <Checkbox key={p.key} value={p.key}>
                  {p.label} <Typography.Text type="secondary">({p.key})</Typography.Text>
                </Checkbox>
              ))}
            </Checkbox.Group>
          )}
        </Space>
      </Drawer>
    </Space>
  )
}
