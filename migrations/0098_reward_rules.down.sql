DELETE FROM role_grants
WHERE source IN ('milestone', 'podium')
    OR (source = 'counting'
        AND rule LIKE 'unique:%');

DROP TABLE board_posts;

DROP TABLE podium_results;

DROP TABLE podium_rules;

DROP TABLE milestone_rules;

DROP TABLE period_claims;

