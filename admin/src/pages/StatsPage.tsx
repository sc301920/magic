import { App, Card, Col, Row, Select, Space, Statistic, Table, Tabs, Tag, Typography } from 'antd'
import { ArrowDownOutlined, ArrowUpOutlined } from '@ant-design/icons'
import { Column, Pie } from '@ant-design/plots'
import { useEffect, useMemo, useState } from 'react'
import { adminApi, money } from '@/api/admin'
import type { RevenueStatsResponse } from '@/types/admin'

function pctTag(value?: number | null) {
  if (value == null) return '-'
  const color = value >= 0 ? '#3f8600' : '#cf1322'
  const Icon = value >= 0 ? ArrowUpOutlined : ArrowDownOutlined
  return (
    <span style={{ color }}>
      <Icon /> {Math.abs(value).toFixed(2)}%
    </span>
  )
}

const PLATFORM_OPTIONS = [
  { value: '', label: '全部平台' },
  { value: 'APP', label: 'App' },
  { value: 'MINIPROGRAM', label: '小程序' },
  { value: 'WEB', label: 'Web' },
]

export default function StatsPage() {
  const { message } = App.useApp()
  const [loading, setLoading] = useState(false)
  const [months, setMonths] = useState(12)
  const [platform, setPlatform] = useState<string>()
  const [data, setData] = useState<RevenueStatsResponse>()

  const load = async (m = months, p = platform) => {
    setLoading(true)
    try {
      setData(await adminApi.revenueStats(m, p || undefined))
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

  const revenueChartData = useMemo(
    () =>
      (data?.revenuePeriods ?? []).map((r) => ({
        period: r.period,
        value: r.revenueCents / 100,
        type: '收入(元)',
      })),
    [data],
  )

  const userChartData = useMemo(
    () =>
      (data?.userPeriods ?? []).map((r) => ({
        period: r.period,
        value: r.newUserCount,
        type: '新增用户',
      })),
    [data],
  )

  const platformPieData = useMemo(
    () =>
      (data?.platformBreakdown ?? [])
        .filter((p) => p.count > 0)
        .map((p) => ({ type: p.label, value: p.count })),
    [data],
  )

  const revenueSummary = data?.revenueSummary
  const userSummary = data?.userSummary
  const detailMap = new Map(data?.revenueDetails.map((d) => [d.period, d]) ?? [])

  return (
    <Space direction="vertical" size={16} style={{ width: '100%' }}>
      <Space style={{ width: '100%', justifyContent: 'space-between' }} wrap>
        <div>
          <Typography.Title level={4} style={{ margin: 0 }}>
            数据统计
          </Typography.Title>
          <Typography.Text type="secondary">付费收入与新增用户，支持平台筛选、同比环比</Typography.Text>
        </div>
        <Space wrap>
          <Select
            value={platform ?? ''}
            style={{ width: 140 }}
            options={PLATFORM_OPTIONS}
            onChange={(v) => {
              setPlatform(v || undefined)
              void load(months, v || undefined)
            }}
          />
          <Select
            value={months}
            style={{ width: 140 }}
            options={[
              { value: 6, label: '近 6 个月' },
              { value: 12, label: '近 12 个月' },
              { value: 24, label: '近 24 个月' },
            ]}
            onChange={(v) => {
              setMonths(v)
              void load(v, platform)
            }}
          />
        </Space>
      </Space>

      <Row gutter={16}>
        <Col xs={24} sm={12} lg={6}>
          <Card loading={loading}>
            <Statistic
              title={`${revenueSummary?.period ?? '-'} 收入`}
              value={(revenueSummary?.revenueCents ?? 0) / 100}
              precision={2}
              prefix="¥"
            />
          </Card>
        </Col>
        <Col xs={24} sm={12} lg={6}>
          <Card loading={loading}>
            <Statistic title="收入环比" valueRender={() => pctTag(revenueSummary?.momPct)} />
          </Card>
        </Col>
        <Col xs={24} sm={12} lg={6}>
          <Card loading={loading}>
            <Statistic
              title={`${userSummary?.period ?? '-'} 新增用户`}
              value={userSummary?.newUserCount ?? 0}
              suffix="人"
            />
          </Card>
        </Col>
        <Col xs={24} sm={12} lg={6}>
          <Card loading={loading}>
            <Statistic title="新增环比" valueRender={() => pctTag(userSummary?.momPct)} />
          </Card>
        </Col>
      </Row>

      <Row gutter={16}>
        <Col xs={24} lg={14}>
          <Card title="收入趋势" loading={loading}>
            <Column
              data={revenueChartData}
              xField="period"
              yField="value"
              height={280}
              columnStyle={{ radius: [4, 4, 0, 0] }}
              color="#21638D"
            />
          </Card>
        </Col>
        <Col xs={24} lg={10}>
          <Card title={`${userSummary?.period ?? '当月'} 新增用户平台分布`} loading={loading}>
            {platformPieData.length > 0 ? (
              <Pie data={platformPieData} angleField="value" colorField="type" radius={0.8} height={280} label={{ type: 'outer' }} />
            ) : (
              <Typography.Text type="secondary">暂无数据</Typography.Text>
            )}
          </Card>
        </Col>
      </Row>

      <Card title="新增用户趋势" loading={loading}>
        <Column
          data={userChartData}
          xField="period"
          yField="value"
          height={260}
          color="#52c41a"
          columnStyle={{ radius: [4, 4, 0, 0] }}
        />
      </Card>

      <Tabs
        items={[
          {
            key: 'revenue',
            label: '收入明细',
            children: (
              <Table
                rowKey="period"
                loading={loading}
                dataSource={data?.revenuePeriods ?? []}
                pagination={false}
                columns={[
                  { title: '月份', dataIndex: 'period', width: 100 },
                  { title: '收入', dataIndex: 'revenueCents', render: (v: number) => money(v) },
                  { title: '成功订单', dataIndex: 'orderCount', width: 100 },
                  {
                    title: '退款笔数',
                    width: 100,
                    render: (_, r) => detailMap.get(r.period)?.refundCount ?? 0,
                  },
                  {
                    title: '退款金额',
                    width: 120,
                    render: (_, r) => money(detailMap.get(r.period)?.refundCents ?? 0),
                  },
                  { title: '环比', dataIndex: 'momPct', width: 120, render: pctTag },
                  { title: '同比', dataIndex: 'yoyPct', width: 120, render: pctTag },
                ]}
              />
            ),
          },
          {
            key: 'users',
            label: '新增用户明细',
            children: (
              <Table
                rowKey="period"
                loading={loading}
                dataSource={data?.userDetails ?? []}
                pagination={false}
                columns={[
                  { title: '月份', dataIndex: 'period', width: 100 },
                  { title: '新增合计', dataIndex: 'newUserCount', width: 100 },
                  { title: 'App', dataIndex: 'appCount', width: 80 },
                  { title: '小程序', dataIndex: 'miniprogramCount', width: 90 },
                  { title: 'Web', dataIndex: 'webCount', width: 80 },
                  { title: '未知', dataIndex: 'unknownCount', width: 80 },
                  {
                    title: '环比',
                    width: 120,
                    render: (_, r) =>
                      pctTag(data?.userPeriods.find((p) => p.period === r.period)?.momPct),
                  },
                  {
                    title: '同比',
                    width: 120,
                    render: (_, r) =>
                      pctTag(data?.userPeriods.find((p) => p.period === r.period)?.yoyPct),
                  },
                ]}
              />
            ),
          },
        ]}
      />
    </Space>
  )
}
