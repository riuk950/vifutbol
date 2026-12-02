-- Migration: 202611270001_player_dossier_rbac_select_policies.sql
-- Description: Authorize Organizer and Coach roles to read private player documents in
--              storage.objects ('player-documents') and fetch consolidated player dossiers
--              via SECURITY DEFINER RPC vifutboldev.get_player_dossier with RBAC masking.

-- 1. Storage RLS policy for 'player-documents' allowing Organizer & Coach SELECT
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'storage'
      AND tablename = 'objects'
      AND policyname = 'player_documents_organizer_coach_select'
  ) THEN
    CREATE POLICY player_documents_organizer_coach_select
    ON storage.objects
    FOR SELECT
    TO authenticated
    USING (
      bucket_id = 'player-documents'
      AND (SELECT vifutboldev.current_user_has_role(ARRAY['organizer', 'coach']))
    );
  END IF;
END $$;

-- 2. SECURITY DEFINER RPC to return full dossier to Organizer/Coach/Self and masked public fields otherwise
CREATE OR REPLACE FUNCTION vifutboldev.get_player_dossier(
  p_player_id uuid DEFAULT NULL,
  p_document_id text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_player vifutboldev.players%ROWTYPE;
  v_account vifutboldev.user_accounts%ROWTYPE;
  v_norm_doc text;
  v_is_privileged boolean := false;
  v_profile jsonb := '{}'::jsonb;
  v_photo_url text;
  v_doc_front text;
  v_doc_back text;
BEGIN
  IF p_document_id IS NOT NULL AND char_length(trim(p_document_id)) > 0 THEN
    v_norm_doc := upper(trim(p_document_id));
  END IF;

  IF p_player_id IS NOT NULL THEN
    SELECT * INTO v_player
    FROM vifutboldev.players
    WHERE id = p_player_id
    LIMIT 1;
  END IF;

  IF v_player.id IS NULL AND v_norm_doc IS NOT NULL THEN
    SELECT * INTO v_player
    FROM vifutboldev.players
    WHERE normalized_document_id = v_norm_doc
    ORDER BY updated_at DESC
    LIMIT 1;
  END IF;

  IF v_player.user_account_id IS NOT NULL THEN
    SELECT * INTO v_account
    FROM vifutboldev.user_accounts
    WHERE id = v_player.user_account_id
    LIMIT 1;
  END IF;

  IF v_account.id IS NULL AND (v_player.normalized_document_id IS NOT NULL OR v_norm_doc IS NOT NULL) THEN
    SELECT * INTO v_account
    FROM vifutboldev.user_accounts
    WHERE upper(trim(COALESCE(document_id, ''))) = COALESCE(v_player.normalized_document_id, v_norm_doc)
    ORDER BY updated_at DESC
    LIMIT 1;
  END IF;

  IF v_account.id IS NULL AND p_player_id IS NOT NULL THEN
    SELECT * INTO v_account
    FROM vifutboldev.user_accounts
    WHERE id = p_player_id
    LIMIT 1;
  END IF;

  v_is_privileged :=
    COALESCE((SELECT vifutboldev.current_user_has_role(ARRAY['organizer', 'coach'])), false)
    OR (v_account.auth_user_id IS NOT NULL AND v_account.auth_user_id = (SELECT auth.uid()));

  v_profile := COALESCE(v_account.role_profile, '{}'::jsonb);
  v_photo_url := NULLIF(trim(COALESCE(v_profile->>'photo_url', v_profile->>'photoUrl', '')), '');
  v_doc_front := NULLIF(trim(COALESCE(v_player.document_front_url, v_profile->>'document_front_url', v_profile->>'documentFrontUrl', '')), '');
  v_doc_back := NULLIF(trim(COALESCE(v_player.document_back_url, v_profile->>'document_back_url', v_profile->>'documentBackUrl', '')), '');

  RETURN jsonb_build_object(
    'player_id', COALESCE(v_player.id, v_account.id, p_player_id),
    'full_name', COALESCE(NULLIF(trim(v_account.full_name), ''), v_player.full_name),
    'shirt_number', v_player.shirt_number,
    'primary_position', COALESCE(v_player.position, v_profile->>'primary_position', v_profile->>'primaryPosition'),
    'secondary_positions', COALESCE(v_profile->'secondary_positions', v_profile->'secondaryPositions', '[]'::jsonb),
    'is_eligible', COALESCE(v_player.is_eligible, false),
    'photo_url', v_photo_url,
    'sex', NULLIF(trim(COALESCE(v_profile->>'sex', '')), ''),
    'birth_date', NULLIF(trim(COALESCE(v_profile->>'birth_date', v_profile->>'birthDate', '')), ''),
    'blood_type', NULLIF(trim(COALESCE(v_profile->>'blood_type', v_profile->>'bloodType', '')), ''),
    'department', NULLIF(trim(COALESCE(v_profile->>'department', '')), ''),
    'municipality', NULLIF(trim(COALESCE(v_profile->>'municipality', '')), ''),
    'document_id', CASE WHEN v_is_privileged THEN COALESCE(NULLIF(trim(v_player.document_id), ''), NULLIF(trim(v_account.document_id), '')) ELSE NULL END,
    'phone', CASE WHEN v_is_privileged THEN NULLIF(trim(COALESCE(v_account.phone, '')), '') ELSE NULL END,
    'email', CASE WHEN v_is_privileged THEN NULLIF(trim(COALESCE(v_account.email, '')), '') ELSE NULL END,
    'document_front_url', CASE WHEN v_is_privileged THEN v_doc_front ELSE NULL END,
    'document_back_url', CASE WHEN v_is_privileged THEN v_doc_back ELSE NULL END
  );
END;
$$;

REVOKE ALL ON FUNCTION vifutboldev.get_player_dossier(uuid, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION vifutboldev.get_player_dossier(uuid, text) TO anon, authenticated, service_role;
