import { App, Button, Card, Col, Image, Input, Row, Select, Space, Tag, Typography } from 'antd'
import { useEffect, useState } from 'react'
import { adminApi } from '@/api/admin'
import { getToken } from '@/auth/session'
import type { AdminPhotoItem } from '@/types/admin'
import { notifyAdminBadgesChanged } from '@/utils/feedbackPending'
import dayjs from 'dayjs'

export default function PhotosPage() {
  const { message } = App.useApp()
  const [loading, setLoading] = useState(false)
  const [keyword, setKeyword] = useState('')
  const [status, setStatus] = useState<string | undefined>('PENDING')
  const [page, setPage] = useState(1)
  const [total, setTotal] = useState(0)
  const [rows, setRows] = useState<AdminPhotoItem[]>([])
  const [previews, setPreviews] = useState<Record<string, string>>({})

  const load = async (nextPage = page) => {
    setLoading(true)
    try {
      const data = await adminApi.listPhotos({
        keyword,
        status,
        page: nextPage - 1,
        size: 12,
      })
      setRows(data.items)
      setTotal(data.total)
      setPage(nextPage)

      const nextPreviews: Record<string, string> = {}
      await Promise.all(
        data.items.map(async (item) => {
          try {
            const res = await fetch(item.previewUrl, {
              headers: { Authorization: `Bearer ${getToken()}` },
            })
            if (!res.ok) return
            nextPreviews[item.id] = URL.createObjectURL(await res.blob())
          } catch {
            // ignore preview failure
          }
        }),
      )
      setPreviews((prev) => {
        Object.values(prev).forEach((url) => URL.revokeObjectURL(url))
        return nextPreviews
      })
    } catch (e) {
      message.error(e instanceof Error ? e.message : '加载失败')
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => {
    void load(1)
    return () => {
      Object.values(previews).forEach((url) => URL.revokeObjectURL(url))
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [])

  const moderate = async (id: string, next: string) => {
    try {
      await adminApi.moderatePhoto(id, next, `人工审核：${next}`)
      message.success('已更新')
      notifyAdminBadgesChanged()
      await load()
    } catch (e) {
      message.error(e instanceof Error ? e.message : '操作失败')
    }
  }

  return (
    <Space direction="vertical" size={16} style={{ width: '100%' }}>
      <Typography.Title level={4} style={{ margin: 0 }}>
        照片审核
      </Typography.Title>
      <Space wrap>
        <Input.Search
          placeholder="用户 / 城市"
          allowClear
          style={{ width: 240 }}
          onSearch={(v) => {
            setKeyword(v)
            void load(1)
          }}
          onChange={(e) => setKeyword(e.target.value)}
        />
        <Select
          allowClear
          placeholder="状态"
          style={{ width: 140 }}
          value={status}
          options={['PENDING', 'PASS', 'BLOCK'].map((s) => ({ value: s, label: s }))}
          onChange={setStatus}
        />
        <Button type="primary" loading={loading} onClick={() => void load(1)}>
          查询
        </Button>
      </Space>
      <Row gutter={[16, 16]}>
        {rows.map((p) => (
          <Col xs={24} sm={12} lg={8} xl={6} key={p.id}>
            <Card
              cover={
                previews[p.id] ? (
                  <Image
                    src={previews[p.id]}
                    height={180}
                    style={{ objectFit: 'cover' }}
                    preview
                  />
                ) : (
                  <div
                    style={{
                      height: 180,
                      display: 'grid',
                      placeItems: 'center',
                      background: '#f0f4f8',
                      color: '#6b8296',
                    }}
                  >
                    无法预览
                  </div>
                )
              }
              actions={[
                <Button type="link" key="pass" onClick={() => void moderate(p.id, 'PASS')}>
                  通过
                </Button>,
                <Button type="link" danger key="block" onClick={() => void moderate(p.id, 'BLOCK')}>
                  拒绝
                </Button>,
                <Button type="link" key="pending" onClick={() => void moderate(p.id, 'PENDING')}>
                  待审
                </Button>,
              ]}
            >
              <Card.Meta
                title={
                  <Space>
                    {p.locationName || '-'}
                    <Tag
                      color={
                        p.moderationStatus === 'PASS'
                          ? 'success'
                          : p.moderationStatus === 'BLOCK'
                            ? 'error'
                            : 'warning'
                      }
                    >
                      {p.moderationStatus}
                    </Tag>
                  </Space>
                }
                description={
                  <>
                    <div>
                      {p.userName || '-'} ·{' '}
                      {p.createdAt ? dayjs(p.createdAt).format('YYYY-MM-DD HH:mm') : '-'}
                    </div>
                    <div>{p.moderationReason || ''}</div>
                  </>
                }
              />
            </Card>
          </Col>
        ))}
      </Row>
      {!rows.length && !loading ? (
        <Typography.Text type="secondary">暂无照片</Typography.Text>
      ) : null}
      <Space>
        <Button disabled={page <= 1} onClick={() => void load(page - 1)}>
          上一页
        </Button>
        <Typography.Text type="secondary">
          第 {page} 页 / 共 {Math.max(Math.ceil(total / 12), 1)} 页
        </Typography.Text>
        <Button disabled={page * 12 >= total} onClick={() => void load(page + 1)}>
          下一页
        </Button>
      </Space>
    </Space>
  )
}
