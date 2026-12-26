ALTER TABLE honeypot_settings
    ADD COLUMN points integer NOT NULL DEFAULT 2 CONSTRAINT honeypot_settings_points_range CHECK (points BETWEEN 0 AND 5);

