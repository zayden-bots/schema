-- An older bot would let whoever claimed one confirm it.
UPDATE
    market_trades
SET
    status = 'void',
    settled_at = now()
WHERE
    named_by = 'partner'
    AND status = 'waiting';

ALTER TABLE market_trades
    DROP COLUMN named_by;

ALTER TABLE market_settings
    DROP COLUMN report_role_id;

