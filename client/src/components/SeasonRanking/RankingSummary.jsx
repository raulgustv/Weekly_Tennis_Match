import { useState } from "react";
import { Alert, Avatar, Button, Card, Col, Collapse, Divider, Flex, Row, Table, Tag, Typography, theme } from "antd";
import { BookOutlined, TeamOutlined, SafetyCertificateOutlined, CheckCircleOutlined, TrophyOutlined, ClockCircleOutlined, TableOutlined, CalendarOutlined, UserDeleteOutlined, LineChartOutlined, SwapOutlined, HeartOutlined, WarningOutlined, AuditOutlined, MailOutlined } from "@ant-design/icons";
import RankingRulesDownload from "../Ranking/RankingRulesDownload";
import { RULES_VERSION, RULES_UPDATED, sections, criteria, scores } from "../../helpers/rankingRules";

const { Text, Title, Paragraph } = Typography;
const icons = { eligibility: TeamOutlined, health: SafetyCertificateOutlined, validity: CheckCircleOutlined, format: TrophyOutlined, timed: ClockCircleOutlined, score: TableOutlined, scheduling: CalendarOutlined, withdrawal: UserDeleteOutlined, calculation: LineChartOutlined, howItWorks: SwapOutlined, conduct: HeartOutlined, penalties: WarningOutlined, governance: AuditOutlined, contact: MailOutlined };
const highlights = [["24h", "Cancellation notice", CalendarOutlined], ["±0.15", "Max. NTRP adjustment", LineChartOutlined], ["18+", "Minimum age", TeamOutlined], ["6 months", "Penalty points expiry", ClockCircleOutlined]];
const columns = [
    { title: "Actual score", dataIndex: "actual", width: 150 },
    { title: "Winner", dataIndex: "winner", width: 90, render: value => <Tag color={value === "A" ? "blue" : "purple"}>Player {value}</Tag> },
    { title: "Resolution", dataIndex: "criterion", width: 150, filters: [...new Set(scores.map(s => s.criterion))].map(value => ({ text: value, value })), onFilter: (value, record) => record.criterion === value },
    { title: "Score to register", dataIndex: "submitted", width: 180, render: value => <Text strong type="success">{value}</Text> },
];

const RankingSummary = () => {
    const { token } = theme.useToken();
    const [activeKeys, setActiveKeys] = useState([]);
    const allExpanded = activeKeys.length === sections.length;
    const iconStyle = { background: token.colorPrimaryBg, color: token.colorPrimary, flexShrink: 0 };
    return (
        <Flex vertical gap={20} style={{ minWidth: 0 }}>
            <Flex align="center" gap={12}>
                <Avatar shape="square" size={48} icon={<BookOutlined />} style={iconStyle} />
                <Flex vertical gap={2} style={{ flex: 1, minWidth: 0 }}>
                    <Title level={4} style={{ margin: 0 }}>Ranking rules</Title>
                    <Text type="secondary">Madrid Tennis Community</Text>
                </Flex>
                <Tag color="blue" style={{ margin: 0 }}>v{RULES_VERSION}</Tag>
            </Flex>
            <Flex vertical gap={6}>
                <Text type="secondary" style={{ fontSize: 12 }}>Last updated: {RULES_UPDATED}</Text>
                <Paragraph style={{ margin: 0 }}>Everything you need to know about participating in the MTC Ranking. Play fair, respect your opponents and enjoy the game. By registering, you agree to the official rules.</Paragraph>
            </Flex>
            <Row gutter={[12, 12]}>
                {highlights.map(([value, label, Icon]) => (
                    <Col key={label} xs={12} lg={6}>
                        <Card size="small" style={{ height: "100%" }} styles={{ body: { padding: 14 } }}>
                            <Flex vertical gap={6}>
                                <Icon style={{ color: token.colorPrimary, fontSize: 18 }} />
                                <Title level={4} style={{ margin: 0 }}>{value}</Title>
                                <Text type="secondary" style={{ fontSize: 12 }}>{label}</Text>
                            </Flex>
                        </Card>
                    </Col>
                ))}
            </Row>
            <Flex align="center" justify="space-between" wrap="wrap" gap={8}>
                <Text strong>Rules &amp; guidelines</Text>
                <Button type="text" size="small" onClick={() => setActiveKeys(allExpanded ? [] : sections.map(s => s.key))}>{allExpanded ? "Collapse all" : "Expand all"}</Button>
            </Flex>
            <Collapse ghost activeKey={activeKeys} onChange={keys => setActiveKeys(Array.isArray(keys) ? keys : [keys])} expandIconPlacement="end"
                items={sections.map(section => {
                    const Icon = icons[section.key];
                    return {
                        key: section.key,
                        style: { marginBottom: 10, border: "1px solid " + token.colorBorderSecondary, borderRadius: token.borderRadiusLG, background: token.colorBgContainer, overflow: "hidden" },
                        styles: { header: { padding: 12, alignItems: "center" }, body: { padding: 16, borderTop: "1px solid " + token.colorBorderSecondary } },
                        label: <Flex align="center" gap={12} style={{ minWidth: 0 }}><Avatar shape="square" size={38} icon={<Icon />} style={iconStyle} /><Flex vertical gap={2} style={{ minWidth: 0 }}><Text strong>{section.label}</Text><Text type="secondary" style={{ fontSize: 12 }}>{section.description}</Text></Flex></Flex>,
                        children: <Flex vertical gap={16} style={{ minWidth: 0 }}>
                            {section.key === "timed" && <>
                                <Alert type="info" showIcon title="Court time has expired" description="Apply these criteria in strict order. Stop as soon as a winner is determined." />
                                {criteria.map(([title, description], index) => <Flex key={title} align="start" gap={12}><Avatar size={30} style={iconStyle}>{index + 1}</Avatar><Flex vertical gap={4} style={{ flex: 1 }}><Text strong>{title}</Text><Text>{description}</Text></Flex></Flex>)}
                            </>}
                            {section.key === "penalties" && [[3, "2-round suspension", "gold"], [4, "3-round suspension", "orange"], [5, "Full suspension (possible application ban)", "red"]].map(([points, duration, color]) => <Card key={points} size="small"><Flex align="center" gap={12}><Tag color={color}>{points} points</Tag><Text strong>{duration}</Text></Flex></Card>)}
                            {section.items.map(text => <Flex key={text} align="start" gap={10}><CheckCircleOutlined style={{ color: token.colorSuccess, marginTop: 4, flexShrink: 0 }} /><Text style={{ lineHeight: 1.7 }}>{text}</Text></Flex>)}
                            {section.key === "score" && <>
                                <Alert type="warning" showIcon title="Administrative scores" description="These scores may differ from actual scores and affect NTRP." />
                                <Table size="small" columns={columns} dataSource={scores} rowKey="key" scroll={{ x: 570 }} pagination={{ pageSize: 5, size: "small", showSizeChanger: false, responsive: true }} />
                                <Text type="secondary">STB = Super tie-break. All scores are from Player A's perspective.</Text>
                            </>}
                            {section.key === "contact" && <Button icon={<MailOutlined />} href="mailto:madridtenniscommunity@gmail.com" block>Contact administration</Button>}
                        </Flex>,
                    };
                })}
            />
            <Divider style={{ margin: 0 }} />
            <RankingRulesDownload label="Download full rules (PDF)" block />
            <Text type="secondary" style={{ textAlign: "center", fontSize: 12 }}>The official rulebook takes precedence over this summary.</Text>
            <div style={{ background: token.colorFillQuaternary, borderRadius: token.borderRadiusLG, padding: 16, textAlign: "center" }}>
                <HeartOutlined style={{ color: token.colorPrimary, fontSize: 22, marginBottom: 8 }} />
                <Paragraph style={{ margin: 0 }}>Tennis should always be a source of joy. Compete with integrity, respect your opponents and enjoy the game.</Paragraph>
            </div>
        </Flex>
    );
};
export default RankingSummary;
