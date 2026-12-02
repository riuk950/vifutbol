-- =============================================================================
-- HU 31.1 - Production Provisioning Step 01: Schema, 23 Tables, Constraints, Indexes
-- Target schema: vifutbolprod (clean start: 0 test/seed rows)
-- Idempotent: safe to run repeatedly against live production data
-- =============================================================================

CREATE SCHEMA IF NOT EXISTS vifutbolprod;
REVOKE ALL ON SCHEMA vifutbolprod FROM PUBLIC;
GRANT USAGE ON SCHEMA vifutbolprod TO anon, authenticated, service_role;

CREATE TABLE IF NOT EXISTS vifutbolprod.coach_profiles (
    user_account_id uuid NOT NULL,
    club_name text DEFAULT ''::text,
    license_level text DEFAULT ''::text,
    phone text DEFAULT ''::text,
    created_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    first_name text,
    second_name text,
    first_surname text,
    second_surname text,
    sex text,
    birth_date date,
    blood_type text,
    department text,
    municipality text,
    document_front_url text,
    document_back_url text
);

CREATE TABLE IF NOT EXISTS vifutbolprod.digital_match_reports (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    match_id uuid NOT NULL,
    tournament_id uuid NOT NULL,
    home_tournament_team_id uuid NOT NULL,
    away_tournament_team_id uuid NOT NULL,
    home_score integer DEFAULT 0 NOT NULL,
    away_score integer DEFAULT 0 NOT NULL,
    home_penalty_score integer,
    away_penalty_score integer,
    current_period text DEFAULT 'notStarted'::text NOT NULL,
    period_started_at timestamp with time zone,
    elapsed_seconds_before_current_period integer DEFAULT 0 NOT NULL,
    closed_at timestamp with time zone,
    closed_by_user_id uuid,
    observations text,
    created_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    referee_observations text,
    CONSTRAINT digital_match_reports_away_penalty_score_check CHECK (((away_penalty_score IS NULL) OR (away_penalty_score >= 0))),
    CONSTRAINT digital_match_reports_away_score_check CHECK ((away_score >= 0)),
    CONSTRAINT digital_match_reports_check CHECK ((home_tournament_team_id <> away_tournament_team_id)),
    CONSTRAINT digital_match_reports_current_period_check CHECK ((current_period = ANY (ARRAY['notStarted'::text, 'firstHalf'::text, 'halftime'::text, 'secondHalf'::text, 'extraTime'::text, 'penalties'::text, 'closed'::text]))),
    CONSTRAINT digital_match_reports_elapsed_seconds_before_current_peri_check CHECK ((elapsed_seconds_before_current_period >= 0)),
    CONSTRAINT digital_match_reports_home_penalty_score_check CHECK (((home_penalty_score IS NULL) OR (home_penalty_score >= 0))),
    CONSTRAINT digital_match_reports_home_score_check CHECK ((home_score >= 0))
);

CREATE TABLE IF NOT EXISTS vifutbolprod.fan_favorite_teams (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    tournament_id uuid NOT NULL,
    team_id uuid NOT NULL,
    team_name text NOT NULL,
    notifications_enabled boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL
);

CREATE TABLE IF NOT EXISTS vifutbolprod.fan_favorites (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_account_id uuid NOT NULL,
    target_type text NOT NULL,
    target_id text NOT NULL,
    target_name text NOT NULL,
    target_subtitle text,
    target_avatar_url text,
    created_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    CONSTRAINT fan_favorites_target_id_check CHECK ((char_length(TRIM(BOTH FROM target_id)) > 0)),
    CONSTRAINT fan_favorites_target_name_check CHECK ((char_length(TRIM(BOTH FROM target_name)) > 0)),
    CONSTRAINT fan_favorites_target_type_check CHECK ((target_type = ANY (ARRAY['competition'::text, 'team'::text, 'player'::text])))
);

CREATE TABLE IF NOT EXISTS vifutbolprod.fan_profiles (
    user_account_id uuid NOT NULL,
    city text DEFAULT ''::text,
    phone text DEFAULT ''::text,
    preferences text DEFAULT ''::text,
    created_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    photo_url text
);

CREATE TABLE IF NOT EXISTS vifutbolprod.match_events (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    report_id uuid NOT NULL,
    match_id uuid NOT NULL,
    event_type text NOT NULL,
    minute integer NOT NULL,
    tournament_team_id uuid NOT NULL,
    primary_player_id uuid,
    primary_player_name text,
    primary_player_shirt_number integer,
    secondary_player_id uuid,
    secondary_player_name text,
    secondary_player_shirt_number integer,
    linked_parent_event_id uuid,
    description text,
    is_synced boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    CONSTRAINT match_events_event_type_check CHECK ((event_type = ANY (ARRAY['goal'::text, 'assist'::text, 'yellowCard'::text, 'redCard'::text, 'substitution'::text]))),
    CONSTRAINT match_events_minute_check CHECK (((minute >= 1) AND (minute <= 130)))
);

CREATE TABLE IF NOT EXISTS vifutbolprod.match_lineup_convocations (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tournament_id uuid NOT NULL,
    tournament_team_id uuid NOT NULL,
    match_id uuid,
    match_label text DEFAULT 'Próximo Partido Oficial'::text NOT NULL,
    starter_player_ids uuid[] DEFAULT ARRAY[]::uuid[] NOT NULL,
    substitute_player_ids uuid[] DEFAULT ARRAY[]::uuid[] NOT NULL,
    captain_player_id uuid,
    status text DEFAULT 'draft'::text NOT NULL,
    confirmed_starter_player_ids uuid[] DEFAULT ARRAY[]::uuid[] NOT NULL,
    confirmed_substitute_player_ids uuid[] DEFAULT ARRAY[]::uuid[] NOT NULL,
    confirmed_captain_player_id uuid,
    confirmed_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    CONSTRAINT match_lineup_convocations_status_check CHECK ((status = ANY (ARRAY['draft'::text, 'confirmed'::text])))
);

CREATE TABLE IF NOT EXISTS vifutbolprod.match_live_alerts (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    match_id uuid NOT NULL,
    tournament_id uuid NOT NULL,
    alert_type text NOT NULL,
    title text NOT NULL,
    message text NOT NULL,
    alert_timestamp timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    is_read boolean DEFAULT false NOT NULL,
    created_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    recipient_user_id uuid,
    CONSTRAINT match_live_alerts_alert_type_check CHECK ((alert_type = ANY (ARRAY['kickoff'::text, 'goal'::text, 'fullTime'::text, 'rescheduling'::text, 'refereeMatchAssigned'::text])))
);

CREATE TABLE IF NOT EXISTS vifutbolprod.match_referees (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_account_id uuid,
    full_name text NOT NULL,
    certification_level text NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    document_id text,
    normalized_document_id text,
    phone text,
    first_name text,
    second_name text,
    first_surname text,
    second_surname text,
    sex text,
    birth_date date,
    blood_type text,
    department text,
    municipality text,
    document_front_url text,
    document_back_url text,
    certification_document_url text,
    photo_url text,
    CONSTRAINT match_referees_full_name_check CHECK ((char_length(TRIM(BOTH FROM full_name)) >= 3))
);

CREATE TABLE IF NOT EXISTS vifutbolprod.matches (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tournament_id uuid NOT NULL,
    round_number integer NOT NULL,
    round_name text NOT NULL,
    home_tournament_team_id uuid NOT NULL,
    away_tournament_team_id uuid NOT NULL,
    scheduled_at timestamp with time zone,
    scheduled_end_at timestamp with time zone,
    venue_id uuid,
    pitch_id uuid,
    pitch_name text,
    referee_id uuid,
    referee_name text,
    status text DEFAULT 'pendingSchedule'::text NOT NULL,
    home_score integer,
    away_score integer,
    home_penalty_score integer,
    away_penalty_score integer,
    group_name text,
    created_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    CONSTRAINT matches_away_penalty_score_check CHECK (((away_penalty_score IS NULL) OR (away_penalty_score >= 0))),
    CONSTRAINT matches_away_score_check CHECK (((away_score IS NULL) OR (away_score >= 0))),
    CONSTRAINT matches_check CHECK ((home_tournament_team_id <> away_tournament_team_id)),
    CONSTRAINT matches_home_penalty_score_check CHECK (((home_penalty_score IS NULL) OR (home_penalty_score >= 0))),
    CONSTRAINT matches_home_score_check CHECK (((home_score IS NULL) OR (home_score >= 0))),
    CONSTRAINT matches_round_number_check CHECK ((round_number >= 1)),
    CONSTRAINT matches_status_check CHECK ((status = ANY (ARRAY['pendingSchedule'::text, 'scheduled'::text, 'inProgress'::text, 'completed'::text, 'postponed'::text, 'cancelled'::text])))
);

CREATE TABLE IF NOT EXISTS vifutbolprod.organizer_profiles (
    user_account_id uuid NOT NULL,
    organization_name text DEFAULT ''::text,
    base_city text DEFAULT ''::text,
    phone text DEFAULT ''::text,
    created_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    first_name text,
    second_name text,
    first_surname text,
    second_surname text,
    sex text,
    birth_date date,
    blood_type text,
    department text,
    municipality text,
    document_front_url text,
    document_back_url text,
    photo_url text
);

CREATE TABLE IF NOT EXISTS vifutbolprod.player_internal_trackings (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    player_id uuid NOT NULL,
    tournament_team_id uuid NOT NULL,
    tournament_id uuid NOT NULL,
    coach_id uuid,
    matches_played integer DEFAULT 0 NOT NULL,
    goals integer DEFAULT 0 NOT NULL,
    assists integer DEFAULT 0 NOT NULL,
    yellow_cards integer DEFAULT 0 NOT NULL,
    red_cards integer DEFAULT 0 NOT NULL,
    pending_suspension_matches integer DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    CONSTRAINT player_internal_trackings_assists_check CHECK ((assists >= 0)),
    CONSTRAINT player_internal_trackings_goals_check CHECK ((goals >= 0)),
    CONSTRAINT player_internal_trackings_matches_played_check CHECK ((matches_played >= 0)),
    CONSTRAINT player_internal_trackings_pending_suspension_matches_check CHECK ((pending_suspension_matches >= 0)),
    CONSTRAINT player_internal_trackings_red_cards_check CHECK ((red_cards >= 0)),
    CONSTRAINT player_internal_trackings_yellow_cards_check CHECK ((yellow_cards >= 0))
);

CREATE TABLE IF NOT EXISTS vifutbolprod.players (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tournament_team_id uuid,
    tournament_id uuid,
    user_account_id uuid,
    full_name text NOT NULL,
    document_id text NOT NULL,
    normalized_document_id text NOT NULL,
    shirt_number integer,
    "position" text,
    is_eligible boolean DEFAULT false NOT NULL,
    created_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    phone text,
    first_name text,
    second_name text,
    first_surname text,
    second_surname text,
    sex text,
    birth_date date,
    blood_type text,
    department text,
    municipality text,
    secondary_positions text[] DEFAULT '{}'::text[] NOT NULL,
    document_front_url text,
    document_back_url text,
    photo_url text,
    CONSTRAINT chk_players_blood_type CHECK (((blood_type IS NULL) OR (blood_type = ANY (ARRAY['O+'::text, 'O-'::text, 'A+'::text, 'A-'::text, 'B+'::text, 'B-'::text, 'AB+'::text, 'AB-'::text])))),
    CONSTRAINT chk_players_sex CHECK (((sex IS NULL) OR (sex = ANY (ARRAY['male'::text, 'female'::text, 'other'::text])))),
    CONSTRAINT players_document_id_check CHECK ((char_length(TRIM(BOTH FROM document_id)) >= 5)),
    CONSTRAINT players_full_name_check CHECK ((char_length(TRIM(BOTH FROM full_name)) >= 3)),
    CONSTRAINT players_position_check CHECK (("position" = ANY (ARRAY['goalkeeper'::text, 'defender'::text, 'midfielder'::text, 'forward'::text]))),
    CONSTRAINT players_shirt_number_check CHECK (((shirt_number >= 1) AND (shirt_number <= 99)))
);

CREATE TABLE IF NOT EXISTS vifutbolprod.rule_audit_entries (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tournament_id uuid NOT NULL,
    recorded_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    summary text NOT NULL,
    reason text NOT NULL,
    recalculation_confirmed boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL
);

CREATE TABLE IF NOT EXISTS vifutbolprod.season_honor_rolls (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tournament_id uuid NOT NULL,
    tournament_name text NOT NULL,
    closed_at timestamp with time zone NOT NULL,
    champion_team_id uuid NOT NULL,
    champion_team_name text NOT NULL,
    champion_short_code text NOT NULL,
    runner_up_team_id uuid NOT NULL,
    runner_up_team_name text NOT NULL,
    runner_up_short_code text NOT NULL,
    top_scorer_player_id uuid,
    top_scorer_player_name text,
    top_scorer_team_name text,
    top_scorer_goals integer DEFAULT 0 NOT NULL,
    best_defense_team_id uuid NOT NULL,
    best_defense_team_name text NOT NULL,
    best_defense_short_code text NOT NULL,
    best_defense_goals_against integer NOT NULL,
    created_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    CONSTRAINT season_honor_rolls_best_defense_goals_against_check CHECK ((best_defense_goals_against >= 0)),
    CONSTRAINT season_honor_rolls_check CHECK ((champion_team_id <> runner_up_team_id)),
    CONSTRAINT season_honor_rolls_top_scorer_goals_check CHECK ((top_scorer_goals >= 0))
);

CREATE TABLE IF NOT EXISTS vifutbolprod.sports_venues (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    organizer_id uuid,
    name text NOT NULL,
    address text NOT NULL,
    urban_reference text DEFAULT ''::text NOT NULL,
    latitude double precision NOT NULL,
    longitude double precision NOT NULL,
    status text DEFAULT 'active'::text NOT NULL,
    created_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    CONSTRAINT sports_venues_address_check CHECK ((char_length(TRIM(BOTH FROM address)) >= 5)),
    CONSTRAINT sports_venues_name_check CHECK ((char_length(TRIM(BOTH FROM name)) >= 3)),
    CONSTRAINT sports_venues_status_check CHECK ((status = ANY (ARRAY['active'::text, 'maintenance'::text, 'inactive'::text])))
);

CREATE TABLE IF NOT EXISTS vifutbolprod.team_join_requests (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    team_id uuid NOT NULL,
    tournament_team_id uuid,
    coach_account_id uuid NOT NULL,
    player_account_id uuid NOT NULL,
    shirt_number integer NOT NULL,
    "position" text NOT NULL,
    status text DEFAULT 'pending'::text NOT NULL,
    created_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    CONSTRAINT team_join_requests_position_check CHECK (("position" = ANY (ARRAY['goalkeeper'::text, 'defender'::text, 'midfielder'::text, 'forward'::text]))),
    CONSTRAINT team_join_requests_shirt_number_check CHECK (((shirt_number >= 1) AND (shirt_number <= 99))),
    CONSTRAINT team_join_requests_status_check CHECK ((status = ANY (ARRAY['pending'::text, 'accepted'::text, 'rejected'::text, 'cancelled'::text])))
);

CREATE TABLE IF NOT EXISTS vifutbolprod.teams (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    coach_id uuid,
    name text NOT NULL,
    normalized_name text NOT NULL,
    short_code text NOT NULL,
    crest_shape text DEFAULT 'shield'::text NOT NULL,
    primary_color_hex bigint DEFAULT '4278249078'::bigint NOT NULL,
    secondary_color_hex bigint DEFAULT '4278849047'::bigint NOT NULL,
    category text,
    created_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    delegate_name text,
    founded_date date,
    crest_url text,
    CONSTRAINT teams_crest_shape_check CHECK ((crest_shape = ANY (ARRAY['shield'::text, 'circle'::text, 'diamond'::text, 'hexagon'::text]))),
    CONSTRAINT teams_name_check CHECK ((char_length(TRIM(BOTH FROM name)) >= 3)),
    CONSTRAINT teams_short_code_check CHECK (((char_length(TRIM(BOTH FROM short_code)) >= 2) AND (char_length(TRIM(BOTH FROM short_code)) <= 4)))
);

CREATE TABLE IF NOT EXISTS vifutbolprod.tournament_news (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tournament_id uuid NOT NULL,
    title text NOT NULL,
    body text NOT NULL,
    category text NOT NULL,
    published_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    author_user_id uuid,
    author_name text NOT NULL,
    is_pinned boolean DEFAULT false NOT NULL,
    created_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    CONSTRAINT tournament_news_body_check CHECK (((char_length(TRIM(BOTH FROM body)) >= 5) AND (char_length(TRIM(BOTH FROM body)) <= 3000))),
    CONSTRAINT tournament_news_category_check CHECK ((category = ANY (ARRAY['generalAnnouncement'::text, 'disciplinaryBulletin'::text, 'reschedulingNotice'::text]))),
    CONSTRAINT tournament_news_title_check CHECK (((char_length(TRIM(BOTH FROM title)) >= 3) AND (char_length(TRIM(BOTH FROM title)) <= 120)))
);

CREATE TABLE IF NOT EXISTS vifutbolprod.tournament_teams (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tournament_id uuid NOT NULL,
    team_id uuid NOT NULL,
    group_name text,
    eligibility_status text DEFAULT 'pendingVerification'::text NOT NULL,
    created_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    CONSTRAINT tournament_teams_eligibility_status_check CHECK ((eligibility_status = ANY (ARRAY['pendingVerification'::text, 'eligible'::text])))
);

CREATE TABLE IF NOT EXISTS vifutbolprod.tournaments (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    organizer_id uuid,
    name text NOT NULL,
    category text NOT NULL,
    start_date timestamp with time zone NOT NULL,
    end_date timestamp with time zone NOT NULL,
    format text NOT NULL,
    status text DEFAULT 'openRegistration'::text NOT NULL,
    rules_config jsonb DEFAULT '{}'::jsonb NOT NULL,
    venue_ids uuid[] DEFAULT ARRAY[]::uuid[] NOT NULL,
    created_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    CONSTRAINT tournaments_check CHECK ((end_date >= start_date)),
    CONSTRAINT tournaments_format_check CHECK ((format = ANY (ARRAY['league'::text, 'knockoutCup'::text, 'mixedGroupsAndKnockout'::text]))),
    CONSTRAINT tournaments_name_check CHECK ((char_length(TRIM(BOTH FROM name)) >= 3)),
    CONSTRAINT tournaments_status_check CHECK ((status = ANY (ARRAY['openRegistration'::text, 'inProgress'::text, 'finished'::text])))
);

CREATE TABLE IF NOT EXISTS vifutbolprod.user_accounts (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    auth_user_id uuid,
    full_name text NOT NULL,
    email text NOT NULL,
    active_role text DEFAULT 'fan'::text NOT NULL,
    authorized_roles text[] DEFAULT ARRAY['fan'::text] NOT NULL,
    is_guest_fan boolean DEFAULT false NOT NULL,
    onboarding_completed boolean DEFAULT false NOT NULL,
    created_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    phone text,
    document_id text,
    normalized_document_id text,
    photo_url text,
    CONSTRAINT user_accounts_active_role_check CHECK ((active_role = ANY (ARRAY['organizer'::text, 'coach'::text, 'referee'::text, 'player'::text, 'fan'::text]))),
    CONSTRAINT user_accounts_full_name_check CHECK ((char_length(TRIM(BOTH FROM full_name)) >= 2))
);

CREATE TABLE IF NOT EXISTS vifutbolprod.venue_pitches (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    venue_id uuid NOT NULL,
    name text NOT NULL,
    surface_type text NOT NULL,
    format text NOT NULL,
    capacity integer DEFAULT 0 NOT NULL,
    has_lighting boolean DEFAULT false NOT NULL,
    status text DEFAULT 'active'::text NOT NULL,
    created_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    CONSTRAINT venue_pitches_capacity_check CHECK ((capacity >= 0)),
    CONSTRAINT venue_pitches_format_check CHECK ((format = ANY (ARRAY['football11'::text, 'football9'::text, 'football7'::text, 'football5'::text]))),
    CONSTRAINT venue_pitches_name_check CHECK ((char_length(TRIM(BOTH FROM name)) >= 2)),
    CONSTRAINT venue_pitches_status_check CHECK ((status = ANY (ARRAY['active'::text, 'maintenance'::text, 'inactive'::text]))),
    CONSTRAINT venue_pitches_surface_type_check CHECK ((surface_type = ANY (ARRAY['naturalGrass'::text, 'syntheticGrass'::text, 'hybrid'::text, 'indoorCourt'::text, 'dirt'::text])))
);

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'coach_profiles_pkey') THEN
    ALTER TABLE ONLY vifutbolprod.coach_profiles
    ADD CONSTRAINT coach_profiles_pkey PRIMARY KEY (user_account_id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'digital_match_reports_match_id_key') THEN
    ALTER TABLE ONLY vifutbolprod.digital_match_reports
    ADD CONSTRAINT digital_match_reports_match_id_key UNIQUE (match_id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'digital_match_reports_pkey') THEN
    ALTER TABLE ONLY vifutbolprod.digital_match_reports
    ADD CONSTRAINT digital_match_reports_pkey PRIMARY KEY (id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'fan_favorite_teams_pkey') THEN
    ALTER TABLE ONLY vifutbolprod.fan_favorite_teams
    ADD CONSTRAINT fan_favorite_teams_pkey PRIMARY KEY (id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'fan_favorite_teams_user_id_tournament_id_team_id_key') THEN
    ALTER TABLE ONLY vifutbolprod.fan_favorite_teams
    ADD CONSTRAINT fan_favorite_teams_user_id_tournament_id_team_id_key UNIQUE (user_id, tournament_id, team_id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'fan_favorites_pkey') THEN
    ALTER TABLE ONLY vifutbolprod.fan_favorites
    ADD CONSTRAINT fan_favorites_pkey PRIMARY KEY (id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'fan_profiles_pkey') THEN
    ALTER TABLE ONLY vifutbolprod.fan_profiles
    ADD CONSTRAINT fan_profiles_pkey PRIMARY KEY (user_account_id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'match_events_pkey') THEN
    ALTER TABLE ONLY vifutbolprod.match_events
    ADD CONSTRAINT match_events_pkey PRIMARY KEY (id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'match_lineup_convocations_pkey') THEN
    ALTER TABLE ONLY vifutbolprod.match_lineup_convocations
    ADD CONSTRAINT match_lineup_convocations_pkey PRIMARY KEY (id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'match_live_alerts_pkey') THEN
    ALTER TABLE ONLY vifutbolprod.match_live_alerts
    ADD CONSTRAINT match_live_alerts_pkey PRIMARY KEY (id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'match_referees_pkey') THEN
    ALTER TABLE ONLY vifutbolprod.match_referees
    ADD CONSTRAINT match_referees_pkey PRIMARY KEY (id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'matches_pkey') THEN
    ALTER TABLE ONLY vifutbolprod.matches
    ADD CONSTRAINT matches_pkey PRIMARY KEY (id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'organizer_profiles_pkey') THEN
    ALTER TABLE ONLY vifutbolprod.organizer_profiles
    ADD CONSTRAINT organizer_profiles_pkey PRIMARY KEY (user_account_id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'player_internal_trackings_pkey') THEN
    ALTER TABLE ONLY vifutbolprod.player_internal_trackings
    ADD CONSTRAINT player_internal_trackings_pkey PRIMARY KEY (id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'player_internal_trackings_player_id_tournament_team_id_key') THEN
    ALTER TABLE ONLY vifutbolprod.player_internal_trackings
    ADD CONSTRAINT player_internal_trackings_player_id_tournament_team_id_key UNIQUE (player_id, tournament_team_id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'players_pkey') THEN
    ALTER TABLE ONLY vifutbolprod.players
    ADD CONSTRAINT players_pkey PRIMARY KEY (id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'players_tournament_id_normalized_document_id_key') THEN
    ALTER TABLE ONLY vifutbolprod.players
    ADD CONSTRAINT players_tournament_id_normalized_document_id_key UNIQUE (tournament_id, normalized_document_id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'players_tournament_team_id_shirt_number_key') THEN
    ALTER TABLE ONLY vifutbolprod.players
    ADD CONSTRAINT players_tournament_team_id_shirt_number_key UNIQUE (tournament_team_id, shirt_number);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'rule_audit_entries_pkey') THEN
    ALTER TABLE ONLY vifutbolprod.rule_audit_entries
    ADD CONSTRAINT rule_audit_entries_pkey PRIMARY KEY (id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'season_honor_rolls_pkey') THEN
    ALTER TABLE ONLY vifutbolprod.season_honor_rolls
    ADD CONSTRAINT season_honor_rolls_pkey PRIMARY KEY (id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'season_honor_rolls_tournament_id_key') THEN
    ALTER TABLE ONLY vifutbolprod.season_honor_rolls
    ADD CONSTRAINT season_honor_rolls_tournament_id_key UNIQUE (tournament_id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'sports_venues_pkey') THEN
    ALTER TABLE ONLY vifutbolprod.sports_venues
    ADD CONSTRAINT sports_venues_pkey PRIMARY KEY (id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'team_join_requests_pkey') THEN
    ALTER TABLE ONLY vifutbolprod.team_join_requests
    ADD CONSTRAINT team_join_requests_pkey PRIMARY KEY (id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'teams_normalized_name_key') THEN
    ALTER TABLE ONLY vifutbolprod.teams
    ADD CONSTRAINT teams_normalized_name_key UNIQUE (normalized_name);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'teams_pkey') THEN
    ALTER TABLE ONLY vifutbolprod.teams
    ADD CONSTRAINT teams_pkey PRIMARY KEY (id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'tournament_news_pkey') THEN
    ALTER TABLE ONLY vifutbolprod.tournament_news
    ADD CONSTRAINT tournament_news_pkey PRIMARY KEY (id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'tournament_teams_pkey') THEN
    ALTER TABLE ONLY vifutbolprod.tournament_teams
    ADD CONSTRAINT tournament_teams_pkey PRIMARY KEY (id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'tournament_teams_tournament_id_team_id_key') THEN
    ALTER TABLE ONLY vifutbolprod.tournament_teams
    ADD CONSTRAINT tournament_teams_tournament_id_team_id_key UNIQUE (tournament_id, team_id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'tournaments_pkey') THEN
    ALTER TABLE ONLY vifutbolprod.tournaments
    ADD CONSTRAINT tournaments_pkey PRIMARY KEY (id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'uq_fan_favorites_user_target') THEN
    ALTER TABLE ONLY vifutbolprod.fan_favorites
    ADD CONSTRAINT uq_fan_favorites_user_target UNIQUE (user_account_id, target_type, target_id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'user_accounts_auth_user_id_key') THEN
    ALTER TABLE ONLY vifutbolprod.user_accounts
    ADD CONSTRAINT user_accounts_auth_user_id_key UNIQUE (auth_user_id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'user_accounts_email_key') THEN
    ALTER TABLE ONLY vifutbolprod.user_accounts
    ADD CONSTRAINT user_accounts_email_key UNIQUE (email);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'user_accounts_pkey') THEN
    ALTER TABLE ONLY vifutbolprod.user_accounts
    ADD CONSTRAINT user_accounts_pkey PRIMARY KEY (id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'venue_pitches_pkey') THEN
    ALTER TABLE ONLY vifutbolprod.venue_pitches
    ADD CONSTRAINT venue_pitches_pkey PRIMARY KEY (id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'coach_profiles_user_account_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.coach_profiles
    ADD CONSTRAINT coach_profiles_user_account_id_fkey FOREIGN KEY (user_account_id) REFERENCES vifutbolprod.user_accounts(id) ON DELETE CASCADE;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'digital_match_reports_away_tournament_team_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.digital_match_reports
    ADD CONSTRAINT digital_match_reports_away_tournament_team_id_fkey FOREIGN KEY (away_tournament_team_id) REFERENCES vifutbolprod.tournament_teams(id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'digital_match_reports_closed_by_user_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.digital_match_reports
    ADD CONSTRAINT digital_match_reports_closed_by_user_id_fkey FOREIGN KEY (closed_by_user_id) REFERENCES vifutbolprod.user_accounts(id) ON DELETE SET NULL;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'digital_match_reports_home_tournament_team_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.digital_match_reports
    ADD CONSTRAINT digital_match_reports_home_tournament_team_id_fkey FOREIGN KEY (home_tournament_team_id) REFERENCES vifutbolprod.tournament_teams(id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'digital_match_reports_match_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.digital_match_reports
    ADD CONSTRAINT digital_match_reports_match_id_fkey FOREIGN KEY (match_id) REFERENCES vifutbolprod.matches(id) ON DELETE CASCADE;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'digital_match_reports_tournament_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.digital_match_reports
    ADD CONSTRAINT digital_match_reports_tournament_id_fkey FOREIGN KEY (tournament_id) REFERENCES vifutbolprod.tournaments(id) ON DELETE CASCADE;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'fan_favorite_teams_team_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.fan_favorite_teams
    ADD CONSTRAINT fan_favorite_teams_team_id_fkey FOREIGN KEY (team_id) REFERENCES vifutbolprod.teams(id) ON DELETE CASCADE;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'fan_favorite_teams_tournament_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.fan_favorite_teams
    ADD CONSTRAINT fan_favorite_teams_tournament_id_fkey FOREIGN KEY (tournament_id) REFERENCES vifutbolprod.tournaments(id) ON DELETE CASCADE;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'fan_favorite_teams_user_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.fan_favorite_teams
    ADD CONSTRAINT fan_favorite_teams_user_id_fkey FOREIGN KEY (user_id) REFERENCES vifutbolprod.user_accounts(id) ON DELETE CASCADE;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'fan_favorites_user_account_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.fan_favorites
    ADD CONSTRAINT fan_favorites_user_account_id_fkey FOREIGN KEY (user_account_id) REFERENCES vifutbolprod.user_accounts(id) ON DELETE CASCADE;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'fan_profiles_user_account_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.fan_profiles
    ADD CONSTRAINT fan_profiles_user_account_id_fkey FOREIGN KEY (user_account_id) REFERENCES vifutbolprod.user_accounts(id) ON DELETE CASCADE;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'match_events_linked_parent_event_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.match_events
    ADD CONSTRAINT match_events_linked_parent_event_id_fkey FOREIGN KEY (linked_parent_event_id) REFERENCES vifutbolprod.match_events(id) ON DELETE SET NULL;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'match_events_match_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.match_events
    ADD CONSTRAINT match_events_match_id_fkey FOREIGN KEY (match_id) REFERENCES vifutbolprod.matches(id) ON DELETE CASCADE;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'match_events_primary_player_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.match_events
    ADD CONSTRAINT match_events_primary_player_id_fkey FOREIGN KEY (primary_player_id) REFERENCES vifutbolprod.players(id) ON DELETE SET NULL;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'match_events_report_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.match_events
    ADD CONSTRAINT match_events_report_id_fkey FOREIGN KEY (report_id) REFERENCES vifutbolprod.digital_match_reports(id) ON DELETE CASCADE;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'match_events_secondary_player_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.match_events
    ADD CONSTRAINT match_events_secondary_player_id_fkey FOREIGN KEY (secondary_player_id) REFERENCES vifutbolprod.players(id) ON DELETE SET NULL;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'match_events_tournament_team_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.match_events
    ADD CONSTRAINT match_events_tournament_team_id_fkey FOREIGN KEY (tournament_team_id) REFERENCES vifutbolprod.tournament_teams(id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'match_lineup_convocations_captain_player_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.match_lineup_convocations
    ADD CONSTRAINT match_lineup_convocations_captain_player_id_fkey FOREIGN KEY (captain_player_id) REFERENCES vifutbolprod.players(id) ON DELETE SET NULL;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'match_lineup_convocations_confirmed_captain_player_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.match_lineup_convocations
    ADD CONSTRAINT match_lineup_convocations_confirmed_captain_player_id_fkey FOREIGN KEY (confirmed_captain_player_id) REFERENCES vifutbolprod.players(id) ON DELETE SET NULL;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'match_lineup_convocations_match_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.match_lineup_convocations
    ADD CONSTRAINT match_lineup_convocations_match_id_fkey FOREIGN KEY (match_id) REFERENCES vifutbolprod.matches(id) ON DELETE SET NULL;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'match_lineup_convocations_tournament_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.match_lineup_convocations
    ADD CONSTRAINT match_lineup_convocations_tournament_id_fkey FOREIGN KEY (tournament_id) REFERENCES vifutbolprod.tournaments(id) ON DELETE CASCADE;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'match_lineup_convocations_tournament_team_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.match_lineup_convocations
    ADD CONSTRAINT match_lineup_convocations_tournament_team_id_fkey FOREIGN KEY (tournament_team_id) REFERENCES vifutbolprod.tournament_teams(id) ON DELETE CASCADE;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'match_live_alerts_match_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.match_live_alerts
    ADD CONSTRAINT match_live_alerts_match_id_fkey FOREIGN KEY (match_id) REFERENCES vifutbolprod.matches(id) ON DELETE CASCADE;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'match_live_alerts_recipient_user_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.match_live_alerts
    ADD CONSTRAINT match_live_alerts_recipient_user_id_fkey FOREIGN KEY (recipient_user_id) REFERENCES vifutbolprod.user_accounts(id) ON DELETE CASCADE;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'match_live_alerts_tournament_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.match_live_alerts
    ADD CONSTRAINT match_live_alerts_tournament_id_fkey FOREIGN KEY (tournament_id) REFERENCES vifutbolprod.tournaments(id) ON DELETE CASCADE;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'match_referees_user_account_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.match_referees
    ADD CONSTRAINT match_referees_user_account_id_fkey FOREIGN KEY (user_account_id) REFERENCES vifutbolprod.user_accounts(id) ON DELETE SET NULL;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'matches_away_tournament_team_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.matches
    ADD CONSTRAINT matches_away_tournament_team_id_fkey FOREIGN KEY (away_tournament_team_id) REFERENCES vifutbolprod.tournament_teams(id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'matches_home_tournament_team_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.matches
    ADD CONSTRAINT matches_home_tournament_team_id_fkey FOREIGN KEY (home_tournament_team_id) REFERENCES vifutbolprod.tournament_teams(id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'matches_pitch_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.matches
    ADD CONSTRAINT matches_pitch_id_fkey FOREIGN KEY (pitch_id) REFERENCES vifutbolprod.venue_pitches(id) ON DELETE SET NULL;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'matches_referee_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.matches
    ADD CONSTRAINT matches_referee_id_fkey FOREIGN KEY (referee_id) REFERENCES vifutbolprod.match_referees(id) ON DELETE SET NULL;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'matches_tournament_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.matches
    ADD CONSTRAINT matches_tournament_id_fkey FOREIGN KEY (tournament_id) REFERENCES vifutbolprod.tournaments(id) ON DELETE CASCADE;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'matches_venue_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.matches
    ADD CONSTRAINT matches_venue_id_fkey FOREIGN KEY (venue_id) REFERENCES vifutbolprod.sports_venues(id) ON DELETE SET NULL;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'organizer_profiles_user_account_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.organizer_profiles
    ADD CONSTRAINT organizer_profiles_user_account_id_fkey FOREIGN KEY (user_account_id) REFERENCES vifutbolprod.user_accounts(id) ON DELETE CASCADE;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'player_internal_trackings_coach_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.player_internal_trackings
    ADD CONSTRAINT player_internal_trackings_coach_id_fkey FOREIGN KEY (coach_id) REFERENCES vifutbolprod.user_accounts(id) ON DELETE SET NULL;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'player_internal_trackings_player_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.player_internal_trackings
    ADD CONSTRAINT player_internal_trackings_player_id_fkey FOREIGN KEY (player_id) REFERENCES vifutbolprod.players(id) ON DELETE CASCADE;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'player_internal_trackings_tournament_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.player_internal_trackings
    ADD CONSTRAINT player_internal_trackings_tournament_id_fkey FOREIGN KEY (tournament_id) REFERENCES vifutbolprod.tournaments(id) ON DELETE CASCADE;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'player_internal_trackings_tournament_team_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.player_internal_trackings
    ADD CONSTRAINT player_internal_trackings_tournament_team_id_fkey FOREIGN KEY (tournament_team_id) REFERENCES vifutbolprod.tournament_teams(id) ON DELETE CASCADE;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'players_tournament_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.players
    ADD CONSTRAINT players_tournament_id_fkey FOREIGN KEY (tournament_id) REFERENCES vifutbolprod.tournaments(id) ON DELETE CASCADE;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'players_tournament_team_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.players
    ADD CONSTRAINT players_tournament_team_id_fkey FOREIGN KEY (tournament_team_id) REFERENCES vifutbolprod.tournament_teams(id) ON DELETE CASCADE;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'players_user_account_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.players
    ADD CONSTRAINT players_user_account_id_fkey FOREIGN KEY (user_account_id) REFERENCES vifutbolprod.user_accounts(id) ON DELETE SET NULL;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'rule_audit_entries_tournament_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.rule_audit_entries
    ADD CONSTRAINT rule_audit_entries_tournament_id_fkey FOREIGN KEY (tournament_id) REFERENCES vifutbolprod.tournaments(id) ON DELETE CASCADE;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'season_honor_rolls_best_defense_team_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.season_honor_rolls
    ADD CONSTRAINT season_honor_rolls_best_defense_team_id_fkey FOREIGN KEY (best_defense_team_id) REFERENCES vifutbolprod.tournament_teams(id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'season_honor_rolls_champion_team_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.season_honor_rolls
    ADD CONSTRAINT season_honor_rolls_champion_team_id_fkey FOREIGN KEY (champion_team_id) REFERENCES vifutbolprod.tournament_teams(id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'season_honor_rolls_runner_up_team_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.season_honor_rolls
    ADD CONSTRAINT season_honor_rolls_runner_up_team_id_fkey FOREIGN KEY (runner_up_team_id) REFERENCES vifutbolprod.tournament_teams(id);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'season_honor_rolls_top_scorer_player_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.season_honor_rolls
    ADD CONSTRAINT season_honor_rolls_top_scorer_player_id_fkey FOREIGN KEY (top_scorer_player_id) REFERENCES vifutbolprod.players(id) ON DELETE SET NULL;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'season_honor_rolls_tournament_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.season_honor_rolls
    ADD CONSTRAINT season_honor_rolls_tournament_id_fkey FOREIGN KEY (tournament_id) REFERENCES vifutbolprod.tournaments(id) ON DELETE CASCADE;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'sports_venues_organizer_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.sports_venues
    ADD CONSTRAINT sports_venues_organizer_id_fkey FOREIGN KEY (organizer_id) REFERENCES vifutbolprod.user_accounts(id) ON DELETE SET NULL;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'team_join_requests_coach_account_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.team_join_requests
    ADD CONSTRAINT team_join_requests_coach_account_id_fkey FOREIGN KEY (coach_account_id) REFERENCES vifutbolprod.user_accounts(id) ON DELETE CASCADE;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'team_join_requests_player_account_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.team_join_requests
    ADD CONSTRAINT team_join_requests_player_account_id_fkey FOREIGN KEY (player_account_id) REFERENCES vifutbolprod.user_accounts(id) ON DELETE CASCADE;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'team_join_requests_team_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.team_join_requests
    ADD CONSTRAINT team_join_requests_team_id_fkey FOREIGN KEY (team_id) REFERENCES vifutbolprod.teams(id) ON DELETE CASCADE;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'team_join_requests_tournament_team_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.team_join_requests
    ADD CONSTRAINT team_join_requests_tournament_team_id_fkey FOREIGN KEY (tournament_team_id) REFERENCES vifutbolprod.tournament_teams(id) ON DELETE CASCADE;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'teams_coach_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.teams
    ADD CONSTRAINT teams_coach_id_fkey FOREIGN KEY (coach_id) REFERENCES vifutbolprod.user_accounts(id) ON DELETE SET NULL;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'tournament_news_author_user_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.tournament_news
    ADD CONSTRAINT tournament_news_author_user_id_fkey FOREIGN KEY (author_user_id) REFERENCES vifutbolprod.user_accounts(id) ON DELETE SET NULL;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'tournament_news_tournament_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.tournament_news
    ADD CONSTRAINT tournament_news_tournament_id_fkey FOREIGN KEY (tournament_id) REFERENCES vifutbolprod.tournaments(id) ON DELETE CASCADE;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'tournament_teams_team_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.tournament_teams
    ADD CONSTRAINT tournament_teams_team_id_fkey FOREIGN KEY (team_id) REFERENCES vifutbolprod.teams(id) ON DELETE CASCADE;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'tournament_teams_tournament_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.tournament_teams
    ADD CONSTRAINT tournament_teams_tournament_id_fkey FOREIGN KEY (tournament_id) REFERENCES vifutbolprod.tournaments(id) ON DELETE CASCADE;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'tournaments_organizer_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.tournaments
    ADD CONSTRAINT tournaments_organizer_id_fkey FOREIGN KEY (organizer_id) REFERENCES vifutbolprod.user_accounts(id) ON DELETE SET NULL;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'user_accounts_auth_user_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.user_accounts
    ADD CONSTRAINT user_accounts_auth_user_id_fkey FOREIGN KEY (auth_user_id) REFERENCES auth.users(id) ON DELETE SET NULL;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid = c.connamespace WHERE n.nspname = 'vifutbolprod' AND c.conname = 'venue_pitches_venue_id_fkey') THEN
    ALTER TABLE ONLY vifutbolprod.venue_pitches
    ADD CONSTRAINT venue_pitches_venue_id_fkey FOREIGN KEY (venue_id) REFERENCES vifutbolprod.sports_venues(id) ON DELETE CASCADE;
  END IF;
END $$;

CREATE INDEX IF NOT EXISTS idx_convocations_captain_player_id ON vifutbolprod.match_lineup_convocations USING btree (captain_player_id);

CREATE INDEX IF NOT EXISTS idx_convocations_confirmed_captain_player_id ON vifutbolprod.match_lineup_convocations USING btree (confirmed_captain_player_id);

CREATE INDEX IF NOT EXISTS idx_convocations_match_id ON vifutbolprod.match_lineup_convocations USING btree (match_id);

CREATE INDEX IF NOT EXISTS idx_convocations_tournament_id ON vifutbolprod.match_lineup_convocations USING btree (tournament_id);

CREATE INDEX IF NOT EXISTS idx_convocations_tournament_team_id ON vifutbolprod.match_lineup_convocations USING btree (tournament_team_id);

CREATE INDEX IF NOT EXISTS idx_digital_match_reports_away_team_id ON vifutbolprod.digital_match_reports USING btree (away_tournament_team_id);

CREATE INDEX IF NOT EXISTS idx_digital_match_reports_closed_by_user_id ON vifutbolprod.digital_match_reports USING btree (closed_by_user_id);

CREATE INDEX IF NOT EXISTS idx_digital_match_reports_home_team_id ON vifutbolprod.digital_match_reports USING btree (home_tournament_team_id);

CREATE INDEX IF NOT EXISTS idx_digital_match_reports_tournament_id ON vifutbolprod.digital_match_reports USING btree (tournament_id);

CREATE INDEX IF NOT EXISTS idx_fan_favorite_teams_team_id ON vifutbolprod.fan_favorite_teams USING btree (team_id);

CREATE INDEX IF NOT EXISTS idx_fan_favorite_teams_tournament_id ON vifutbolprod.fan_favorite_teams USING btree (tournament_id);

CREATE INDEX IF NOT EXISTS idx_fan_favorite_teams_user_id ON vifutbolprod.fan_favorite_teams USING btree (user_id);

CREATE INDEX IF NOT EXISTS idx_fan_favorites_user_type_created ON vifutbolprod.fan_favorites USING btree (user_account_id, target_type, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_match_events_linked_parent_event_id ON vifutbolprod.match_events USING btree (linked_parent_event_id);

CREATE INDEX IF NOT EXISTS idx_match_events_match_id ON vifutbolprod.match_events USING btree (match_id);

CREATE INDEX IF NOT EXISTS idx_match_events_primary_player_id ON vifutbolprod.match_events USING btree (primary_player_id);

CREATE INDEX IF NOT EXISTS idx_match_events_report_id ON vifutbolprod.match_events USING btree (report_id);

CREATE INDEX IF NOT EXISTS idx_match_events_secondary_player_id ON vifutbolprod.match_events USING btree (secondary_player_id);

CREATE INDEX IF NOT EXISTS idx_match_events_tournament_team_id ON vifutbolprod.match_events USING btree (tournament_team_id);

CREATE INDEX IF NOT EXISTS idx_match_live_alerts_match_id ON vifutbolprod.match_live_alerts USING btree (match_id);

CREATE INDEX IF NOT EXISTS idx_match_live_alerts_recipient_ts ON vifutbolprod.match_live_alerts USING btree (recipient_user_id, alert_timestamp DESC);

CREATE INDEX IF NOT EXISTS idx_match_live_alerts_timestamp ON vifutbolprod.match_live_alerts USING btree (alert_timestamp DESC);

CREATE INDEX IF NOT EXISTS idx_match_live_alerts_tournament_id ON vifutbolprod.match_live_alerts USING btree (tournament_id);

CREATE INDEX IF NOT EXISTS idx_match_referees_is_active ON vifutbolprod.match_referees USING btree (is_active);

CREATE INDEX IF NOT EXISTS idx_match_referees_user_account_id ON vifutbolprod.match_referees USING btree (user_account_id);

CREATE INDEX IF NOT EXISTS idx_matches_away_team_id ON vifutbolprod.matches USING btree (away_tournament_team_id);

CREATE INDEX IF NOT EXISTS idx_matches_home_team_id ON vifutbolprod.matches USING btree (home_tournament_team_id);

CREATE INDEX IF NOT EXISTS idx_matches_pitch_id ON vifutbolprod.matches USING btree (pitch_id);

CREATE INDEX IF NOT EXISTS idx_matches_referee_id ON vifutbolprod.matches USING btree (referee_id);

CREATE INDEX IF NOT EXISTS idx_matches_scheduled_at ON vifutbolprod.matches USING btree (scheduled_at);

CREATE INDEX IF NOT EXISTS idx_matches_status ON vifutbolprod.matches USING btree (status);

CREATE INDEX IF NOT EXISTS idx_matches_tournament_id ON vifutbolprod.matches USING btree (tournament_id);

CREATE INDEX IF NOT EXISTS idx_matches_venue_id ON vifutbolprod.matches USING btree (venue_id);

CREATE INDEX IF NOT EXISTS idx_player_trackings_coach_id ON vifutbolprod.player_internal_trackings USING btree (coach_id);

CREATE INDEX IF NOT EXISTS idx_player_trackings_player_id ON vifutbolprod.player_internal_trackings USING btree (player_id);

CREATE INDEX IF NOT EXISTS idx_player_trackings_tournament_id ON vifutbolprod.player_internal_trackings USING btree (tournament_id);

CREATE INDEX IF NOT EXISTS idx_player_trackings_tournament_team_id ON vifutbolprod.player_internal_trackings USING btree (tournament_team_id);

CREATE INDEX IF NOT EXISTS idx_players_tournament_id ON vifutbolprod.players USING btree (tournament_id);

CREATE INDEX IF NOT EXISTS idx_players_tournament_team_id ON vifutbolprod.players USING btree (tournament_team_id);

CREATE INDEX IF NOT EXISTS idx_players_user_account_id ON vifutbolprod.players USING btree (user_account_id);

CREATE INDEX IF NOT EXISTS idx_rule_audit_entries_recorded_at ON vifutbolprod.rule_audit_entries USING btree (recorded_at);

CREATE INDEX IF NOT EXISTS idx_rule_audit_entries_tournament_id ON vifutbolprod.rule_audit_entries USING btree (tournament_id);

CREATE INDEX IF NOT EXISTS idx_season_honor_rolls_best_defense_team_id ON vifutbolprod.season_honor_rolls USING btree (best_defense_team_id);

CREATE INDEX IF NOT EXISTS idx_season_honor_rolls_champion_team_id ON vifutbolprod.season_honor_rolls USING btree (champion_team_id);

CREATE INDEX IF NOT EXISTS idx_season_honor_rolls_runner_up_team_id ON vifutbolprod.season_honor_rolls USING btree (runner_up_team_id);

CREATE INDEX IF NOT EXISTS idx_season_honor_rolls_top_scorer_player_id ON vifutbolprod.season_honor_rolls USING btree (top_scorer_player_id);

CREATE INDEX IF NOT EXISTS idx_sports_venues_organizer_id ON vifutbolprod.sports_venues USING btree (organizer_id);

CREATE INDEX IF NOT EXISTS idx_sports_venues_status ON vifutbolprod.sports_venues USING btree (status);

CREATE INDEX IF NOT EXISTS idx_team_join_requests_coach ON vifutbolprod.team_join_requests USING btree (coach_account_id);

CREATE INDEX IF NOT EXISTS idx_team_join_requests_player ON vifutbolprod.team_join_requests USING btree (player_account_id, status);

CREATE INDEX IF NOT EXISTS idx_team_join_requests_team ON vifutbolprod.team_join_requests USING btree (team_id, status);

CREATE INDEX IF NOT EXISTS idx_teams_coach_id ON vifutbolprod.teams USING btree (coach_id);

CREATE INDEX IF NOT EXISTS idx_teams_normalized_name ON vifutbolprod.teams USING btree (normalized_name);

CREATE INDEX IF NOT EXISTS idx_tournament_news_author_user_id ON vifutbolprod.tournament_news USING btree (author_user_id);

CREATE INDEX IF NOT EXISTS idx_tournament_news_published_at ON vifutbolprod.tournament_news USING btree (published_at DESC);

CREATE INDEX IF NOT EXISTS idx_tournament_news_tournament_id ON vifutbolprod.tournament_news USING btree (tournament_id);

CREATE INDEX IF NOT EXISTS idx_tournament_teams_eligibility_status ON vifutbolprod.tournament_teams USING btree (eligibility_status);

CREATE INDEX IF NOT EXISTS idx_tournament_teams_team_id ON vifutbolprod.tournament_teams USING btree (team_id);

CREATE INDEX IF NOT EXISTS idx_tournament_teams_tournament_id ON vifutbolprod.tournament_teams USING btree (tournament_id);

CREATE INDEX IF NOT EXISTS idx_tournaments_organizer_id ON vifutbolprod.tournaments USING btree (organizer_id);

CREATE INDEX IF NOT EXISTS idx_tournaments_start_date ON vifutbolprod.tournaments USING btree (start_date);

CREATE INDEX IF NOT EXISTS idx_tournaments_status ON vifutbolprod.tournaments USING btree (status);

CREATE INDEX IF NOT EXISTS idx_user_accounts_active_role ON vifutbolprod.user_accounts USING btree (active_role);

CREATE INDEX IF NOT EXISTS idx_user_accounts_auth_user_id ON vifutbolprod.user_accounts USING btree (auth_user_id);

CREATE INDEX IF NOT EXISTS idx_user_accounts_normalized_doc ON vifutbolprod.user_accounts USING btree (normalized_document_id) WHERE (normalized_document_id IS NOT NULL);

CREATE INDEX IF NOT EXISTS idx_venue_pitches_status ON vifutbolprod.venue_pitches USING btree (status);

CREATE INDEX IF NOT EXISTS idx_venue_pitches_venue_id ON vifutbolprod.venue_pitches USING btree (venue_id);

CREATE UNIQUE INDEX IF NOT EXISTS ux_match_referees_normalized_doc ON vifutbolprod.match_referees USING btree (normalized_document_id) WHERE (normalized_document_id IS NOT NULL);

CREATE UNIQUE INDEX IF NOT EXISTS ux_match_referees_user_account_id ON vifutbolprod.match_referees USING btree (user_account_id) WHERE (user_account_id IS NOT NULL);

CREATE UNIQUE INDEX IF NOT EXISTS ux_players_free_agent_doc ON vifutbolprod.players USING btree (normalized_document_id) WHERE (tournament_id IS NULL);

CREATE UNIQUE INDEX IF NOT EXISTS ux_players_user_account_id ON vifutbolprod.players USING btree (user_account_id) WHERE (user_account_id IS NOT NULL);

CREATE UNIQUE INDEX IF NOT EXISTS ux_team_join_requests_pending_player ON vifutbolprod.team_join_requests USING btree (team_id, player_account_id) WHERE (status = 'pending'::text);

CREATE UNIQUE INDEX IF NOT EXISTS ux_team_join_requests_pending_shirt ON vifutbolprod.team_join_requests USING btree (team_id, shirt_number) WHERE (status = 'pending'::text);

-- Least-privilege grants (protected further by 100% RLS in Step 03)
REVOKE ALL ON ALL TABLES IN SCHEMA vifutbolprod FROM PUBLIC;
GRANT SELECT ON ALL TABLES IN SCHEMA vifutbolprod TO anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA vifutbolprod TO authenticated;
GRANT ALL ON ALL TABLES IN SCHEMA vifutbolprod TO service_role;

ALTER DEFAULT PRIVILEGES IN SCHEMA vifutbolprod REVOKE ALL ON TABLES FROM PUBLIC;
ALTER DEFAULT PRIVILEGES IN SCHEMA vifutbolprod GRANT SELECT ON TABLES TO anon;
ALTER DEFAULT PRIVILEGES IN SCHEMA vifutbolprod GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO authenticated;
ALTER DEFAULT PRIVILEGES IN SCHEMA vifutbolprod GRANT ALL ON TABLES TO service_role;
