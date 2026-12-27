DROP TABLE market_media;

ALTER TABLE market_interest
    DROP COLUMN price;

DROP INDEX market_listings_expiry_idx;

UPDATE
    market_listings
SET
    close_reason = 'withdrawn'
WHERE
    close_reason = 'expired';

ALTER TABLE market_listings
    DROP CONSTRAINT market_listings_close_reason_check,
    ADD CONSTRAINT market_listings_close_reason_check CHECK (close_reason IN ('finished', 'withdrawn', 'moderator', 'left', 'deleted')),
    DROP COLUMN price_told_at,
    DROP COLUMN screened_to,
    DROP COLUMN asked_at,
    DROP COLUMN expires_at;

