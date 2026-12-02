-- =============================================================================
-- HU 29.5 - Migration 202612010001: Restrict match reports & events RLS to referee
-- Target schema: vifutboldev
-- Idempotent: safe to run repeatedly
-- =============================================================================

BEGIN;

-- 1. Security helper verifying caller is active 'referee' assigned to p_match_id
--    Mirrors ManageDigitalMatchReportUseCase.isMatchAssignedToActor &
--    RefereeAssignedMatchesService.isAssignedToReferee.
CREATE OR REPLACE FUNCTION vifutboldev.is_assigned_referee_for_match(p_match_id uuid)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_account_id uuid;
BEGIN
  IF p_match_id IS NULL THEN
    RETURN false;
  END IF;

  IF NOT (SELECT vifutboldev.current_user_has_role(ARRAY['referee'::text])) THEN
    RETURN false;
  END IF;

  v_account_id := (SELECT vifutboldev.current_user_account_id());
  IF v_account_id IS NULL THEN
    RETURN false;
  END IF;

  RETURN EXISTS (
    SELECT 1
    FROM vifutboldev.matches AS m
    WHERE m.id = p_match_id
      AND (
        m.referee_id IS NULL
        OR m.referee_id = v_account_id
        OR EXISTS (
          SELECT 1
          FROM vifutboldev.match_referees AS mr
          WHERE mr.id = m.referee_id
            AND mr.user_account_id = v_account_id
        )
      )
  );
END;
$$;

REVOKE ALL ON FUNCTION vifutboldev.is_assigned_referee_for_match(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION vifutboldev.is_assigned_referee_for_match(uuid) TO authenticated, service_role;

-- 2. Harden vifutboldev.digital_match_reports write policies (preserve public SELECT)
DROP POLICY IF EXISTS digital_match_reports_insert_referee_or_organizer ON vifutboldev.digital_match_reports;
DROP POLICY IF EXISTS digital_match_reports_insert_referee_only ON vifutboldev.digital_match_reports;
CREATE POLICY digital_match_reports_insert_referee_only
  ON vifutboldev.digital_match_reports
  FOR INSERT
  TO authenticated
  WITH CHECK ((SELECT vifutboldev.is_assigned_referee_for_match(match_id)));

DROP POLICY IF EXISTS digital_match_reports_update_referee_or_organizer ON vifutboldev.digital_match_reports;
DROP POLICY IF EXISTS digital_match_reports_update_referee_only ON vifutboldev.digital_match_reports;
CREATE POLICY digital_match_reports_update_referee_only
  ON vifutboldev.digital_match_reports
  FOR UPDATE
  TO authenticated
  USING ((SELECT vifutboldev.is_assigned_referee_for_match(match_id)))
  WITH CHECK ((SELECT vifutboldev.is_assigned_referee_for_match(match_id)));

DROP POLICY IF EXISTS digital_match_reports_delete_referee_or_organizer ON vifutboldev.digital_match_reports;
DROP POLICY IF EXISTS digital_match_reports_delete_referee_only ON vifutboldev.digital_match_reports;
CREATE POLICY digital_match_reports_delete_referee_only
  ON vifutboldev.digital_match_reports
  FOR DELETE
  TO authenticated
  USING ((SELECT vifutboldev.is_assigned_referee_for_match(match_id)));

-- 3. Harden vifutboldev.match_events write policies (preserve public SELECT)
DROP POLICY IF EXISTS match_events_insert_referee_or_organizer ON vifutboldev.match_events;
DROP POLICY IF EXISTS match_events_insert_referee_only ON vifutboldev.match_events;
CREATE POLICY match_events_insert_referee_only
  ON vifutboldev.match_events
  FOR INSERT
  TO authenticated
  WITH CHECK ((SELECT vifutboldev.is_assigned_referee_for_match(match_id)));

DROP POLICY IF EXISTS match_events_update_referee_or_organizer ON vifutboldev.match_events;
DROP POLICY IF EXISTS match_events_update_referee_only ON vifutboldev.match_events;
CREATE POLICY match_events_update_referee_only
  ON vifutboldev.match_events
  FOR UPDATE
  TO authenticated
  USING ((SELECT vifutboldev.is_assigned_referee_for_match(match_id)))
  WITH CHECK ((SELECT vifutboldev.is_assigned_referee_for_match(match_id)));

DROP POLICY IF EXISTS match_events_delete_referee_or_organizer ON vifutboldev.match_events;
DROP POLICY IF EXISTS match_events_delete_referee_only ON vifutboldev.match_events;
CREATE POLICY match_events_delete_referee_only
  ON vifutboldev.match_events
  FOR DELETE
  TO authenticated
  USING ((SELECT vifutboldev.is_assigned_referee_for_match(match_id)));

COMMIT;

NOTIFY pgrst, 'reload schema';
