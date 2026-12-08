-- Read-only maintenance views. No network requests or scheduling.
-- Date comparisons here concern source-review due dates, not game resets.

SELECT title, url, source_revision, last_checked_on, next_check_on,
       retrieval_method, reuse_status
FROM sources
ORDER BY next_check_on IS NULL, next_check_on, title;

SELECT s.title, p.label, p.trigger, p.check_interval_hours,
       p.owner, p.method, p.publication_gate
FROM sources AS s JOIN update_policies AS p ON p.id = s.update_policy_id
ORDER BY p.id, s.title;

SELECT subject, predicate, statement, status, review_due_on
FROM facts
WHERE status IN ('unverified','conflicted')
   OR (review_due_on IS NOT NULL AND review_due_on < date('now'));

SELECT title, category, readiness,
       json_extract(applicability_json, '$.step_type') AS step_type,
       json_extract(applicability_json, '$.required_bindings') AS required_bindings
FROM activities
ORDER BY category, title;

SELECT a.title, r.label, r.hard_gate, r.condition_json
FROM activity_requirements AS r JOIN activities AS a ON a.id = r.activity_id
ORDER BY a.title, r.id;

-- Draft catalog: zero live candidates is the expected result.
SELECT COUNT(*) AS live_candidates FROM v_actionable_catalog;
