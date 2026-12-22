CREATE TABLE period_claims (
    rule text NOT NULL,
    period_start date NOT NULL,
    claimed_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (RULE, period_start)
);

CREATE TABLE milestone_rules (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    guild_id bigint NOT NULL REFERENCES guilds (id) ON DELETE CASCADE,
    slot text NOT NULL CHECK (slot IN ('zayden', 'maria')),
    stat text NOT NULL,
    threshold bigint NOT NULL CHECK (threshold > 0),
    role_id bigint NOT NULL,
    -- FALSE: a higher milestone on the same stat replaces this role
    sticky boolean NOT NULL DEFAULT TRUE,
    created_by bigint,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (guild_id, slot, stat, threshold, role_id)
);

CREATE TABLE podium_rules (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    guild_id bigint NOT NULL REFERENCES guilds (id) ON DELETE CASCADE,
    slot text NOT NULL CHECK (slot IN ('zayden', 'maria')),
    board text NOT NULL,
    -- set when the board is ranked inside one channel
    channel_id bigint,
    period text NOT NULL CHECK (period IN ('all', 'week', 'month')),
    places smallint NOT NULL CHECK (places BETWEEN 1 AND 25),
    role_id bigint,
    announce_channel_id bigint,
    created_by bigint,
    created_at timestamptz NOT NULL DEFAULT now(),
    CHECK (role_id IS NOT NULL OR announce_channel_id IS NOT NULL),
    -- an all-time rule is a standing: nobody wins it, so nothing is announced
    CHECK (period <> 'all' OR announce_channel_id IS NULL),
    UNIQUE NULLS NOT DISTINCT (guild_id, slot, board, channel_id, period, role_id)
);

CREATE TABLE podium_results (
    rule text NOT NULL,
    period_start date NOT NULL,
    place smallint NOT NULL,
    guild_id bigint REFERENCES guilds (id) ON DELETE CASCADE,
    slot text NOT NULL CHECK (slot IN ('zayden', 'maria')),
    board text NOT NULL,
    period text NOT NULL CHECK (period IN ('week', 'month')),
    user_id bigint NOT NULL,
    value bigint NOT NULL,
    PRIMARY KEY (RULE, period_start, place)
);

CREATE INDEX podium_results_guild_idx ON podium_results (guild_id, slot, period_start DESC);

CREATE TABLE board_posts (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    guild_id bigint NOT NULL REFERENCES guilds (id) ON DELETE CASCADE,
    slot text NOT NULL CHECK (slot IN ('zayden', 'maria')),
    kind text NOT NULL CHECK (kind IN ('live', 'results')),
    board text NOT NULL,
    scope text NOT NULL CHECK (scope IN ('server', 'channel', 'global')),
    scope_channel_id bigint,
    period text NOT NULL CHECK (period IN ('all', 'week', 'month')),
    channel_id bigint NOT NULL,
    message_id bigint,
    content_hash bigint,
    refreshed_at timestamptz,
    created_at timestamptz NOT NULL DEFAULT now(),
    CHECK ((scope = 'channel') = (scope_channel_id IS NOT NULL)),
    UNIQUE NULLS NOT DISTINCT (guild_id, slot, kind, board, scope, scope_channel_id, period)
);

SELECT
    attach_config_notify ('milestone_rules');

SELECT
    attach_config_notify ('podium_rules');

INSERT INTO milestone_rules (guild_id, slot, stat, threshold, role_id, sticky)
SELECT
    guild_id,
    slot,
    'party.trivia',
    points,
    role_id,
    FALSE
FROM
    party_trivia_tiers;

INSERT INTO podium_rules (guild_id, slot, board, period, places, role_id)
SELECT
    s.guild_id,
    s.slot,
    'party.trivia',
    p.period,
    1,
    p.role_id
FROM
    party_settings s
    CROSS JOIN LATERAL (
        VALUES ('week', s.trivia_weekly_role_id),
            ('month', s.trivia_monthly_role_id)) AS p (period, role_id)
WHERE
    p.role_id IS NOT NULL;

INSERT INTO podium_rules (guild_id, slot, board, channel_id, period, places, role_id)
SELECT
    c.guild_id,
    c.slot,
    'counting.users',
    c.channel_id,
    'all',
    p.top_n,
    p.role_id
FROM
    counting_position_roles p
    JOIN counting_channels c ON c.channel_id = p.channel_id;

INSERT INTO period_claims (rule,
    period_start
)
SELECT
    'podium:' || r.id,
    c.period_start
FROM
    party_trivia_champions c
    JOIN podium_rules r ON r.guild_id = c.guild_id
        AND r.slot = c.slot
        AND r.board = 'party.trivia'
        AND r.period = c.period;

-- The old Friday jobs already settled last week.
INSERT INTO period_claims (rule,
    period_start
)
SELECT
    j.job || ':' || s.slot,
    (date_trunc('week', now() AT TIME ZONE 'UTC') - interval '7 days')::date
FROM
    unnest(ARRAY['gambling.weekly_gems', 'gambling.lotto']) AS j (job)
    CROSS JOIN unnest(ARRAY['zayden', 'maria']) AS s (slot);

INSERT INTO role_grants (guild_id, user_id, role_id, slot, source, rule
)
SELECT
    c.guild_id,
    c.user_id,
    c.role_id,
    c.slot,
    'podium',
    r.id::text
FROM
    party_trivia_champions c
    JOIN podium_rules r ON r.guild_id = c.guild_id
        AND r.slot = c.slot
        AND r.board = 'party.trivia'
        AND r.period = c.period
        AND r.role_id = c.role_id
WHERE
    c.user_id IS NOT NULL
UNION ALL
SELECT
    c.guild_id,
    h.user_id,
    h.role_id,
    c.slot,
    'podium',
    r.id::text
FROM
    counting_role_holders h
    JOIN counting_channels c ON c.channel_id = h.channel_id
    JOIN podium_rules r ON r.guild_id = c.guild_id
        AND r.channel_id = h.channel_id
        AND r.role_id = h.role_id
    UNION ALL
    SELECT
        c.guild_id,
        h.user_id,
        h.role_id,
        c.slot,
        'counting',
        'unique:' || h.channel_id || ':' || h.role_id
    FROM
        counting_role_holders h
    JOIN counting_channels c ON c.channel_id = h.channel_id
WHERE
    NOT EXISTS (
        SELECT
            1
        FROM
            podium_rules r
        WHERE
            r.guild_id = c.guild_id
            AND r.channel_id = h.channel_id
            AND r.role_id = h.role_id);

INSERT INTO role_grants (guild_id, user_id, role_id, slot, source, rule
)
SELECT DISTINCT ON (s.slot, s.guild_id, s.user_id)
    s.guild_id,
    s.user_id,
    r.role_id,
    s.slot,
    'milestone',
    r.id::text
FROM
    stat_values s
    JOIN milestone_rules r ON r.guild_id = s.guild_id
        AND r.slot = s.slot
        AND r.stat = s.stat
        AND r.threshold <= s.value
WHERE
    s.stat = 'party.trivia'
    AND s.period = 'all'
ORDER BY
    s.slot,
    s.guild_id,
    s.user_id,
    r.threshold DESC;

INSERT INTO role_placements (guild_id, user_id, role_id, slot, state)
SELECT DISTINCT ON (guild_id, user_id, role_id)
    guild_id,
    user_id,
    role_id,
    slot,
    'placed'
FROM (
    SELECT
        guild_id,
        user_id,
        role_id,
        slot
    FROM
        role_grants
    UNION ALL
    -- a champion role the server has since replaced: no grant, so the first reconcile removes it
    SELECT
        guild_id,
        user_id,
        role_id,
        slot
    FROM
        party_trivia_champions
    WHERE
        user_id IS NOT NULL
        AND role_id IS NOT NULL) p
ORDER BY
    guild_id,
    user_id,
    role_id,
    slot
ON CONFLICT
    DO NOTHING;

INSERT INTO board_posts (guild_id, slot, kind, board, scope, period, channel_id)
SELECT
    guild_id,
    'zayden',
    'live',
    'deadlock.squad',
    'server',
    'all',
    channel_id
FROM
    deadlock_squad_channel
WHERE
    leaderboard
    AND channel_id <> 0;

-- Nothing runs or purges these any more.
DELETE FROM scheduled_tasks
WHERE kind = 'deadlock_leaderboard';

