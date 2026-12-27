ALTER TABLE market_listings
-- Moves on with every message, edit and renewal of the owner.
    ADD COLUMN expires_at timestamptz NOT NULL DEFAULT now() + interval '30 days',
    -- When the owner was asked whether it is still available.
    ADD COLUMN asked_at timestamptz,
    -- Replies up to this message were checked.
    ADD COLUMN screened_to bigint,
    -- When interested members last heard of a lower price.
    ADD COLUMN price_told_at timestamptz,
    DROP CONSTRAINT market_listings_close_reason_check,
    ADD CONSTRAINT market_listings_close_reason_check CHECK (close_reason IN ('finished', 'withdrawn', 'moderator', 'left', 'deleted', 'expired'));

-- Replies until now were checked as they came in. This is the message id of now.
UPDATE
    market_listings
SET
    screened_to = ((extract(epoch FROM now()) * 1000)::bigint - 1420070400000) << 22;

CREATE INDEX market_listings_expiry_idx ON market_listings (expires_at)
WHERE
    status = 'open';

ALTER TABLE market_interest
-- The price they last heard of.
    ADD COLUMN price text;

UPDATE
    market_interest i
SET
    price = l.price
FROM
    market_listings l
WHERE
    l.id = i.listing_id;

-- Finds a file or link again on someone else's post.
CREATE TABLE market_media (
    listing_id bigint NOT NULL REFERENCES market_listings (id) ON DELETE CASCADE,
    -- SHA-256 of the file, or of the link without what differs between copies.
    hash bytea NOT NULL,
    PRIMARY KEY (listing_id, hash)
);

CREATE INDEX market_media_hash_idx ON market_media (hash);

