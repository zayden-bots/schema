CREATE TABLE market_settings (
    guild_id bigint PRIMARY KEY REFERENCES guilds (id) ON DELETE CASCADE,
    forum_id bigint,
    trader_role_id bigint,
    panel_thread_id bigint,
    min_member_days smallint NOT NULL DEFAULT 30 CHECK (min_member_days BETWEEN 0 AND 365),
    daily_posts smallint NOT NULL DEFAULT 3 CHECK (daily_posts BETWEEN 1 AND 20),
    trial_mode boolean NOT NULL DEFAULT TRUE,
    -- Forum tag ids by use: sell, trade, buy, available, pending, closed, region:<name>.
    tags jsonb NOT NULL DEFAULT '{}',
    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE market_listings (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    slot text NOT NULL CHECK (slot IN ('zayden', 'maria')),
    guild_id bigint NOT NULL REFERENCES guilds (id) ON DELETE CASCADE,
    -- Only the bot that wrote the message can edit it.
    application_id bigint NOT NULL,
    owner_id bigint NOT NULL,
    kind text NOT NULL CHECK (kind IN ('sell', 'trade', 'buy')),
    status text NOT NULL DEFAULT 'posting' CHECK (status IN ('posting', 'open', 'pending', 'closed')),
    thread_id bigint UNIQUE,
    item text NOT NULL,
    condition text NOT NULL,
    price text NOT NULL,
    country char(2) NOT NULL,
    ships_to text,
    shipping_payer text CHECK (shipping_payer IN ('buyer', 'seller', 'split', 'pickup')),
    local_pickup boolean NOT NULL DEFAULT FALSE,
    has_drives boolean NOT NULL DEFAULT FALSE,
    created_at timestamptz NOT NULL DEFAULT now(),
    closed_at timestamptz,
    close_reason text CHECK (close_reason IN ('finished', 'withdrawn', 'moderator', 'left', 'deleted'))
);

CREATE INDEX market_listings_owner_idx ON market_listings (guild_id, slot, owner_id, created_at);

CREATE TABLE market_interest (
    listing_id bigint NOT NULL REFERENCES market_listings (id) ON DELETE CASCADE,
    user_id bigint NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (listing_id, user_id)
);

-- The way to a confirmed trade. What counts afterwards is in reputation_records.
CREATE TABLE market_trades (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    slot text NOT NULL CHECK (slot IN ('zayden', 'maria')),
    guild_id bigint NOT NULL REFERENCES guilds (id) ON DELETE CASCADE,
    listing_id bigint NOT NULL REFERENCES market_listings (id) ON DELETE CASCADE,
    kind text NOT NULL CHECK (kind IN ('sell', 'trade', 'buy')),
    owner_id bigint NOT NULL,
    partner_id bigint NOT NULL CHECK (partner_id <> owner_id),
    status text NOT NULL DEFAULT 'waiting' CHECK (status IN ('waiting', 'confirmed', 'declined', 'lapsed', 'void')),
    created_at timestamptz NOT NULL DEFAULT now(),
    confirm_by timestamptz NOT NULL,
    reminded_at timestamptz,
    settled_at timestamptz
);

CREATE INDEX market_trades_listing_idx ON market_trades (listing_id);

CREATE UNIQUE INDEX market_trades_live_idx ON market_trades (listing_id, partner_id)
WHERE
    status IN ('waiting', 'confirmed');

CREATE INDEX market_trades_due_idx ON market_trades (confirm_by)
WHERE
    status = 'waiting';

SELECT
    attach_config_notify ('market_settings');

