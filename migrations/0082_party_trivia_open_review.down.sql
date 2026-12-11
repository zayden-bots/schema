DELETE FROM party_trivia_rounds
WHERE cardinality(accepted) = 0;

ALTER TABLE party_trivia_rounds
    DROP CONSTRAINT party_trivia_rounds_accepted_check,
    ADD CONSTRAINT party_trivia_rounds_accepted_check CHECK (accepted IS NULL OR cardinality(accepted) BETWEEN 1 AND 10);

