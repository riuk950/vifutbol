-- =============================================================================
-- HU 31.1 - Production Provisioning Step 03: 100% RLS (90 Policies) & 3 PROD Buckets
-- Target schema: vifutbolprod | Isolated buckets: *-prod (DEV buckets untouched)
-- Idempotent: safe to run repeatedly
-- =============================================================================

ALTER TABLE vifutbolprod.coach_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE vifutbolprod.digital_match_reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE vifutbolprod.fan_favorite_teams ENABLE ROW LEVEL SECURITY;
ALTER TABLE vifutbolprod.fan_favorites ENABLE ROW LEVEL SECURITY;
ALTER TABLE vifutbolprod.fan_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE vifutbolprod.match_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE vifutbolprod.match_lineup_convocations ENABLE ROW LEVEL SECURITY;
ALTER TABLE vifutbolprod.match_live_alerts ENABLE ROW LEVEL SECURITY;
ALTER TABLE vifutbolprod.match_referees ENABLE ROW LEVEL SECURITY;
ALTER TABLE vifutbolprod.matches ENABLE ROW LEVEL SECURITY;
ALTER TABLE vifutbolprod.organizer_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE vifutbolprod.player_internal_trackings ENABLE ROW LEVEL SECURITY;
ALTER TABLE vifutbolprod.players ENABLE ROW LEVEL SECURITY;
ALTER TABLE vifutbolprod.rule_audit_entries ENABLE ROW LEVEL SECURITY;
ALTER TABLE vifutbolprod.season_honor_rolls ENABLE ROW LEVEL SECURITY;
ALTER TABLE vifutbolprod.sports_venues ENABLE ROW LEVEL SECURITY;
ALTER TABLE vifutbolprod.team_join_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE vifutbolprod.teams ENABLE ROW LEVEL SECURITY;
ALTER TABLE vifutbolprod.tournament_news ENABLE ROW LEVEL SECURITY;
ALTER TABLE vifutbolprod.tournament_teams ENABLE ROW LEVEL SECURITY;
ALTER TABLE vifutbolprod.tournaments ENABLE ROW LEVEL SECURITY;
ALTER TABLE vifutbolprod.user_accounts ENABLE ROW LEVEL SECURITY;
ALTER TABLE vifutbolprod.venue_pitches ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS coach_profiles_owner_insert ON vifutbolprod.coach_profiles;
CREATE POLICY coach_profiles_owner_insert ON vifutbolprod.coach_profiles FOR INSERT TO authenticated WITH CHECK ((user_account_id = ( SELECT auth.uid() AS uid)));

DROP POLICY IF EXISTS coach_profiles_owner_select ON vifutbolprod.coach_profiles;
CREATE POLICY coach_profiles_owner_select ON vifutbolprod.coach_profiles FOR SELECT TO authenticated USING ((user_account_id = ( SELECT auth.uid() AS uid)));

DROP POLICY IF EXISTS coach_profiles_owner_update ON vifutbolprod.coach_profiles;
CREATE POLICY coach_profiles_owner_update ON vifutbolprod.coach_profiles FOR UPDATE TO authenticated USING ((user_account_id = ( SELECT auth.uid() AS uid))) WITH CHECK ((user_account_id = ( SELECT auth.uid() AS uid)));

DROP POLICY IF EXISTS convocations_delete_coach_owner ON vifutbolprod.match_lineup_convocations;
CREATE POLICY convocations_delete_coach_owner ON vifutbolprod.match_lineup_convocations FOR DELETE TO authenticated USING ((( SELECT vifutbolprod.current_user_has_role(ARRAY['coach'::text]) AS current_user_has_role) AND (EXISTS ( SELECT 1
   FROM (vifutbolprod.tournament_teams tt
     JOIN vifutbolprod.teams t ON ((t.id = tt.team_id)))
  WHERE ((tt.id = match_lineup_convocations.tournament_team_id) AND (t.coach_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id)))))));

DROP POLICY IF EXISTS convocations_insert_coach_owner ON vifutbolprod.match_lineup_convocations;
CREATE POLICY convocations_insert_coach_owner ON vifutbolprod.match_lineup_convocations FOR INSERT TO authenticated WITH CHECK ((( SELECT vifutbolprod.current_user_has_role(ARRAY['coach'::text]) AS current_user_has_role) AND (EXISTS ( SELECT 1
   FROM (vifutbolprod.tournament_teams tt
     JOIN vifutbolprod.teams t ON ((t.id = tt.team_id)))
  WHERE ((tt.id = match_lineup_convocations.tournament_team_id) AND (t.coach_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id)))))));

DROP POLICY IF EXISTS convocations_select_coach_or_confirmed_official ON vifutbolprod.match_lineup_convocations;
CREATE POLICY convocations_select_coach_or_confirmed_official ON vifutbolprod.match_lineup_convocations FOR SELECT TO authenticated USING (((( SELECT vifutbolprod.current_user_has_role(ARRAY['coach'::text]) AS current_user_has_role) AND (EXISTS ( SELECT 1
   FROM (vifutbolprod.tournament_teams tt
     JOIN vifutbolprod.teams t ON ((t.id = tt.team_id)))
  WHERE ((tt.id = match_lineup_convocations.tournament_team_id) AND (t.coach_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id)))))) OR ((status = 'confirmed'::text) AND ( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text, 'referee'::text]) AS current_user_has_role))));

DROP POLICY IF EXISTS convocations_update_coach_owner ON vifutbolprod.match_lineup_convocations;
CREATE POLICY convocations_update_coach_owner ON vifutbolprod.match_lineup_convocations FOR UPDATE TO authenticated USING ((( SELECT vifutbolprod.current_user_has_role(ARRAY['coach'::text]) AS current_user_has_role) AND (EXISTS ( SELECT 1
   FROM (vifutbolprod.tournament_teams tt
     JOIN vifutbolprod.teams t ON ((t.id = tt.team_id)))
  WHERE ((tt.id = match_lineup_convocations.tournament_team_id) AND (t.coach_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id))))))) WITH CHECK ((( SELECT vifutbolprod.current_user_has_role(ARRAY['coach'::text]) AS current_user_has_role) AND (EXISTS ( SELECT 1
   FROM (vifutbolprod.tournament_teams tt
     JOIN vifutbolprod.teams t ON ((t.id = tt.team_id)))
  WHERE ((tt.id = match_lineup_convocations.tournament_team_id) AND (t.coach_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id)))))));

DROP POLICY IF EXISTS digital_match_reports_delete_referee_only ON vifutbolprod.digital_match_reports;
CREATE POLICY digital_match_reports_delete_referee_only ON vifutbolprod.digital_match_reports FOR DELETE TO authenticated USING (( SELECT vifutbolprod.is_assigned_referee_for_match(digital_match_reports.match_id) AS is_assigned_referee_for_match));

DROP POLICY IF EXISTS digital_match_reports_insert_referee_only ON vifutbolprod.digital_match_reports;
CREATE POLICY digital_match_reports_insert_referee_only ON vifutbolprod.digital_match_reports FOR INSERT TO authenticated WITH CHECK (( SELECT vifutbolprod.is_assigned_referee_for_match(digital_match_reports.match_id) AS is_assigned_referee_for_match));

DROP POLICY IF EXISTS digital_match_reports_select_public ON vifutbolprod.digital_match_reports;
CREATE POLICY digital_match_reports_select_public ON vifutbolprod.digital_match_reports FOR SELECT TO authenticated, anon USING (true);

DROP POLICY IF EXISTS digital_match_reports_update_referee_only ON vifutbolprod.digital_match_reports;
CREATE POLICY digital_match_reports_update_referee_only ON vifutbolprod.digital_match_reports FOR UPDATE TO authenticated USING (( SELECT vifutbolprod.is_assigned_referee_for_match(digital_match_reports.match_id) AS is_assigned_referee_for_match)) WITH CHECK (( SELECT vifutbolprod.is_assigned_referee_for_match(digital_match_reports.match_id) AS is_assigned_referee_for_match));

DROP POLICY IF EXISTS fan_favorite_teams_delete_owner ON vifutbolprod.fan_favorite_teams;
CREATE POLICY fan_favorite_teams_delete_owner ON vifutbolprod.fan_favorite_teams FOR DELETE TO authenticated USING ((user_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id)));

DROP POLICY IF EXISTS fan_favorite_teams_insert_owner ON vifutbolprod.fan_favorite_teams;
CREATE POLICY fan_favorite_teams_insert_owner ON vifutbolprod.fan_favorite_teams FOR INSERT TO authenticated WITH CHECK ((user_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id)));

DROP POLICY IF EXISTS fan_favorite_teams_select_owner ON vifutbolprod.fan_favorite_teams;
CREATE POLICY fan_favorite_teams_select_owner ON vifutbolprod.fan_favorite_teams FOR SELECT TO authenticated USING ((user_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id)));

DROP POLICY IF EXISTS fan_favorite_teams_update_owner ON vifutbolprod.fan_favorite_teams;
CREATE POLICY fan_favorite_teams_update_owner ON vifutbolprod.fan_favorite_teams FOR UPDATE TO authenticated USING ((user_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id))) WITH CHECK ((user_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id)));

DROP POLICY IF EXISTS fan_favorites_delete_owner_fan ON vifutbolprod.fan_favorites;
CREATE POLICY fan_favorites_delete_owner_fan ON vifutbolprod.fan_favorites FOR DELETE TO authenticated USING (((user_account_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id)) AND ( SELECT vifutbolprod.current_user_has_role(ARRAY['fan'::text]) AS current_user_has_role)));

DROP POLICY IF EXISTS fan_favorites_insert_owner_fan ON vifutbolprod.fan_favorites;
CREATE POLICY fan_favorites_insert_owner_fan ON vifutbolprod.fan_favorites FOR INSERT TO authenticated WITH CHECK (((user_account_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id)) AND ( SELECT vifutbolprod.current_user_has_role(ARRAY['fan'::text]) AS current_user_has_role)));

DROP POLICY IF EXISTS fan_favorites_select_owner_fan ON vifutbolprod.fan_favorites;
CREATE POLICY fan_favorites_select_owner_fan ON vifutbolprod.fan_favorites FOR SELECT TO authenticated USING (((user_account_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id)) AND ( SELECT vifutbolprod.current_user_has_role(ARRAY['fan'::text]) AS current_user_has_role)));

DROP POLICY IF EXISTS fan_favorites_update_owner_fan ON vifutbolprod.fan_favorites;
CREATE POLICY fan_favorites_update_owner_fan ON vifutbolprod.fan_favorites FOR UPDATE TO authenticated USING (((user_account_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id)) AND ( SELECT vifutbolprod.current_user_has_role(ARRAY['fan'::text]) AS current_user_has_role))) WITH CHECK (((user_account_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id)) AND ( SELECT vifutbolprod.current_user_has_role(ARRAY['fan'::text]) AS current_user_has_role)));

DROP POLICY IF EXISTS fan_profiles_owner_insert ON vifutbolprod.fan_profiles;
CREATE POLICY fan_profiles_owner_insert ON vifutbolprod.fan_profiles FOR INSERT TO authenticated WITH CHECK ((user_account_id = ( SELECT auth.uid() AS uid)));

DROP POLICY IF EXISTS fan_profiles_owner_select ON vifutbolprod.fan_profiles;
CREATE POLICY fan_profiles_owner_select ON vifutbolprod.fan_profiles FOR SELECT TO authenticated USING ((user_account_id = ( SELECT auth.uid() AS uid)));

DROP POLICY IF EXISTS fan_profiles_owner_update ON vifutbolprod.fan_profiles;
CREATE POLICY fan_profiles_owner_update ON vifutbolprod.fan_profiles FOR UPDATE TO authenticated USING ((user_account_id = ( SELECT auth.uid() AS uid))) WITH CHECK ((user_account_id = ( SELECT auth.uid() AS uid)));

DROP POLICY IF EXISTS match_events_delete_referee_only ON vifutbolprod.match_events;
CREATE POLICY match_events_delete_referee_only ON vifutbolprod.match_events FOR DELETE TO authenticated USING (( SELECT vifutbolprod.is_assigned_referee_for_match(match_events.match_id) AS is_assigned_referee_for_match));

DROP POLICY IF EXISTS match_events_insert_referee_only ON vifutbolprod.match_events;
CREATE POLICY match_events_insert_referee_only ON vifutbolprod.match_events FOR INSERT TO authenticated WITH CHECK (( SELECT vifutbolprod.is_assigned_referee_for_match(match_events.match_id) AS is_assigned_referee_for_match));

DROP POLICY IF EXISTS match_events_select_public ON vifutbolprod.match_events;
CREATE POLICY match_events_select_public ON vifutbolprod.match_events FOR SELECT TO authenticated, anon USING (true);

DROP POLICY IF EXISTS match_events_update_referee_only ON vifutbolprod.match_events;
CREATE POLICY match_events_update_referee_only ON vifutbolprod.match_events FOR UPDATE TO authenticated USING (( SELECT vifutbolprod.is_assigned_referee_for_match(match_events.match_id) AS is_assigned_referee_for_match)) WITH CHECK (( SELECT vifutbolprod.is_assigned_referee_for_match(match_events.match_id) AS is_assigned_referee_for_match));

DROP POLICY IF EXISTS match_live_alerts_delete_referee_or_organizer ON vifutbolprod.match_live_alerts;
CREATE POLICY match_live_alerts_delete_referee_or_organizer ON vifutbolprod.match_live_alerts FOR DELETE TO authenticated USING (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text, 'referee'::text]) AS current_user_has_role));

DROP POLICY IF EXISTS match_live_alerts_insert_referee_or_organizer ON vifutbolprod.match_live_alerts;
CREATE POLICY match_live_alerts_insert_referee_or_organizer ON vifutbolprod.match_live_alerts FOR INSERT TO authenticated WITH CHECK (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text, 'referee'::text]) AS current_user_has_role));

DROP POLICY IF EXISTS match_live_alerts_select_public ON vifutbolprod.match_live_alerts;
CREATE POLICY match_live_alerts_select_public ON vifutbolprod.match_live_alerts FOR SELECT TO authenticated, anon USING (true);

DROP POLICY IF EXISTS match_live_alerts_select_recipient_or_global ON vifutbolprod.match_live_alerts;
CREATE POLICY match_live_alerts_select_recipient_or_global ON vifutbolprod.match_live_alerts FOR SELECT TO authenticated USING (((recipient_user_id IS NULL) OR (recipient_user_id IN ( SELECT user_accounts.id
   FROM vifutbolprod.user_accounts
  WHERE (user_accounts.auth_user_id = auth.uid())))));

DROP POLICY IF EXISTS match_live_alerts_update_recipient_or_global ON vifutbolprod.match_live_alerts;
CREATE POLICY match_live_alerts_update_recipient_or_global ON vifutbolprod.match_live_alerts FOR UPDATE TO authenticated USING (((recipient_user_id IS NULL) OR (recipient_user_id IN ( SELECT user_accounts.id
   FROM vifutbolprod.user_accounts
  WHERE (user_accounts.auth_user_id = auth.uid()))))) WITH CHECK (((recipient_user_id IS NULL) OR (recipient_user_id IN ( SELECT user_accounts.id
   FROM vifutbolprod.user_accounts
  WHERE (user_accounts.auth_user_id = auth.uid())))));

DROP POLICY IF EXISTS match_live_alerts_update_referee_or_organizer ON vifutbolprod.match_live_alerts;
CREATE POLICY match_live_alerts_update_referee_or_organizer ON vifutbolprod.match_live_alerts FOR UPDATE TO authenticated USING (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text, 'referee'::text]) AS current_user_has_role)) WITH CHECK (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text, 'referee'::text]) AS current_user_has_role));

DROP POLICY IF EXISTS match_referees_delete_organizer ON vifutbolprod.match_referees;
CREATE POLICY match_referees_delete_organizer ON vifutbolprod.match_referees FOR DELETE TO authenticated USING (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role));

DROP POLICY IF EXISTS match_referees_insert_organizer ON vifutbolprod.match_referees;
CREATE POLICY match_referees_insert_organizer ON vifutbolprod.match_referees FOR INSERT TO authenticated WITH CHECK (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role));

DROP POLICY IF EXISTS match_referees_select_public ON vifutbolprod.match_referees;
CREATE POLICY match_referees_select_public ON vifutbolprod.match_referees FOR SELECT TO authenticated, anon USING (true);

DROP POLICY IF EXISTS match_referees_update_organizer ON vifutbolprod.match_referees;
CREATE POLICY match_referees_update_organizer ON vifutbolprod.match_referees FOR UPDATE TO authenticated USING (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role)) WITH CHECK (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role));

DROP POLICY IF EXISTS matches_delete_organizer ON vifutbolprod.matches;
CREATE POLICY matches_delete_organizer ON vifutbolprod.matches FOR DELETE TO authenticated USING (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role));

DROP POLICY IF EXISTS matches_insert_organizer_or_referee ON vifutbolprod.matches;
CREATE POLICY matches_insert_organizer_or_referee ON vifutbolprod.matches FOR INSERT TO authenticated WITH CHECK (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text, 'referee'::text]) AS current_user_has_role));

DROP POLICY IF EXISTS matches_select_public ON vifutbolprod.matches;
CREATE POLICY matches_select_public ON vifutbolprod.matches FOR SELECT TO authenticated, anon USING (true);

DROP POLICY IF EXISTS matches_update_organizer_or_referee ON vifutbolprod.matches;
CREATE POLICY matches_update_organizer_or_referee ON vifutbolprod.matches FOR UPDATE TO authenticated USING (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text, 'referee'::text]) AS current_user_has_role)) WITH CHECK (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text, 'referee'::text]) AS current_user_has_role));

DROP POLICY IF EXISTS organizer_profiles_owner_insert ON vifutbolprod.organizer_profiles;
CREATE POLICY organizer_profiles_owner_insert ON vifutbolprod.organizer_profiles FOR INSERT TO authenticated WITH CHECK ((user_account_id = ( SELECT auth.uid() AS uid)));

DROP POLICY IF EXISTS organizer_profiles_owner_select ON vifutbolprod.organizer_profiles;
CREATE POLICY organizer_profiles_owner_select ON vifutbolprod.organizer_profiles FOR SELECT TO authenticated USING ((user_account_id = ( SELECT auth.uid() AS uid)));

DROP POLICY IF EXISTS organizer_profiles_owner_update ON vifutbolprod.organizer_profiles;
CREATE POLICY organizer_profiles_owner_update ON vifutbolprod.organizer_profiles FOR UPDATE TO authenticated USING ((user_account_id = ( SELECT auth.uid() AS uid))) WITH CHECK ((user_account_id = ( SELECT auth.uid() AS uid)));

DROP POLICY IF EXISTS player_trackings_delete_coach_or_organizer ON vifutbolprod.player_internal_trackings;
CREATE POLICY player_trackings_delete_coach_or_organizer ON vifutbolprod.player_internal_trackings FOR DELETE TO authenticated USING ((( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role) OR (( SELECT vifutbolprod.current_user_has_role(ARRAY['coach'::text]) AS current_user_has_role) AND (EXISTS ( SELECT 1
   FROM (vifutbolprod.tournament_teams tt
     JOIN vifutbolprod.teams t ON ((t.id = tt.team_id)))
  WHERE ((tt.id = player_internal_trackings.tournament_team_id) AND (t.coach_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id))))))));

DROP POLICY IF EXISTS player_trackings_insert_coach_or_organizer ON vifutbolprod.player_internal_trackings;
CREATE POLICY player_trackings_insert_coach_or_organizer ON vifutbolprod.player_internal_trackings FOR INSERT TO authenticated WITH CHECK ((( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role) OR (( SELECT vifutbolprod.current_user_has_role(ARRAY['coach'::text]) AS current_user_has_role) AND (EXISTS ( SELECT 1
   FROM (vifutbolprod.tournament_teams tt
     JOIN vifutbolprod.teams t ON ((t.id = tt.team_id)))
  WHERE ((tt.id = player_internal_trackings.tournament_team_id) AND (t.coach_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id))))))));

DROP POLICY IF EXISTS player_trackings_select_coach_player_or_organizer ON vifutbolprod.player_internal_trackings;
CREATE POLICY player_trackings_select_coach_player_or_organizer ON vifutbolprod.player_internal_trackings FOR SELECT TO authenticated USING ((( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role) OR (( SELECT vifutbolprod.current_user_has_role(ARRAY['coach'::text]) AS current_user_has_role) AND (EXISTS ( SELECT 1
   FROM (vifutbolprod.tournament_teams tt
     JOIN vifutbolprod.teams t ON ((t.id = tt.team_id)))
  WHERE ((tt.id = player_internal_trackings.tournament_team_id) AND (t.coach_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id)))))) OR (EXISTS ( SELECT 1
   FROM vifutbolprod.players p
  WHERE ((p.id = player_internal_trackings.player_id) AND (p.user_account_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id)))))));

DROP POLICY IF EXISTS player_trackings_update_coach_or_organizer ON vifutbolprod.player_internal_trackings;
CREATE POLICY player_trackings_update_coach_or_organizer ON vifutbolprod.player_internal_trackings FOR UPDATE TO authenticated USING ((( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role) OR (( SELECT vifutbolprod.current_user_has_role(ARRAY['coach'::text]) AS current_user_has_role) AND (EXISTS ( SELECT 1
   FROM (vifutbolprod.tournament_teams tt
     JOIN vifutbolprod.teams t ON ((t.id = tt.team_id)))
  WHERE ((tt.id = player_internal_trackings.tournament_team_id) AND (t.coach_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id)))))))) WITH CHECK ((( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role) OR (( SELECT vifutbolprod.current_user_has_role(ARRAY['coach'::text]) AS current_user_has_role) AND (EXISTS ( SELECT 1
   FROM (vifutbolprod.tournament_teams tt
     JOIN vifutbolprod.teams t ON ((t.id = tt.team_id)))
  WHERE ((tt.id = player_internal_trackings.tournament_team_id) AND (t.coach_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id))))))));

DROP POLICY IF EXISTS players_delete_coach_or_organizer ON vifutbolprod.players;
CREATE POLICY players_delete_coach_or_organizer ON vifutbolprod.players FOR DELETE TO authenticated USING ((( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role) OR (( SELECT vifutbolprod.current_user_has_role(ARRAY['coach'::text]) AS current_user_has_role) AND (EXISTS ( SELECT 1
   FROM (vifutbolprod.tournament_teams tt
     JOIN vifutbolprod.teams t ON ((t.id = tt.team_id)))
  WHERE ((tt.id = players.tournament_team_id) AND (t.coach_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id))))))));

DROP POLICY IF EXISTS players_insert_coach_or_organizer ON vifutbolprod.players;
CREATE POLICY players_insert_coach_or_organizer ON vifutbolprod.players FOR INSERT TO authenticated WITH CHECK ((( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role) OR (( SELECT vifutbolprod.current_user_has_role(ARRAY['coach'::text]) AS current_user_has_role) AND (EXISTS ( SELECT 1
   FROM (vifutbolprod.tournament_teams tt
     JOIN vifutbolprod.teams t ON ((t.id = tt.team_id)))
  WHERE ((tt.id = players.tournament_team_id) AND (t.coach_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id))))))));

DROP POLICY IF EXISTS players_select_public ON vifutbolprod.players;
CREATE POLICY players_select_public ON vifutbolprod.players FOR SELECT TO authenticated, anon USING (true);

DROP POLICY IF EXISTS players_update_coach_or_organizer ON vifutbolprod.players;
CREATE POLICY players_update_coach_or_organizer ON vifutbolprod.players FOR UPDATE TO authenticated USING ((( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role) OR (( SELECT vifutbolprod.current_user_has_role(ARRAY['coach'::text]) AS current_user_has_role) AND (EXISTS ( SELECT 1
   FROM (vifutbolprod.tournament_teams tt
     JOIN vifutbolprod.teams t ON ((t.id = tt.team_id)))
  WHERE ((tt.id = players.tournament_team_id) AND (t.coach_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id)))))))) WITH CHECK ((( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role) OR (( SELECT vifutbolprod.current_user_has_role(ARRAY['coach'::text]) AS current_user_has_role) AND (EXISTS ( SELECT 1
   FROM (vifutbolprod.tournament_teams tt
     JOIN vifutbolprod.teams t ON ((t.id = tt.team_id)))
  WHERE ((tt.id = players.tournament_team_id) AND (t.coach_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id))))))));

DROP POLICY IF EXISTS rule_audit_entries_delete_organizer ON vifutbolprod.rule_audit_entries;
CREATE POLICY rule_audit_entries_delete_organizer ON vifutbolprod.rule_audit_entries FOR DELETE TO authenticated USING (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role));

DROP POLICY IF EXISTS rule_audit_entries_insert_organizer ON vifutbolprod.rule_audit_entries;
CREATE POLICY rule_audit_entries_insert_organizer ON vifutbolprod.rule_audit_entries FOR INSERT TO authenticated WITH CHECK (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role));

DROP POLICY IF EXISTS rule_audit_entries_select_public ON vifutbolprod.rule_audit_entries;
CREATE POLICY rule_audit_entries_select_public ON vifutbolprod.rule_audit_entries FOR SELECT TO authenticated, anon USING (true);

DROP POLICY IF EXISTS rule_audit_entries_update_organizer ON vifutbolprod.rule_audit_entries;
CREATE POLICY rule_audit_entries_update_organizer ON vifutbolprod.rule_audit_entries FOR UPDATE TO authenticated USING (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role)) WITH CHECK (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role));

DROP POLICY IF EXISTS season_honor_rolls_delete_organizer ON vifutbolprod.season_honor_rolls;
CREATE POLICY season_honor_rolls_delete_organizer ON vifutbolprod.season_honor_rolls FOR DELETE TO authenticated USING (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role));

DROP POLICY IF EXISTS season_honor_rolls_insert_organizer ON vifutbolprod.season_honor_rolls;
CREATE POLICY season_honor_rolls_insert_organizer ON vifutbolprod.season_honor_rolls FOR INSERT TO authenticated WITH CHECK (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role));

DROP POLICY IF EXISTS season_honor_rolls_select_public ON vifutbolprod.season_honor_rolls;
CREATE POLICY season_honor_rolls_select_public ON vifutbolprod.season_honor_rolls FOR SELECT TO authenticated, anon USING (true);

DROP POLICY IF EXISTS season_honor_rolls_update_organizer ON vifutbolprod.season_honor_rolls;
CREATE POLICY season_honor_rolls_update_organizer ON vifutbolprod.season_honor_rolls FOR UPDATE TO authenticated USING (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role)) WITH CHECK (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role));

DROP POLICY IF EXISTS sports_venues_delete_organizer ON vifutbolprod.sports_venues;
CREATE POLICY sports_venues_delete_organizer ON vifutbolprod.sports_venues FOR DELETE TO authenticated USING (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role));

DROP POLICY IF EXISTS sports_venues_insert_organizer ON vifutbolprod.sports_venues;
CREATE POLICY sports_venues_insert_organizer ON vifutbolprod.sports_venues FOR INSERT TO authenticated WITH CHECK (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role));

DROP POLICY IF EXISTS sports_venues_select_public ON vifutbolprod.sports_venues;
CREATE POLICY sports_venues_select_public ON vifutbolprod.sports_venues FOR SELECT TO authenticated, anon USING (true);

DROP POLICY IF EXISTS sports_venues_update_organizer ON vifutbolprod.sports_venues;
CREATE POLICY sports_venues_update_organizer ON vifutbolprod.sports_venues FOR UPDATE TO authenticated USING (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role)) WITH CHECK (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role));

DROP POLICY IF EXISTS team_join_requests_insert ON vifutbolprod.team_join_requests;
CREATE POLICY team_join_requests_insert ON vifutbolprod.team_join_requests FOR INSERT TO authenticated WITH CHECK (((coach_account_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id)) AND ( SELECT vifutbolprod.current_user_has_role(ARRAY['coach'::text]) AS current_user_has_role) AND (EXISTS ( SELECT 1
   FROM vifutbolprod.teams t
  WHERE ((t.id = team_join_requests.team_id) AND (t.coach_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id)))))));

DROP POLICY IF EXISTS team_join_requests_select ON vifutbolprod.team_join_requests;
CREATE POLICY team_join_requests_select ON vifutbolprod.team_join_requests FOR SELECT TO authenticated USING (((coach_account_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id)) OR (player_account_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id)) OR ( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role)));

DROP POLICY IF EXISTS team_join_requests_update ON vifutbolprod.team_join_requests;
CREATE POLICY team_join_requests_update ON vifutbolprod.team_join_requests FOR UPDATE TO authenticated USING (((coach_account_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id)) OR (player_account_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id)) OR ( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role))) WITH CHECK (((coach_account_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id)) OR (player_account_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id)) OR ( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role)));

DROP POLICY IF EXISTS teams_delete_coach_or_organizer ON vifutbolprod.teams;
CREATE POLICY teams_delete_coach_or_organizer ON vifutbolprod.teams FOR DELETE TO authenticated USING ((( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role) OR (( SELECT vifutbolprod.current_user_has_role(ARRAY['coach'::text]) AS current_user_has_role) AND (coach_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id)))));

DROP POLICY IF EXISTS teams_insert_coach_or_organizer ON vifutbolprod.teams;
CREATE POLICY teams_insert_coach_or_organizer ON vifutbolprod.teams FOR INSERT TO authenticated WITH CHECK ((( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role) OR (( SELECT vifutbolprod.current_user_has_role(ARRAY['coach'::text]) AS current_user_has_role) AND ((coach_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id)) OR (coach_id IS NULL)))));

DROP POLICY IF EXISTS teams_select_public ON vifutbolprod.teams;
CREATE POLICY teams_select_public ON vifutbolprod.teams FOR SELECT TO authenticated, anon USING (true);

DROP POLICY IF EXISTS teams_update_coach_or_organizer ON vifutbolprod.teams;
CREATE POLICY teams_update_coach_or_organizer ON vifutbolprod.teams FOR UPDATE TO authenticated USING ((( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role) OR (( SELECT vifutbolprod.current_user_has_role(ARRAY['coach'::text]) AS current_user_has_role) AND (coach_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id))))) WITH CHECK ((( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role) OR (( SELECT vifutbolprod.current_user_has_role(ARRAY['coach'::text]) AS current_user_has_role) AND (coach_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id)))));

DROP POLICY IF EXISTS tournament_news_delete_organizer ON vifutbolprod.tournament_news;
CREATE POLICY tournament_news_delete_organizer ON vifutbolprod.tournament_news FOR DELETE TO authenticated USING (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role));

DROP POLICY IF EXISTS tournament_news_insert_organizer ON vifutbolprod.tournament_news;
CREATE POLICY tournament_news_insert_organizer ON vifutbolprod.tournament_news FOR INSERT TO authenticated WITH CHECK (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role));

DROP POLICY IF EXISTS tournament_news_select_public ON vifutbolprod.tournament_news;
CREATE POLICY tournament_news_select_public ON vifutbolprod.tournament_news FOR SELECT TO authenticated, anon USING (true);

DROP POLICY IF EXISTS tournament_news_update_organizer ON vifutbolprod.tournament_news;
CREATE POLICY tournament_news_update_organizer ON vifutbolprod.tournament_news FOR UPDATE TO authenticated USING (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role)) WITH CHECK (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role));

DROP POLICY IF EXISTS tournament_teams_delete_organizer_or_coach ON vifutbolprod.tournament_teams;
CREATE POLICY tournament_teams_delete_organizer_or_coach ON vifutbolprod.tournament_teams FOR DELETE TO authenticated USING ((( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role) OR (( SELECT vifutbolprod.current_user_has_role(ARRAY['coach'::text]) AS current_user_has_role) AND (EXISTS ( SELECT 1
   FROM vifutbolprod.teams t
  WHERE ((t.id = tournament_teams.team_id) AND (t.coach_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id))))) AND (EXISTS ( SELECT 1
   FROM vifutbolprod.tournaments tr
  WHERE ((tr.id = tournament_teams.tournament_id) AND (tr.status = 'openRegistration'::text)))))));

DROP POLICY IF EXISTS tournament_teams_insert_organizer_or_coach ON vifutbolprod.tournament_teams;
CREATE POLICY tournament_teams_insert_organizer_or_coach ON vifutbolprod.tournament_teams FOR INSERT TO authenticated WITH CHECK ((( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role) OR (( SELECT vifutbolprod.current_user_has_role(ARRAY['coach'::text]) AS current_user_has_role) AND (EXISTS ( SELECT 1
   FROM vifutbolprod.teams t
  WHERE ((t.id = tournament_teams.team_id) AND (t.coach_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id))))) AND (EXISTS ( SELECT 1
   FROM vifutbolprod.tournaments tr
  WHERE ((tr.id = tournament_teams.tournament_id) AND (tr.status = 'openRegistration'::text)))))));

DROP POLICY IF EXISTS tournament_teams_select_public ON vifutbolprod.tournament_teams;
CREATE POLICY tournament_teams_select_public ON vifutbolprod.tournament_teams FOR SELECT TO authenticated, anon USING (true);

DROP POLICY IF EXISTS tournament_teams_update_organizer_or_coach ON vifutbolprod.tournament_teams;
CREATE POLICY tournament_teams_update_organizer_or_coach ON vifutbolprod.tournament_teams FOR UPDATE TO authenticated USING ((( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role) OR (( SELECT vifutbolprod.current_user_has_role(ARRAY['coach'::text]) AS current_user_has_role) AND (EXISTS ( SELECT 1
   FROM vifutbolprod.teams t
  WHERE ((t.id = tournament_teams.team_id) AND (t.coach_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id))))) AND (EXISTS ( SELECT 1
   FROM vifutbolprod.tournaments tr
  WHERE ((tr.id = tournament_teams.tournament_id) AND (tr.status = 'openRegistration'::text))))))) WITH CHECK ((( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role) OR (( SELECT vifutbolprod.current_user_has_role(ARRAY['coach'::text]) AS current_user_has_role) AND (EXISTS ( SELECT 1
   FROM vifutbolprod.teams t
  WHERE ((t.id = tournament_teams.team_id) AND (t.coach_id = ( SELECT vifutbolprod.current_user_account_id() AS current_user_account_id))))) AND (EXISTS ( SELECT 1
   FROM vifutbolprod.tournaments tr
  WHERE ((tr.id = tournament_teams.tournament_id) AND (tr.status = 'openRegistration'::text)))))));

DROP POLICY IF EXISTS tournaments_delete_organizer ON vifutbolprod.tournaments;
CREATE POLICY tournaments_delete_organizer ON vifutbolprod.tournaments FOR DELETE TO authenticated USING (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role));

DROP POLICY IF EXISTS tournaments_insert_organizer ON vifutbolprod.tournaments;
CREATE POLICY tournaments_insert_organizer ON vifutbolprod.tournaments FOR INSERT TO authenticated WITH CHECK (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role));

DROP POLICY IF EXISTS tournaments_select_public ON vifutbolprod.tournaments;
CREATE POLICY tournaments_select_public ON vifutbolprod.tournaments FOR SELECT TO authenticated, anon USING (true);

DROP POLICY IF EXISTS tournaments_update_organizer ON vifutbolprod.tournaments;
CREATE POLICY tournaments_update_organizer ON vifutbolprod.tournaments FOR UPDATE TO authenticated USING (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role)) WITH CHECK (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role));

DROP POLICY IF EXISTS user_accounts_delete_organizer_only ON vifutbolprod.user_accounts;
CREATE POLICY user_accounts_delete_organizer_only ON vifutbolprod.user_accounts FOR DELETE TO authenticated USING (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role));

DROP POLICY IF EXISTS user_accounts_insert_own_or_organizer ON vifutbolprod.user_accounts;
CREATE POLICY user_accounts_insert_own_or_organizer ON vifutbolprod.user_accounts FOR INSERT TO authenticated WITH CHECK (((auth_user_id = ( SELECT auth.uid() AS uid)) OR ( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role)));

DROP POLICY IF EXISTS user_accounts_select_own_or_organizer ON vifutbolprod.user_accounts;
CREATE POLICY user_accounts_select_own_or_organizer ON vifutbolprod.user_accounts FOR SELECT TO authenticated USING (((auth_user_id = ( SELECT auth.uid() AS uid)) OR ( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role)));

DROP POLICY IF EXISTS user_accounts_update_own_or_organizer ON vifutbolprod.user_accounts;
CREATE POLICY user_accounts_update_own_or_organizer ON vifutbolprod.user_accounts FOR UPDATE TO authenticated USING (((auth_user_id = ( SELECT auth.uid() AS uid)) OR ( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role))) WITH CHECK (((auth_user_id = ( SELECT auth.uid() AS uid)) OR ( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role)));

DROP POLICY IF EXISTS venue_pitches_delete_organizer ON vifutbolprod.venue_pitches;
CREATE POLICY venue_pitches_delete_organizer ON vifutbolprod.venue_pitches FOR DELETE TO authenticated USING (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role));

DROP POLICY IF EXISTS venue_pitches_insert_organizer ON vifutbolprod.venue_pitches;
CREATE POLICY venue_pitches_insert_organizer ON vifutbolprod.venue_pitches FOR INSERT TO authenticated WITH CHECK (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role));

DROP POLICY IF EXISTS venue_pitches_select_public ON vifutbolprod.venue_pitches;
CREATE POLICY venue_pitches_select_public ON vifutbolprod.venue_pitches FOR SELECT TO authenticated, anon USING (true);

DROP POLICY IF EXISTS venue_pitches_update_organizer ON vifutbolprod.venue_pitches;
CREATE POLICY venue_pitches_update_organizer ON vifutbolprod.venue_pitches FOR UPDATE TO authenticated USING (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role)) WITH CHECK (( SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text]) AS current_user_has_role));

-- =============================================================================
-- Dedicated Production Storage Buckets (DEV buckets remain untouched)
-- =============================================================================
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'player-avatars-prod',
  'player-avatars-prod',
  true,
  5242880,
  ARRAY['image/jpeg', 'image/png', 'image/webp']
)
ON CONFLICT (id) DO UPDATE SET
  public = EXCLUDED.public,
  file_size_limit = EXCLUDED.file_size_limit,
  allowed_mime_types = EXCLUDED.allowed_mime_types;

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'player-documents-prod',
  'player-documents-prod',
  false,
  5242880,
  ARRAY['image/jpeg', 'image/png', 'image/webp', 'application/pdf']
)
ON CONFLICT (id) DO UPDATE SET
  public = EXCLUDED.public,
  file_size_limit = EXCLUDED.file_size_limit,
  allowed_mime_types = EXCLUDED.allowed_mime_types;

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'team-crests-prod',
  'team-crests-prod',
  true,
  5242880,
  ARRAY['image/jpeg', 'image/png', 'image/webp']
)
ON CONFLICT (id) DO UPDATE SET
  public = EXCLUDED.public,
  file_size_limit = EXCLUDED.file_size_limit,
  allowed_mime_types = EXCLUDED.allowed_mime_types;

-- Storage RLS policies: player-avatars-prod
DROP POLICY IF EXISTS player_avatars_prod_public_select ON storage.objects;
CREATE POLICY player_avatars_prod_public_select ON storage.objects
  FOR SELECT TO public
  USING (bucket_id = 'player-avatars-prod'::text);

DROP POLICY IF EXISTS player_avatars_prod_owner_insert ON storage.objects;
CREATE POLICY player_avatars_prod_owner_insert ON storage.objects
  FOR INSERT TO authenticated
  WITH CHECK (bucket_id = 'player-avatars-prod'::text AND (storage.foldername(name))[1] = (SELECT auth.uid())::text);

DROP POLICY IF EXISTS player_avatars_prod_owner_update ON storage.objects;
CREATE POLICY player_avatars_prod_owner_update ON storage.objects
  FOR UPDATE TO authenticated
  USING (bucket_id = 'player-avatars-prod'::text AND (storage.foldername(name))[1] = (SELECT auth.uid())::text)
  WITH CHECK (bucket_id = 'player-avatars-prod'::text AND (storage.foldername(name))[1] = (SELECT auth.uid())::text);

DROP POLICY IF EXISTS player_avatars_prod_owner_delete ON storage.objects;
CREATE POLICY player_avatars_prod_owner_delete ON storage.objects
  FOR DELETE TO authenticated
  USING (bucket_id = 'player-avatars-prod'::text AND (storage.foldername(name))[1] = (SELECT auth.uid())::text);

-- Storage RLS policies: player-documents-prod (strict private access)
DROP POLICY IF EXISTS player_documents_prod_owner_select ON storage.objects;
CREATE POLICY player_documents_prod_owner_select ON storage.objects
  FOR SELECT TO authenticated
  USING (bucket_id = 'player-documents-prod'::text AND (storage.foldername(name))[1] = (SELECT auth.uid())::text);

DROP POLICY IF EXISTS player_documents_prod_organizer_coach_select ON storage.objects;
CREATE POLICY player_documents_prod_organizer_coach_select ON storage.objects
  FOR SELECT TO authenticated
  USING (bucket_id = 'player-documents-prod'::text AND (SELECT vifutbolprod.current_user_has_role(ARRAY['organizer'::text, 'coach'::text])));

DROP POLICY IF EXISTS player_documents_prod_owner_insert ON storage.objects;
CREATE POLICY player_documents_prod_owner_insert ON storage.objects
  FOR INSERT TO authenticated
  WITH CHECK (bucket_id = 'player-documents-prod'::text AND (storage.foldername(name))[1] = (SELECT auth.uid())::text);

DROP POLICY IF EXISTS player_documents_prod_owner_update ON storage.objects;
CREATE POLICY player_documents_prod_owner_update ON storage.objects
  FOR UPDATE TO authenticated
  USING (bucket_id = 'player-documents-prod'::text AND (storage.foldername(name))[1] = (SELECT auth.uid())::text)
  WITH CHECK (bucket_id = 'player-documents-prod'::text AND (storage.foldername(name))[1] = (SELECT auth.uid())::text);

DROP POLICY IF EXISTS player_documents_prod_owner_delete ON storage.objects;
CREATE POLICY player_documents_prod_owner_delete ON storage.objects
  FOR DELETE TO authenticated
  USING (bucket_id = 'player-documents-prod'::text AND (storage.foldername(name))[1] = (SELECT auth.uid())::text);

-- Storage RLS policies: team-crests-prod
DROP POLICY IF EXISTS team_crests_prod_public_select ON storage.objects;
CREATE POLICY team_crests_prod_public_select ON storage.objects
  FOR SELECT TO public
  USING (bucket_id = 'team-crests-prod'::text);

DROP POLICY IF EXISTS team_crests_prod_owner_insert ON storage.objects;
CREATE POLICY team_crests_prod_owner_insert ON storage.objects
  FOR INSERT TO authenticated
  WITH CHECK (bucket_id = 'team-crests-prod'::text AND (storage.foldername(name))[1] = (SELECT auth.uid())::text);

DROP POLICY IF EXISTS team_crests_prod_owner_update ON storage.objects;
CREATE POLICY team_crests_prod_owner_update ON storage.objects
  FOR UPDATE TO authenticated
  USING (bucket_id = 'team-crests-prod'::text AND (storage.foldername(name))[1] = (SELECT auth.uid())::text)
  WITH CHECK (bucket_id = 'team-crests-prod'::text AND (storage.foldername(name))[1] = (SELECT auth.uid())::text);

DROP POLICY IF EXISTS team_crests_prod_owner_delete ON storage.objects;
CREATE POLICY team_crests_prod_owner_delete ON storage.objects
  FOR DELETE TO authenticated
  USING (bucket_id = 'team-crests-prod'::text AND (storage.foldername(name))[1] = (SELECT auth.uid())::text);

NOTIFY pgrst, 'reload schema';
