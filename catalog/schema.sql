-- WhatNow authoring database. This is not a WoW addon runtime.
PRAGMA foreign_keys = ON;
PRAGMA user_version = 1;

CREATE TABLE schema_migrations (
    version INTEGER PRIMARY KEY CHECK (version > 0),
    applied_on TEXT NOT NULL,
    description TEXT NOT NULL
);

CREATE TABLE releases (
    id TEXT PRIMARY KEY,
    version TEXT NOT NULL,
    game_flavor TEXT NOT NULL CHECK (game_flavor = 'forever'),
    locale TEXT NOT NULL DEFAULT 'enUS',
    status TEXT NOT NULL CHECK (status IN ('draft','validated','published','retired')),
    created_on TEXT NOT NULL,
    published_on TEXT,
    ruleset_version TEXT,
    notes TEXT
);

CREATE TABLE update_policies (
    id TEXT PRIMARY KEY,
    label TEXT NOT NULL,
    trigger TEXT NOT NULL,
    check_interval_hours REAL CHECK (check_interval_hours IS NULL OR check_interval_hours > 0),
    owner TEXT NOT NULL,
    method TEXT NOT NULL,
    publication_gate TEXT NOT NULL,
    notes TEXT
);

CREATE TABLE sources (
    id TEXT PRIMARY KEY,
    title TEXT NOT NULL,
    url TEXT NOT NULL UNIQUE,
    publisher TEXT NOT NULL,
    source_kind TEXT NOT NULL CHECK (source_kind IN
        ('official','editorial','community','addon_author','client_reference','project_design')),
    update_policy_id TEXT NOT NULL REFERENCES update_policies(id),
    last_checked_on TEXT,
    published_on TEXT,
    source_revision TEXT,
    content_effective_on TEXT,
    next_check_on TEXT,
    retrieval_method TEXT,
    reuse_status TEXT,
    notes TEXT
);

CREATE TABLE source_checks (
    id TEXT PRIMARY KEY,
    source_id TEXT NOT NULL REFERENCES sources(id),
    checked_on TEXT NOT NULL,
    result TEXT NOT NULL CHECK (result IN
        ('verified','changed','unchanged','unreachable','conflict','not_checked')),
    notes TEXT,
    content_hash TEXT
);

CREATE TABLE facts (
    id TEXT PRIMARY KEY,
    release_id TEXT NOT NULL REFERENCES releases(id),
    fact_kind TEXT NOT NULL DEFAULT 'game' CHECK (fact_kind IN ('game','design')),
    subject TEXT NOT NULL,
    predicate TEXT NOT NULL,
    value_json TEXT NOT NULL CHECK (json_valid(value_json)),
    statement TEXT NOT NULL,
    status TEXT NOT NULL CHECK (status IN
        ('unverified','source_supported','client_verified','conflicted','retired')),
    valid_from TEXT,
    valid_to TEXT,
    verified_on TEXT,
    verified_build TEXT,
    review_due_on TEXT,
    applicability_json TEXT NOT NULL DEFAULT '{}' CHECK
        (json_valid(applicability_json) AND json_type(applicability_json) = 'object'),
    CHECK (valid_from IS NULL OR julianday(valid_from) IS NOT NULL),
    CHECK (valid_to IS NULL OR julianday(valid_to) IS NOT NULL),
    CHECK (valid_from IS NULL OR valid_to IS NULL OR julianday(valid_from) < julianday(valid_to)),
    CHECK (status <> 'client_verified' OR verified_build IS NOT NULL)
);

CREATE TABLE fact_evidence (
    fact_id TEXT NOT NULL REFERENCES facts(id),
    source_id TEXT NOT NULL REFERENCES sources(id),
    verdict TEXT NOT NULL CHECK (verdict IN ('supports','contradicts','context')),
    summary TEXT NOT NULL,
    source_check_id TEXT REFERENCES source_checks(id),
    PRIMARY KEY (fact_id, source_id, verdict)
);

CREATE TABLE entities (
    id TEXT PRIMARY KEY,
    release_id TEXT NOT NULL REFERENCES releases(id),
    entity_kind TEXT NOT NULL,
    name TEXT NOT NULL,
    native_id TEXT,
    game_flavor TEXT NOT NULL DEFAULT 'forever' CHECK (game_flavor = 'forever'),
    source_fact_id TEXT REFERENCES facts(id),
    UNIQUE (release_id, game_flavor, entity_kind, native_id)
);

CREATE TABLE locations (
    id TEXT PRIMARY KEY,
    release_id TEXT NOT NULL REFERENCES releases(id),
    name TEXT NOT NULL,
    zone TEXT,
    map_id INTEGER CHECK (map_id IS NULL OR map_id > 0),
    x REAL CHECK (x IS NULL OR (x >= 0 AND x <= 1)),
    y REAL CHECK (y IS NULL OR (y >= 0 AND y <= 1)),
    coordinate_status TEXT NOT NULL CHECK
        (coordinate_status IN ('unknown','source_supported','client_verified')),
    source_fact_id TEXT REFERENCES facts(id),
    CHECK ((x IS NULL) = (y IS NULL)),
    CHECK (coordinate_status = 'unknown' OR (map_id IS NOT NULL AND x IS NOT NULL AND y IS NOT NULL))
);

CREATE TABLE recurrence_rules (
    id TEXT PRIMARY KEY,
    release_id TEXT NOT NULL REFERENCES releases(id),
    kind TEXT NOT NULL CHECK (kind IN ('unique','daily','weekly','rolling','free','event')),
    scope TEXT NOT NULL CHECK (scope IN ('character','account','realm','unknown')),
    anchor TEXT NOT NULL CHECK
        (anchor IN ('none','server_reset','successful_use','verified_schedule','unknown')),
    period_seconds INTEGER CHECK (period_seconds IS NULL OR period_seconds > 0),
    reset_region TEXT,
    reset_timezone TEXT,
    reset_spec_json TEXT NOT NULL DEFAULT '{}' CHECK
        (json_valid(reset_spec_json) AND json_type(reset_spec_json) = 'object'),
    source_fact_id TEXT REFERENCES facts(id),
    CHECK (period_seconds IS NULL OR kind = 'rolling'),
    CHECK (kind NOT IN ('unique','free') OR anchor IN ('none','unknown')),
    CHECK (kind <> 'rolling' OR anchor IN ('successful_use','unknown'))
);

CREATE TABLE activities (
    id TEXT PRIMARY KEY,
    release_id TEXT NOT NULL REFERENCES releases(id),
    title TEXT NOT NULL,
    summary TEXT NOT NULL,
    category TEXT NOT NULL CHECK (category IN
        ('preparation','dungeon','raid','profession','farm','reputation','unlock','pvp','maintenance')),
    recurrence_id TEXT NOT NULL REFERENCES recurrence_rules(id),
    readiness TEXT NOT NULL CHECK (readiness IN
        ('research_only','needs_client_validation','ready')),
    status TEXT NOT NULL CHECK (status IN ('draft','reviewed','retired')),
    min_level INTEGER CHECK (min_level IS NULL OR min_level >= 1),
    max_level INTEGER CHECK (max_level IS NULL OR max_level >= 1),
    group_min INTEGER CHECK (group_min IS NULL OR group_min >= 1),
    group_max INTEGER CHECK (group_max IS NULL OR group_max >= 1),
    duration_min_minutes REAL CHECK (duration_min_minutes IS NULL OR duration_min_minutes >= 0),
    duration_max_minutes REAL CHECK (duration_max_minutes IS NULL OR duration_max_minutes >= 0),
    location_id TEXT REFERENCES locations(id),
    update_policy_id TEXT NOT NULL REFERENCES update_policies(id),
    goals_json TEXT NOT NULL CHECK (json_valid(goals_json) AND json_type(goals_json) = 'array'),
    applicability_json TEXT NOT NULL DEFAULT '{}' CHECK
        (json_valid(applicability_json) AND json_type(applicability_json) = 'object'),
    completion_mode TEXT NOT NULL CHECK (completion_mode IN ('game_evidence','manual_or_game','manual')),
    notes TEXT,
    CHECK (min_level IS NULL OR max_level IS NULL OR min_level <= max_level),
    CHECK (group_min IS NULL OR group_max IS NULL OR group_min <= group_max),
    CHECK (duration_min_minutes IS NULL OR duration_max_minutes IS NULL
           OR duration_min_minutes <= duration_max_minutes),
    CHECK (readiness <> 'ready' OR status = 'reviewed')
);

CREATE TABLE activity_requirements (
    id TEXT PRIMARY KEY,
    activity_id TEXT NOT NULL REFERENCES activities(id),
    requirement_kind TEXT NOT NULL,
    label TEXT NOT NULL,
    condition_json TEXT NOT NULL CHECK (json_valid(condition_json) AND json_type(condition_json) = 'object'),
    hard_gate INTEGER NOT NULL CHECK (hard_gate IN (0,1)),
    is_static INTEGER NOT NULL CHECK (is_static IN (0,1)),
    source_fact_id TEXT REFERENCES facts(id)
);

CREATE TABLE activity_outcomes (
    id TEXT PRIMARY KEY,
    activity_id TEXT NOT NULL REFERENCES activities(id),
    outcome_kind TEXT NOT NULL,
    label TEXT NOT NULL,
    value_json TEXT CHECK (value_json IS NULL OR json_valid(value_json)),
    source_fact_id TEXT REFERENCES facts(id),
    certainty TEXT NOT NULL CHECK
        (certainty IN ('guaranteed_if_completed','possible','estimated','unknown'))
);

CREATE TABLE activity_dependencies (
    activity_id TEXT NOT NULL REFERENCES activities(id),
    depends_on_activity_id TEXT NOT NULL REFERENCES activities(id),
    relationship TEXT NOT NULL CHECK (relationship IN ('requires','benefits_from')),
    PRIMARY KEY (activity_id, depends_on_activity_id, relationship),
    CHECK (activity_id <> depends_on_activity_id)
);

CREATE TABLE activity_facts (
    activity_id TEXT NOT NULL REFERENCES activities(id),
    fact_id TEXT NOT NULL REFERENCES facts(id),
    role TEXT NOT NULL CHECK (role IN ('eligibility','recurrence','reward','route','context')),
    PRIMARY KEY (activity_id, fact_id, role)
);

CREATE TABLE localized_text (
    release_id TEXT NOT NULL REFERENCES releases(id),
    entity_type TEXT NOT NULL,
    entity_id TEXT NOT NULL,
    field TEXT NOT NULL,
    locale TEXT NOT NULL,
    text TEXT NOT NULL,
    PRIMARY KEY (release_id, entity_type, entity_id, field, locale)
);

CREATE TABLE travel_edges (
    id TEXT PRIMARY KEY,
    release_id TEXT NOT NULL REFERENCES releases(id),
    from_location_id TEXT NOT NULL REFERENCES locations(id),
    to_location_id TEXT NOT NULL REFERENCES locations(id),
    mode TEXT NOT NULL CHECK (mode IN ('walk','flight','boat','portal','hearth','unknown')),
    requirements_json TEXT NOT NULL DEFAULT '{}' CHECK
        (json_valid(requirements_json) AND json_type(requirements_json) = 'object'),
    duration_min_minutes REAL CHECK (duration_min_minutes IS NULL OR duration_min_minutes >= 0),
    duration_max_minutes REAL CHECK (duration_max_minutes IS NULL OR duration_max_minutes >= 0),
    status TEXT NOT NULL CHECK (status IN ('unverified','source_supported','client_verified')),
    source_fact_id TEXT REFERENCES facts(id),
    CHECK (from_location_id <> to_location_id),
    CHECK (duration_min_minutes IS NULL OR duration_max_minutes IS NULL
           OR duration_min_minutes <= duration_max_minutes)
);

-- Runtime/account tables are intentionally empty in an authoring seed.
-- Stable application IDs do not require a realm name or readable game GUID.
CREATE TABLE characters (
    id TEXT PRIMARY KEY,
    stable_identity_key TEXT NOT NULL UNIQUE,
    game_flavor TEXT NOT NULL DEFAULT 'forever' CHECK (game_flavor = 'forever'),
    display_name TEXT,
    realm_name TEXT,
    region TEXT,
    preferences_json TEXT NOT NULL DEFAULT '{}' CHECK
        (json_valid(preferences_json) AND json_type(preferences_json) = 'object')
);

CREATE TABLE observations (
    id TEXT PRIMARY KEY,
    character_id TEXT NOT NULL REFERENCES characters(id),
    subject_key TEXT NOT NULL,
    metric TEXT NOT NULL,
    availability TEXT NOT NULL CHECK (availability IN ('readable','unknown','hidden','stale','partial')),
    value_json TEXT CHECK (value_json IS NULL OR json_valid(value_json)),
    source_kind TEXT NOT NULL CHECK (source_kind IN ('client','manual','import')),
    observed_at_epoch INTEGER NOT NULL CHECK (observed_at_epoch >= 0),
    expires_at_epoch INTEGER CHECK (expires_at_epoch IS NULL OR expires_at_epoch >= observed_at_epoch),
    context_json TEXT NOT NULL DEFAULT '{}' CHECK (json_valid(context_json)),
    CHECK (availability NOT IN ('unknown','hidden') OR value_json IS NULL),
    CHECK (availability NOT IN ('readable','partial','stale') OR value_json IS NOT NULL)
);

CREATE TABLE inventory_observations (
    id TEXT PRIMARY KEY,
    character_id TEXT NOT NULL REFERENCES characters(id),
    item_entity_id TEXT NOT NULL REFERENCES entities(id),
    storage TEXT NOT NULL CHECK (storage IN ('bags','bank','mail','other_character','unknown')),
    snapshot_key TEXT NOT NULL,
    quantity INTEGER CHECK (quantity IS NULL OR quantity >= 0),
    coverage TEXT NOT NULL CHECK (coverage IN ('complete','partial','unknown')),
    observed_at_epoch INTEGER NOT NULL CHECK (observed_at_epoch >= 0),
    observation_id TEXT REFERENCES observations(id),
    CHECK (coverage <> 'unknown' OR quantity IS NULL)
);

CREATE TABLE price_quotes (
    id TEXT PRIMARY KEY,
    item_entity_id TEXT NOT NULL REFERENCES entities(id),
    realm_name TEXT,
    region TEXT,
    faction TEXT,
    market_scope TEXT NOT NULL CHECK (market_scope IN ('realm','region','faction','unknown')),
    amount_copper INTEGER CHECK (amount_copper IS NULL OR amount_copper >= 0),
    units INTEGER CHECK (units IS NULL OR units > 0),
    source_kind TEXT NOT NULL CHECK (source_kind IN ('client_scan','integration','manual','import')),
    quoted_at_epoch INTEGER NOT NULL CHECK (quoted_at_epoch >= 0),
    expires_at_epoch INTEGER CHECK (expires_at_epoch IS NULL OR expires_at_epoch >= quoted_at_epoch),
    availability TEXT NOT NULL CHECK (availability IN ('readable','unknown','stale')),
    notes TEXT,
    CHECK (availability <> 'unknown' OR (amount_copper IS NULL AND units IS NULL)),
    CHECK (availability <> 'readable' OR (amount_copper IS NOT NULL AND units IS NOT NULL))
);

CREATE TABLE activity_progress (
    id TEXT PRIMARY KEY,
    character_id TEXT NOT NULL REFERENCES characters(id),
    activity_id TEXT NOT NULL REFERENCES activities(id),
    recurrence_subject_key TEXT NOT NULL,
    period_key TEXT NOT NULL,
    state TEXT NOT NULL CHECK (state IN ('unknown','not_started','active','completed','deferred','blocked')),
    completion_origin TEXT NOT NULL CHECK (completion_origin IN ('unknown','game','manual')),
    completed_at_epoch INTEGER CHECK (completed_at_epoch IS NULL OR completed_at_epoch >= 0),
    next_available_at_epoch INTEGER CHECK (next_available_at_epoch IS NULL OR next_available_at_epoch >= 0),
    evidence_json TEXT NOT NULL DEFAULT '[]' CHECK (json_valid(evidence_json) AND json_type(evidence_json) = 'array'),
    UNIQUE (character_id, activity_id, recurrence_subject_key, period_key),
    CHECK (state <> 'completed' OR
        (completion_origin <> 'unknown' AND completed_at_epoch IS NOT NULL AND json_array_length(evidence_json) > 0))
);

CREATE TABLE plans (
    id TEXT PRIMARY KEY,
    character_id TEXT NOT NULL REFERENCES characters(id),
    release_id TEXT NOT NULL REFERENCES releases(id),
    status TEXT NOT NULL CHECK (status IN ('draft','active','paused','done','cancelled')),
    goal_preferences_json TEXT NOT NULL CHECK (json_valid(goal_preferences_json)),
    session_minutes INTEGER CHECK (session_minutes IS NULL OR session_minutes > 0),
    group_mode TEXT NOT NULL CHECK (group_mode IN ('solo','looking','ready','unknown')),
    gold_budget_copper INTEGER CHECK (gold_budget_copper IS NULL OR gold_budget_copper >= 0),
    gold_reserve_copper INTEGER CHECK (gold_reserve_copper IS NULL OR gold_reserve_copper >= 0),
    current_position INTEGER CHECK (current_position IS NULL OR current_position >= 0),
    created_at_epoch INTEGER NOT NULL CHECK (created_at_epoch >= 0)
);

CREATE TABLE plan_steps (
    id TEXT PRIMARY KEY,
    plan_id TEXT NOT NULL REFERENCES plans(id),
    activity_id TEXT NOT NULL REFERENCES activities(id),
    position INTEGER NOT NULL CHECK (position >= 0),
    status TEXT NOT NULL CHECK (status IN ('proposed','active','completed','deferred','blocked')),
    reason TEXT NOT NULL,
    decision_context_json TEXT NOT NULL DEFAULT '{}' CHECK (json_valid(decision_context_json)),
    UNIQUE (plan_id, position)
);

CREATE TABLE eligibility_assessments (
    id TEXT PRIMARY KEY,
    character_id TEXT NOT NULL REFERENCES characters(id),
    activity_id TEXT NOT NULL REFERENCES activities(id),
    release_id TEXT NOT NULL REFERENCES releases(id),
    truth TEXT NOT NULL CHECK (truth IN ('true','false','unknown')),
    evaluated_at_epoch INTEGER NOT NULL CHECK (evaluated_at_epoch >= 0),
    expires_at_epoch INTEGER NOT NULL CHECK (expires_at_epoch >= evaluated_at_epoch),
    requirements_json TEXT NOT NULL CHECK (json_valid(requirements_json) AND json_type(requirements_json) = 'array'),
    context_json TEXT NOT NULL DEFAULT '{}' CHECK (json_valid(context_json)),
    notes TEXT
);

CREATE INDEX facts_status_idx ON facts(release_id, status);
CREATE INDEX activities_status_idx ON activities(release_id, readiness, status);
CREATE INDEX requirements_activity_idx ON activity_requirements(activity_id, hard_gate);
CREATE INDEX observations_subject_idx ON observations(character_id, subject_key, metric, observed_at_epoch);
CREATE INDEX progress_period_idx ON activity_progress(character_id, period_key, state);
CREATE INDEX eligibility_character_idx ON eligibility_assessments(character_id, activity_id, evaluated_at_epoch);

CREATE VIEW v_catalog_research AS
SELECT a.id, a.title, a.category, a.readiness, a.status, a.release_id, r.kind AS recurrence_kind,
       r.scope AS recurrence_scope,
       (SELECT COUNT(*) FROM activity_facts af WHERE af.activity_id = a.id) AS linked_fact_count,
       (SELECT COUNT(*) FROM activity_requirements ar WHERE ar.activity_id = a.id AND ar.hard_gate = 1)
           AS hard_gate_count
FROM activities a JOIN recurrence_rules r ON r.id = a.recurrence_id;

-- A source-supported row is not enough to display "do this now".
-- Every hard requirement needs an explicit true result backed by either a reviewed
-- static fact or a fresh readable observation for this character, subject, metric,
-- and concrete activity instance. Missing discovery outputs stay unknown.
-- This view does not evaluate gameplay. Future adapters must produce the evidence.
CREATE VIEW v_actionable_catalog AS
SELECT a.id AS activity_id, a.title, a.category, a.release_id, e.character_id, e.id AS assessment_id
FROM activities a
JOIN releases rel ON rel.id = a.release_id
JOIN eligibility_assessments e ON e.activity_id = a.id AND e.release_id = a.release_id
WHERE a.readiness = 'ready' AND a.status = 'reviewed'
  AND rel.status IN ('validated','published')
  AND e.truth = 'true'
  AND json_type(e.context_json, '$.activity_instance_id') = 'text'
  AND length(trim(json_extract(e.context_json, '$.activity_instance_id'))) > 0
  AND json_type(e.context_json, '$.bindings') = 'object'
  AND json_extract(a.applicability_json, '$.step_type') IN ('verification','planning','gameplay')
  AND (json_extract(a.applicability_json, '$.step_type') IN ('verification','planning')
       OR EXISTS (SELECT 1 FROM activity_requirements gameplay_req
                  WHERE gameplay_req.activity_id = a.id AND gameplay_req.hard_gate = 1
                    AND gameplay_req.is_static = 0))
  AND json_type(a.applicability_json, '$.required_bindings') = 'array'
  AND NOT EXISTS (
    SELECT 1 FROM json_each(a.applicability_json, '$.required_bindings') required_binding
    WHERE required_binding.type <> 'text'
       OR NOT EXISTS (
         SELECT 1 FROM json_each(e.context_json, '$.bindings') bound
         WHERE bound.key = required_binding.value AND bound.type = 'text'
           AND length(trim(bound.value)) > 0 AND lower(trim(bound.value)) <> 'unknown'
       )
  )
  AND e.evaluated_at_epoch <= CAST(strftime('%s','now') AS INTEGER)
  AND e.expires_at_epoch > CAST(strftime('%s','now') AS INTEGER)
  AND NOT EXISTS (
    SELECT 1 FROM eligibility_assessments newer
    WHERE newer.character_id = e.character_id AND newer.activity_id = e.activity_id
      AND newer.release_id = e.release_id
      -- One template may have several concrete instances (recipes, bosses, runs).
      -- Only a later result for this instance can supersede its older result.
      -- Do not require equal bindings here: an unknown same-instance result must
      -- invalidate prior eligibility even when those bindings are unavailable.
      AND json_type(newer.context_json, '$.activity_instance_id') = 'text'
      AND json_extract(newer.context_json, '$.activity_instance_id') =
          json_extract(e.context_json, '$.activity_instance_id')
      AND (newer.evaluated_at_epoch > e.evaluated_at_epoch
           OR (newer.evaluated_at_epoch = e.evaluated_at_epoch AND newer.rowid > e.rowid))
  )
  AND NOT EXISTS (
    SELECT 1 FROM activity_requirements req
    WHERE req.activity_id = a.id AND req.hard_gate = 1
      AND NOT EXISTS (
        SELECT 1 FROM json_each(e.requirements_json) gate
        WHERE json_extract(gate.value, '$.requirement_id') = req.id
          AND json_extract(gate.value, '$.truth') = 'true'
          AND (SELECT COUNT(*) FROM json_each(e.requirements_json) duplicate_gate
               WHERE json_extract(duplicate_gate.value, '$.requirement_id') = req.id) = 1
          AND (
            (req.is_static = 1
             AND json_extract(gate.value, '$.basis') = 'catalog_fact'
             AND json_extract(gate.value, '$.fact_id') = req.source_fact_id
             AND EXISTS (
                 SELECT 1 FROM facts f
                 WHERE f.id = req.source_fact_id AND f.status IN ('source_supported','client_verified')
                   AND f.release_id = a.release_id
                   AND (f.valid_from IS NULL OR julianday(f.valid_from) <= julianday('now'))
                   AND (f.valid_to IS NULL OR julianday(f.valid_to) > julianday('now'))
                   AND (f.review_due_on IS NULL OR f.review_due_on >= date('now'))
             ))
            OR
            (req.is_static = 0
             AND json_extract(gate.value, '$.basis') IN ('client_observation','manual_confirmation')
             AND json_type(req.condition_json, '$.binding_key') = 'text'
             AND json_type(req.condition_json, '$.field') = 'text'
             AND length(trim(json_extract(req.condition_json, '$.field'))) > 0
             AND EXISTS (
                 SELECT 1 FROM observations obs
                 JOIN json_each(e.context_json, '$.bindings') bound
                   ON bound.key = json_extract(req.condition_json, '$.binding_key')
                 JOIN json_each(obs.context_json, '$.bindings') observed_binding
                   ON observed_binding.key = bound.key
                 WHERE obs.id = json_extract(gate.value, '$.observation_id')
                   AND obs.character_id = e.character_id AND obs.availability = 'readable'
                   AND bound.type = 'text' AND length(trim(bound.value)) > 0
                   AND lower(trim(bound.value)) <> 'unknown'
                   AND obs.subject_key = bound.value
                   AND obs.metric = json_extract(req.condition_json, '$.field')
                   AND observed_binding.type = 'text' AND observed_binding.value = bound.value
                   AND json_type(obs.context_json, '$.activity_instance_id') = 'text'
                   AND json_extract(obs.context_json, '$.activity_instance_id') =
                       json_extract(e.context_json, '$.activity_instance_id')
                   AND obs.observed_at_epoch <= e.evaluated_at_epoch
                   AND obs.expires_at_epoch IS NOT NULL
                   AND obs.expires_at_epoch > CAST(strftime('%s','now') AS INTEGER)
                   AND ((json_extract(gate.value, '$.basis') = 'client_observation' AND obs.source_kind = 'client')
                        OR (json_extract(gate.value, '$.basis') = 'manual_confirmation' AND obs.source_kind = 'manual'))
             ))
          )
      )
  )
  AND NOT EXISTS (
    SELECT 1 FROM activity_facts af JOIN facts f ON f.id = af.fact_id
    WHERE af.activity_id = a.id AND af.role IN ('eligibility','recurrence','route')
      AND (f.status NOT IN ('source_supported','client_verified')
           OR (f.valid_from IS NOT NULL AND julianday(f.valid_from) > julianday('now'))
           OR (f.valid_to IS NOT NULL AND julianday(f.valid_to) <= julianday('now'))
           OR (f.review_due_on IS NOT NULL AND f.review_due_on < date('now')))
  );
