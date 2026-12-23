-- Where a session draws its next question from.
ALTER TABLE party_trivia_sessions
    ADD COLUMN source text NOT NULL DEFAULT 'party';

-- The question's id at an outside source; NULL for party's own and one-off questions.
ALTER TABLE party_trivia_rounds
    ADD COLUMN source_key text;

