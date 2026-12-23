CREATE TABLE punishment_settings (
    guild_id bigint NOT NULL REFERENCES guilds (id) ON DELETE CASCADE,
    slot text NOT NULL CHECK (slot IN ('zayden', 'maria')),
    channel_id bigint,
    role_id bigint,
    PRIMARY KEY (guild_id, slot)
);

CREATE TABLE punishments (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    slot text NOT NULL CHECK (slot IN ('zayden', 'maria')),
    guild_id bigint NOT NULL REFERENCES guilds (id) ON DELETE CASCADE,
    user_id bigint NOT NULL,
    issuer_id bigint NOT NULL,
    kind text NOT NULL CHECK (kind IN ('lines')),
    status text NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'completed', 'missed', 'cancelled')),
    reason text,
    thread_id bigint UNIQUE,
    card_message_id bigint,
    created_at timestamptz NOT NULL DEFAULT now(),
    due_at timestamptz NOT NULL,
    ended_at timestamptz,
    -- When the result may next be sent to the issuer; NULL once nothing is left to send.
    report_at timestamptz
);

CREATE UNIQUE INDEX punishments_active_member_idx ON punishments (slot, guild_id, user_id)
WHERE
    status = 'active';

CREATE INDEX punishments_due_idx ON punishments (due_at)
WHERE
    status = 'active';

CREATE INDEX punishments_report_idx ON punishments (report_at)
WHERE
    report_at IS NOT NULL;

CREATE TABLE punishment_lines (
    punishment_id bigint PRIMARY KEY REFERENCES punishments (id) ON DELETE CASCADE,
    line text NOT NULL,
    target integer NOT NULL CHECK (target > 0),
    done integer NOT NULL DEFAULT 0 CHECK (done BETWEEN 0 AND target),
    pasted integer NOT NULL DEFAULT 0,
    last_message_id bigint
);

SELECT
    attach_config_notify ('punishment_settings');

