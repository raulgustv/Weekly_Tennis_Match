// Official rulebook v1.1, December 8, 2026. Score examples reproduced as published.
export const RULES_VERSION = "1.1";
export const RULES_UPDATED = "December 8, 2026";
export const sections = [
    {
        "key": "eligibility",
        "label": "Player eligibility",
        "description": "Registration and participation",
        "items": [
            "Register with valid information and be at least 18 years old.",
            "Only one active ranking per player; follow MTC guidelines.",
            "New players may join by contacting administration."
        ]
    },
    {
        "key": "health",
        "label": "Health, safety & liability",
        "description": "Your safety comes first",
        "items": [
            "Participation is voluntary and at your own risk. Players declare they are fit to play; a medical check-up is recommended.",
            "Do not play while injured, ill or in unsafe conditions; stop immediately if unwell.",
            "Safety cancellations are not late cancellations if the opponent and administration are notified as soon as possible.",
            "MTC provides no insurance; personal accident and civil liability coverage are recommended.",
            "MTC is a volunteer initiative, not a club, federation or facility. Matches are unsupervised and no medical assistance is provided.",
            "To the extent permitted by law, MTC and its organizers are not liable for injury, illness, accidents or loss or damage arising from participation. Players are responsible for damage they cause.",
            "Book courts, pay fees and follow facility rules. In emergencies call 112."
        ]
    },
    {
        "key": "validity",
        "label": "Match validity & results",
        "description": "Official results and deadlines",
        "items": [
            "Matches count once the round is generated and shared and both players agree to play.",
            "Follow official match rules and submit results before the round ends; no exceptions. At least one player must provide the result.",
            "If neither player agrees or provides a result and no conclusive evidence is submitted, administration resolves the match randomly; both receive one penalty point. The administrative result cannot be disputed.",
            "Incorrect or fraudulent results may result in suspension."
        ]
    },
    {
        "key": "format",
        "label": "Match format",
        "description": "Sets and tie-breaks",
        "items": [
            "Play two sets; a set is won at six games with a two-game advantage, or 7–5 or 7–6.",
            "At 6–6 play a seven-point tie-break with a two-point advantage.",
            "At one set each play a ten-point super tie-break with a two-point advantage.",
            "Alternative formats may be agreed before play."
        ]
    },
    {
        "key": "timed",
        "label": "Timed match resolution",
        "description": "When court time runs out",
        "items": [
            "Only completed games and tie-break points count. Preserve the declared winner in the administrative score.",
            "Deliberately delaying play may result in penalties.",
            "Players may agree to continue another day, voluntarily award the win or agree additional criteria."
        ]
    },
    {
        "key": "score",
        "label": "Score submission",
        "description": "Administrative scores and examples",
        "items": [
            "Scores are from Player A's perspective. Preserve completed sets and adjust incomplete sets to a valid score while preserving the winner.",
            "At one set each with no super tie-break played, register 10–8 in favour of the declared winner.",
            "Administrative scores may affect NTRP. Contact administration for scenarios not covered."
        ]
    },
    {
        "key": "scheduling",
        "label": "Scheduling & cancellations",
        "description": "Booking and responsibilities",
        "items": [
            "Players are responsible for scheduling matches.",
            "A no-show results in a loss and one penalty point.",
            "Give at least 24 hours' notice; two last-minute cancellations may result in a penalty point. Safety exceptions apply.",
            "Coordinate weather-related rescheduling with the sports center."
        ]
    },
    {
        "key": "withdrawal",
        "label": "Withdrawal & inactivity",
        "description": "Leaving responsibly",
        "items": [
            "Withdraw if unable to participate for any reason; notify administration by email or phone before the next round is generated. Timely withdrawal carries no penalty.",
            "Stopping participation without withdrawing may result in permanent removal.",
            "A player may be considered inactive after two consecutive rounds without a valid match or communication."
        ]
    },
    {
        "key": "calculation",
        "label": "Ranking calculation",
        "description": "Rating and NTRP",
        "items": [
            "Rankings update when the next round is generated, usually Sunday evening. An internal algorithm helps create balanced matches.",
            "Withdrawal means losing your position; new and reactivated players start last.",
            "NTRP changes depend on score and opponent NTRP, capped at ±0.15 per match. Walkovers and no-shows do not affect NTRP.",
            "Ranking matches carry the highest weight. Adjustments are recorded in NTRP history with their source."
        ]
    },
    {
        "key": "howItWorks",
        "label": "How your position changes",
        "description": "Understanding your rating",
        "items": [
            "Your position is based on an internal rating that changes with your match results, not on your number of wins. Players with fewer wins can rank higher if they beat stronger opponents.",
            "After every match, the winner gains rating points and the loser loses the same amount.",
            "How much changes depends on two factors: who you played and how you played. Beating a higher-ranked player earns more than beating a lower-ranked one, and losing to a lower-ranked player costs more than losing to a higher-ranked one. A dominant score moves your rating more than a close one.",
            "Positions are never swapped automatically. When you beat a higher-ranked player you move up as far as your new rating allows, which may or may not be enough to overtake them.",
            "Example: the #5 player beats the #1 player. It is an unexpected result, so #5 gains a lot and #1 loses the same amount. If their ratings were close, #5 may take the top spot. If #1 was far ahead, #5 will climb several positions but may still end up below #1."
        ]
    },
    {
        "key": "conduct",
        "label": "Code of conduct",
        "description": "Respect and fair play",
        "items": [
            "Treat opponents with respect and courtesy.",
            "Racism, discrimination and harassment result in immediate suspension and may lead to a complete application ban."
        ]
    },
    {
        "key": "penalties",
        "label": "Penalty system",
        "description": "Points and suspensions",
        "items": [
            "Players start with zero points. Infractions include no-shows, late cancellations, rejecting challenges (except injuries), avoiding results, verbal abuse, racket throwing, aggression and cheating (twice reported for the last three points).",
            "Suspended players lose their position. Points expire after six months, but fully suspended players may remain excluded.",
            "Points themselves do not affect ranking position or NTRP. Administration may penalize or suspend other conduct detrimental to fairness or operations."
        ]
    },
    {
        "key": "governance",
        "label": "Rule compliance & governance",
        "description": "Appeals, privacy and administration",
        "items": [
            "Registration means accepting the rules; updates may require renewed acceptance.",
            "Check notices in the app, email and group chat.",
            "Appeal penalties or suspensions in writing within seven days; administration's decision is final.",
            "Administrators follow the same rules and must not decide cases involving themselves.",
            "Names, NTRP, results and positions are visible to participants; contact details are shared only with opponents for scheduling."
        ]
    },
    {
        "key": "contact",
        "label": "Contact & administration",
        "description": "Questions and support",
        "items": [
            "Email: madridtenniscommunity@gmail.com",
            "Usual response time: 24–72 hours. See the official PDF for telephone contacts."
        ]
    }
];
export const criteria = [
    [
        "Completed match",
        "Two sets won or a completed deciding super tie-break: the official result stands."
    ],
    [
        "Incomplete super tie-break",
        "A lead of at least two points determines the winner; otherwise continue."
    ],
    [
        "Sets won",
        "Most awarded sets wins. Award an incomplete set only for a lead of at least two completed games."
    ],
    [
        "Total games won",
        "If awarded sets are tied, count completed games only, excluding super tie-break points."
    ],
    [
        "Sudden Death",
        "Play one deciding point. The next player in service rotation serves; receiver chooses side."
    ],
    [
        "Pending resolution",
        "If the deciding point cannot be played, coordinate before round end or refer to administration."
    ]
];
export const scores = [
    [
        "6–0, 5–2",
        "A",
        "Sets won",
        "6–0, 6–2"
    ],
    [
        "6–3, 4–2",
        "A",
        "Sets won",
        "6–3, 6–2"
    ],
    [
        "6–4, 5–5",
        "A",
        "Sets won",
        "6–4, 7–5"
    ],
    [
        "6–4, 4–5",
        "A",
        "Sets won",
        "6–4, 4–6, [10–8]"
    ],
    [
        "6–3, 2–3",
        "A",
        "Sets won",
        "6–3, 2–6, [10–8]"
    ],
    [
        "6–2, 0–5",
        "B",
        "Total games",
        "6–2, 0–6, [8–10]"
    ],
    [
        "6–2, 0–3",
        "A",
        "Total games",
        "6–2, 0–6, [10–8]"
    ],
    [
        "6–0, 0–5",
        "A",
        "Total games",
        "6–0, 0–6, [10–8]"
    ],
    [
        "7–6, 0–2",
        "B",
        "Total games",
        "7–6, 0–6, [8–10]"
    ],
    [
        "2–6, 5–0",
        "A",
        "Total games",
        "2–6, 6–0, [10–8]"
    ],
    [
        "6–0, 4–6",
        "A",
        "Total games",
        "6–0, 4–6, [10–8]"
    ],
    [
        "6–4, 2–6",
        "B",
        "Total games",
        "6–4, 2–6, [8–10]"
    ],
    [
        "6–2, 0–4",
        "A",
        "Sudden Death",
        "6–2, 0–6, [10–8]"
    ],
    [
        "6–2, 0–4",
        "B",
        "Sudden Death",
        "6–2, 0–6, [8–10]"
    ],
    [
        "6–1, 1–6",
        "A",
        "Sudden Death",
        "6–1, 1–6, [10–8]"
    ],
    [
        "6–1, 1–6",
        "B",
        "Sudden Death",
        "6–1, 1–6, [8–10]"
    ],
    [
        "6–4, 4–6, [7–4]",
        "A",
        "Incomplete STB",
        "6–4, 4–6, [10–4]"
    ],
    [
        "6–4, 4–6, [3–5]",
        "B",
        "Incomplete STB",
        "6–4, 4–6, [3–10]"
    ],
    [
        "6–4, 4–6, [8–6]",
        "A",
        "Incomplete STB",
        "6–4, 4–6, [10–6]"
    ],
    [
        "6–2, 3–6, [4–4]",
        "A",
        "Total games",
        "6–2, 3–6, [10–4]"
    ],
    [
        "6–4, 4–6, [5–5]",
        "B",
        "Sudden Death",
        "6–4, 4–6, [5–10]"
    ],
    [
        "6–4, 4–6, [9–9]",
        "A",
        "Sudden Death",
        "6–4, 4–6, [11–9]"
    ],
    [
        "6–2",
        "A",
        "Sets won",
        "6–2, 6–4"
    ],
    [
        "5–3",
        "A",
        "Sets won",
        "6–3, 6–4"
    ],
    [
        "3–5",
        "B",
        "Sets won",
        "3–6, 4–6"
    ],
    [
        "4–5",
        "B",
        "Total games",
        "4–6, 4–6"
    ],
    [
        "4–4",
        "A",
        "Sudden Death",
        "6–4, 6–4"
    ],
    [
        "4–4",
        "B",
        "Sudden Death",
        "4–6, 4–6"
    ]
].map(([actual,winner,criterion,submitted], key) => ({key,actual,winner,criterion,submitted}));
