ALTER TABLE market_settings
-- Mentioned with every report.
    ADD COLUMN report_role_id bigint;

ALTER TABLE market_trades
-- Who said it happened. The other one has to confirm it.
    ADD COLUMN named_by text NOT NULL DEFAULT 'owner' CHECK (named_by IN ('owner', 'partner'));

