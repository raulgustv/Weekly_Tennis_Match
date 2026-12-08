    import RankingHeader from '../../components/SeasonRanking/RankingHeader'
    import { useAuth } from '../../context'
    import RankedUser from '../../components/SeasonRanking/RankedUser'
    import { Button, Flex, Grid, Tabs, theme } from 'antd' // [CAMBIO] añadido Tabs (pestañas para jugadores inscritos)
    import RankRegisterForm from '../../components/SeasonRanking/RankRegisterForm'
    // CHANGE (NUEVO): aviso para jugadores expulsados del ranking por un admin
    import RankingRemovedNotice from '../../components/SeasonRanking/RankingRemovedNotice'
    // [CAMBIO] NUEVO: vista del jugador (cada pestaña carga sus propios datos)
    import RankingRoundMatches from '../../components/RankingUser/RankingRoundMatches'
    import RankPublickStands from '../../components/RankingUser/RankingPublicStands'
    import RankingMyMatch from '../../components/RankingUser/RankingMyMatch'
    // [CAMBIO] NUEVO: partidos públicos de cada ronda (todos los jugadores los ven)
    // [CAMBIO] NUEVO: página "under construction" (misma ruta que usabas en RankingRounds;
    // ajústala si RankingConstruction.jsx no está en la misma carpeta que este archivo)
    //import RankingConstruction from './RankingConstruction'
    import RankingRegisteredPlayers from '../../components/RankingUser/RankingRegisteredPlayers'
import RankingRulesDownload from '../../components/Ranking/RankingRulesDownload'
import { useEffect, useRef, useState } from 'react'
import { LeftOutlined, RightOutlined } from '@ant-design/icons'





// Native horizontal scrolling on mobile; desktop retains the standard Ant Design tab bar.
const MobileRankingTabBar = ({ items, activeKey, onChange }) => {
    const { token } = theme.useToken();
    const scrollRef = useRef(null);
    const [edges, setEdges] = useState({ left: false, right: false });
    useEffect(() => {
        const node = scrollRef.current;
        if (!node) return;
        const update = () => setEdges({
            left: node.scrollLeft > 2,
            right: node.scrollLeft + node.clientWidth < node.scrollWidth - 2,
        });
        update();
        node.addEventListener('scroll', update, { passive: true });
        const observer = new ResizeObserver(update);
        observer.observe(node);
        if (node.firstElementChild) observer.observe(node.firstElementChild);
        return () => {
            node.removeEventListener('scroll', update);
            observer.disconnect();
        };
    }, []);
    useEffect(() => {
        const node = scrollRef.current;
        const selected = node?.querySelector('[aria-selected="true"]');
        if (!node || !selected) return;
        const bounds = node.getBoundingClientRect();
        const tab = selected.getBoundingClientRect();
        if (tab.left < bounds.left) node.scrollBy({ left: tab.left - bounds.left, behavior: 'smooth' });
        else if (tab.right > bounds.right) node.scrollBy({ left: tab.right - bounds.right, behavior: 'smooth' });
    }, [activeKey]);
    const scroll = direction => {
        const node = scrollRef.current;
        if (node) node.scrollBy({ left: direction * Math.max(100, node.clientWidth * 0.65), behavior: 'smooth' });
    };
    return (
        <Flex align="center" gap={4} style={{ marginBottom: 16, borderBottom: '1px solid ' + token.colorBorderSecondary, minWidth: 0 }}>
            <Button type="text" icon={<LeftOutlined />} aria-label="Scroll ranking tabs left" disabled={!edges.left} onClick={() => scroll(-1)} style={{ flexShrink: 0, display: edges.left ? undefined : 'none' }} />
            <div ref={scrollRef} style={{ overflowX: 'auto', scrollbarWidth: 'none', minWidth: 0, flex: 1 }}>
                <div role="tablist" aria-label="Ranking navigation" style={{ display: 'flex', width: 'max-content', gap: 20 }}>
                    {items.map(item => (
                        <button key={item.key} type="button" role="tab" aria-selected={activeKey === item.key}
                            onClick={() => onChange(item.key)}
                            style={{ whiteSpace: 'nowrap', cursor: 'pointer', fontFamily: 'inherit', fontSize: token.fontSize, padding: '12px 0', background: 'transparent', border: 0, borderBottom: '2px solid ' + (activeKey === item.key ? token.colorPrimary : 'transparent'), color: activeKey === item.key ? token.colorPrimary : token.colorText }}>
                            {item.label}
                        </button>
                    ))}
                </div>
            </div>
            <Button type="text" icon={<RightOutlined />} aria-label="Scroll ranking tabs right" disabled={!edges.right} onClick={() => scroll(1)} style={{ flexShrink: 0, visibility: edges.right ? 'visible' : 'hidden' }} />
        </Flex>
    );
};

    const RankingRegistration = () => {

        const { user, loadUser, loading } = useAuth()

        const { useBreakpoint } = Grid;
        const screens = useBreakpoint();
        const isMobile = !screens.md;
        const [activeTab, setActiveTab] = useState('match');


        // CHANGE (NUEVO): expulsado del ranking por un admin. Tiene prioridad sobre todo lo demás:
        // ni pestañas ni formulario de inscripción. (El servidor también lo bloquea.)
        const isRemoved = !!user?.rankingBan?.active

        return (
            <>
                {/* [CAMBIO] se pasa isMobile (RankingHeader ya lo aceptaba pero no se le pasaba) */}
                <RankingHeader isMobile={isMobile} />

                <div style={{marginBottom: '6px'}}>
                    <RankingRulesDownload />
                </div>

                {/* CHANGE (NUEVO): REMOVED USERS — nota con el motivo en lugar del formulario */}
                {
                    isRemoved && (
                        <RankingRemovedNotice ban={user.rankingBan} isMobile={isMobile} />
                    )
                }

                {
                    //RANKED USERS
                    // [CAMBIO] antes solo se mostraba RankedUser. Ahora 4 pestañas:
                    //   My match (partido de la ronda + reportar resultado + historial)
                    //   Round matches (todos los partidos de la ronda) [NUEVO]
                    //   Standings (clasificación pública)
                    //   My registration (RankedUser SIN cambios: datos de alta + retirarse)
                    // [CAMBIO] user?.isRanked (antes user.isRanked → rompía si user era null)
                    // CHANGE (NUEVO): + !isRemoved
                    user?.isRanked && !isRemoved && (
                        <Tabs
                            activeKey={activeTab}
                            onChange={setActiveTab}
                            renderTabBar={isMobile ? () => (
                                <MobileRankingTabBar items={[
                                    { key: 'match', label: 'My match' },
                                    { key: 'round-matches', label: 'Round matches' },
                                    { key: 'standings', label: 'Standings' },
                                    { key: 'players', label: 'Players' },
                                    { key: 'registration', label: 'My registration' },
                                ]} activeKey={activeTab} onChange={setActiveTab} />
                            ) : undefined}
                            size={isMobile ? 'middle' : 'large'}
                            destroyOnHidden // al volver a la pestaña se recargan los datos (resultado del rival, etc.)
                            items={[
                                {
                                    key: 'match',
                                    label: 'My match',
                                    children: <RankingMyMatch isMobile={isMobile} />
                                },
                                {
                                    // [CAMBIO] NUEVO: todos los partidos publicados de la ronda
                                    key: 'round-matches',
                                    label: 'Round matches',
                                    children: <RankingRoundMatches currentUserId={user?._id} />
                                },
                                {
                                    key: 'standings',
                                    label: 'Standings',
                                    children: <RankPublickStands currentUserId={user?._id} />
                                },
                                {
                                    // 🟢 NUEVO: jugadores inscritos (GET /ranking/registered)
                                    key: 'players',
                                    label: 'Players',
                                    children: <RankingRegisteredPlayers currentUserId={user?._id} />
                                },
                                {
                                    key: 'registration',
                                    label: 'My registration',
                                    children: <RankedUser user={user} isMobile={isMobile} loadUser={loadUser} />
                                }
                            ]}
                        />
                    )
                }

                {/* Not registerd */}
                {
                    // CHANGE (NUEVO): + !isRemoved (un expulsado no ve el formulario)
                    !user?.isRanked && !isRemoved && (
                    <RankRegisterForm user={user} loading={loading} loadUser={loadUser} isMobile={isMobile} />
                    )
                }



            </>
        )
    }

    export default RankingRegistration