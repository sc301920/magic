import { App, Card, Space, Table, Tag, Typography } from 'antd'
import { useEffect, useState } from 'react'
import { adminApi } from '@/api/admin'
import type { RoutePermissionItem } from '@/types/admin'

export default function PermissionsPage() {
  const { message } = App.useApp()
  const [loading, setLoading] = useState(false)
  const [rows, setRows] = useState<RoutePermissionItem[]>([])

  useEffect(() => {
    void (async () => {
      setLoading(true)
      try {
        setRows(await adminApi.listRoutePermissions())
      } catch (e) {
        message.error(e instanceof Error ? e.message : '加载失败')
      } finally {
        setLoading(false)
      }
    })()
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [])

  return (
    <Space direction="vertical" size={16} style={{ width: '100%' }}>
      <div>
        <Typography.Title level={4} style={{ margin: 0 }}>
          权限管理
        </Typography.Title>
        <Typography.Text type="secondary">
          系统路由权限清单，可在「角色管理」中为各角色勾选分配
        </Typography.Text>
      </div>
      <Card size="small">
        <Typography.Paragraph type="secondary" style={{ marginBottom: 0 }}>
          权限键（key）用于后台菜单与 API 访问控制；超级管理员角色可使用 <Tag>*</Tag> 表示全部权限。
        </Typography.Paragraph>
      </Card>
      <Table
        rowKey="key"
        loading={loading}
        dataSource={rows}
        pagination={false}
        columns={[
          { title: '权限键', dataIndex: 'key', width: 160, render: (v: string) => <Tag>{v}</Tag> },
          { title: '名称', dataIndex: 'label' },
        ]}
      />
    </Space>
  )
}
