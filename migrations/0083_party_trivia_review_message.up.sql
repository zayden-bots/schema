ALTER TABLE party_trivia_answers
    ADD COLUMN review_channel_id bigint,
    ADD COLUMN review_message_id bigint,
    ADD CONSTRAINT party_trivia_answers_review_check CHECK ((review_channel_id IS NULL) = (review_message_id IS NULL));

