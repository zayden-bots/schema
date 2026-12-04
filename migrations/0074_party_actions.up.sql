CREATE TABLE party_gif_blocklist (
    url text PRIMARY KEY CHECK (char_length(url) BETWEEN 1 AND 2048),
    rating text NOT NULL CHECK (rating IN ('teen', 'adult')),
    reason text CHECK (char_length(reason) <= 500),
    reported_by bigint,
    guild_id bigint,
    reviewed boolean NOT NULL DEFAULT FALSE,
    at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX party_gif_blocklist_review_idx ON party_gif_blocklist (at)
WHERE
    NOT reviewed;

