ALTER TABLE party_trivia_rounds
    DROP CONSTRAINT party_trivia_rounds_accepted_check,
    ADD CONSTRAINT party_trivia_rounds_accepted_check CHECK (accepted IS NULL OR cardinality(accepted) <= 10);

