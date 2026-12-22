CREATE TABLE gambling_transfers (
    slot text NOT NULL CHECK (slot IN ('zayden', 'maria')),
    user_id bigint NOT NULL,
    day date NOT NULL,
    sent bigint NOT NULL DEFAULT 0 CHECK (sent >= 0),
    received bigint NOT NULL DEFAULT 0 CHECK (received >= 0),
    PRIMARY KEY (slot, user_id, day)
);

