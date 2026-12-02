-- =============================================================================
-- HU 31.1 - Production Provisioning Step 02: 11 Canonical Functions & 22 Triggers
-- Target schema: vifutbolprod
-- Idempotent: safe to run repeatedly
-- =============================================================================

CREATE OR REPLACE FUNCTION vifutbolprod.complete_role_profile(p_active_role text, p_authorized_roles text[] DEFAULT NULL::text[], p_onboarding_completed boolean DEFAULT true, p_full_name text DEFAULT NULL::text, p_phone text DEFAULT NULL::text, p_document_id text DEFAULT NULL::text, p_club_name text DEFAULT NULL::text, p_license_level text DEFAULT NULL::text, p_organization_name text DEFAULT NULL::text, p_base_city text DEFAULT NULL::text, p_city text DEFAULT NULL::text, p_preferences text DEFAULT NULL::text, p_certification_level text DEFAULT NULL::text, p_first_name text DEFAULT NULL::text, p_second_name text DEFAULT NULL::text, p_first_surname text DEFAULT NULL::text, p_second_surname text DEFAULT NULL::text, p_sex text DEFAULT NULL::text, p_birth_date date DEFAULT NULL::date, p_blood_type text DEFAULT NULL::text, p_department text DEFAULT NULL::text, p_municipality text DEFAULT NULL::text, p_primary_position text DEFAULT NULL::text, p_secondary_positions text[] DEFAULT NULL::text[], p_document_front_url text DEFAULT NULL::text, p_document_back_url text DEFAULT NULL::text, p_photo_url text DEFAULT NULL::text, p_certification_document_url text DEFAULT NULL::text) RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
DECLARE
  v_auth_uid uuid;
  v_account vifutbolprod.user_accounts%ROWTYPE;
  v_clean_phone text;
  v_clean_doc text;
  v_norm_doc text;
  v_clean_name text;
  v_composed_name text;
  v_roles text[];
  v_existing_player_id uuid;
  v_existing_player_user_id uuid;
  v_existing_referee_id uuid;
  v_existing_referee_user_id uuid;
  v_linked_player_id uuid;
  v_linked_referee_id uuid;
  v_player_row vifutbolprod.players%ROWTYPE;
  v_referee_row vifutbolprod.match_referees%ROWTYPE;
  v_coach_row vifutbolprod.coach_profiles%ROWTYPE;
  v_organizer_row vifutbolprod.organizer_profiles%ROWTYPE;
  v_fan_row vifutbolprod.fan_profiles%ROWTYPE;
BEGIN
  v_auth_uid := auth.uid();
  IF v_auth_uid IS NULL THEN
    RAISE EXCEPTION 'NOT_AUTHENTICATED' USING ERRCODE = '42501';
  END IF;

  SELECT *
  INTO v_account
  FROM vifutbolprod.user_accounts
  WHERE auth_user_id = v_auth_uid
  LIMIT 1;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'USER_ACCOUNT_NOT_FOUND' USING ERRCODE = 'P0002';
  END IF;

  IF p_active_role IS NULL OR p_active_role NOT IN ('player', 'coach', 'organizer', 'fan', 'referee') THEN
    RAISE EXCEPTION 'INVALID_ACTIVE_ROLE' USING ERRCODE = '22023';
  END IF;

  v_composed_name := concat_ws(' ',
    NULLIF(trim(p_first_name), ''),
    NULLIF(trim(p_second_name), ''),
    NULLIF(trim(p_first_surname), ''),
    NULLIF(trim(p_second_surname), '')
  );

  v_clean_name := COALESCE(
    NULLIF(trim(p_full_name), ''),
    NULLIF(trim(v_composed_name), ''),
    v_account.full_name
  );

  v_clean_phone := COALESCE(NULLIF(trim(p_phone), ''), v_account.phone);
  v_clean_doc := COALESCE(NULLIF(trim(p_document_id), ''), v_account.document_id);

  IF v_clean_doc IS NOT NULL THEN
    v_norm_doc := regexp_replace(upper(trim(v_clean_doc)), '[^0-9A-Z]', '', 'g');
  ELSE
    v_norm_doc := v_account.normalized_document_id;
  END IF;

  SELECT array_agg(DISTINCT r)
  INTO v_roles
  FROM unnest(
    COALESCE(p_authorized_roles, v_account.authorized_roles) || ARRAY[p_active_role, 'fan']::text[]
  ) AS r
  WHERE r IN ('player', 'coach', 'organizer', 'fan', 'referee');

  -- Player or Referee linking by normalized document
  IF p_active_role = 'player' AND v_norm_doc IS NOT NULL THEN
    SELECT id, user_account_id
    INTO v_existing_player_id, v_existing_player_user_id
    FROM vifutbolprod.players
    WHERE normalized_document_id = v_norm_doc
    ORDER BY created_at ASC
    LIMIT 1;

    IF v_existing_player_id IS NOT NULL THEN
      IF v_existing_player_user_id IS NOT NULL AND v_existing_player_user_id <> v_account.id THEN
        RAISE EXCEPTION 'DOCUMENT_ALREADY_LINKED' USING ERRCODE = 'P0001';
      END IF;

      UPDATE vifutbolprod.players
      SET
        user_account_id = v_account.id,
        phone = COALESCE(v_clean_phone, phone),
        full_name = COALESCE(v_clean_name, full_name),
        document_id = COALESCE(v_clean_doc, document_id),
        normalized_document_id = v_norm_doc,
        first_name = COALESCE(NULLIF(trim(p_first_name), ''), first_name),
        second_name = COALESCE(NULLIF(trim(p_second_name), ''), second_name),
        first_surname = COALESCE(NULLIF(trim(p_first_surname), ''), first_surname),
        second_surname = COALESCE(NULLIF(trim(p_second_surname), ''), second_surname),
        sex = COALESCE(NULLIF(trim(p_sex), ''), sex),
        birth_date = COALESCE(p_birth_date, birth_date),
        blood_type = COALESCE(NULLIF(trim(p_blood_type), ''), blood_type),
        department = COALESCE(NULLIF(trim(p_department), ''), department),
        municipality = COALESCE(NULLIF(trim(p_municipality), ''), municipality),
        position = COALESCE(NULLIF(trim(p_primary_position), ''), position),
        secondary_positions = COALESCE(p_secondary_positions, secondary_positions),
        document_front_url = COALESCE(NULLIF(trim(p_document_front_url), ''), document_front_url),
        document_back_url = COALESCE(NULLIF(trim(p_document_back_url), ''), document_back_url),
        photo_url = COALESCE(NULLIF(trim(p_photo_url), ''), photo_url),
        updated_at = timezone('utc', now())
      WHERE id = v_existing_player_id;

      v_linked_player_id := v_existing_player_id;
    ELSE
      INSERT INTO vifutbolprod.players (
        user_account_id,
        full_name,
        document_id,
        normalized_document_id,
        phone,
        first_name,
        second_name,
        first_surname,
        second_surname,
        sex,
        birth_date,
        blood_type,
        department,
        municipality,
        position,
        secondary_positions,
        document_front_url,
        document_back_url,
        photo_url
      )
      VALUES (
        v_account.id,
        CASE WHEN char_length(trim(v_clean_name)) >= 3 THEN v_clean_name ELSE v_clean_name || ' Jugador' END,
        v_clean_doc,
        v_norm_doc,
        v_clean_phone,
        NULLIF(trim(p_first_name), ''),
        NULLIF(trim(p_second_name), ''),
        NULLIF(trim(p_first_surname), ''),
        NULLIF(trim(p_second_surname), ''),
        NULLIF(trim(p_sex), ''),
        p_birth_date,
        NULLIF(trim(p_blood_type), ''),

        NULLIF(trim(p_department), ''),
        NULLIF(trim(p_municipality), ''),
        COALESCE(NULLIF(trim(p_primary_position), ''), 'midfielder'),
        COALESCE(p_secondary_positions, '{}'::text[]),
        NULLIF(trim(p_document_front_url), ''),
        NULLIF(trim(p_document_back_url), ''),
        NULLIF(trim(p_photo_url), '')
      )
      RETURNING id INTO v_linked_player_id;
    END IF;
  ELSIF p_active_role = 'referee' AND v_norm_doc IS NOT NULL THEN
    SELECT id, user_account_id
    INTO v_existing_referee_id, v_existing_referee_user_id
    FROM vifutbolprod.match_referees
    WHERE normalized_document_id = v_norm_doc
    ORDER BY created_at ASC
    LIMIT 1;

    IF v_existing_referee_id IS NOT NULL THEN
      IF v_existing_referee_user_id IS NOT NULL AND v_existing_referee_user_id <> v_account.id THEN
        RAISE EXCEPTION 'DOCUMENT_ALREADY_LINKED' USING ERRCODE = 'P0001';
      END IF;

      UPDATE vifutbolprod.match_referees
      SET
        user_account_id = v_account.id,
        phone = COALESCE(v_clean_phone, phone),
        full_name = COALESCE(v_clean_name, full_name),
        document_id = COALESCE(v_clean_doc, document_id),
        normalized_document_id = v_norm_doc,
        certification_level = COALESCE(NULLIF(trim(p_certification_level), ''), certification_level),
        first_name = COALESCE(NULLIF(trim(p_first_name), ''), first_name),
        second_name = COALESCE(NULLIF(trim(p_second_name), ''), second_name),
        first_surname = COALESCE(NULLIF(trim(p_first_surname), ''), first_surname),
        second_surname = COALESCE(NULLIF(trim(p_second_surname), ''), second_surname),
        sex = COALESCE(NULLIF(trim(p_sex), ''), sex),
        birth_date = COALESCE(p_birth_date, birth_date),
        blood_type = COALESCE(NULLIF(trim(p_blood_type), ''), blood_type),
        department = COALESCE(NULLIF(trim(p_department), ''), department),
        municipality = COALESCE(NULLIF(trim(p_municipality), ''), municipality),
        document_front_url = COALESCE(NULLIF(trim(p_document_front_url), ''), document_front_url),
        document_back_url = COALESCE(NULLIF(trim(p_document_back_url), ''), document_back_url),
        certification_document_url = COALESCE(NULLIF(trim(p_certification_document_url), ''), certification_document_url),
        photo_url = COALESCE(NULLIF(trim(p_photo_url), ''), photo_url),
        updated_at = timezone('utc', now())
      WHERE id = v_existing_referee_id;

      v_linked_referee_id := v_existing_referee_id;
    ELSE
      INSERT INTO vifutbolprod.match_referees (
        user_account_id,
        full_name,
        document_id,
        normalized_document_id,
        phone,
        certification_level,
        first_name,
        second_name,
        first_surname,
        second_surname,
        sex,
        birth_date,
        blood_type,
        department,
        municipality,
        document_front_url,
        document_back_url,
        certification_document_url,
        photo_url
      )
      VALUES (
        v_account.id,
        v_clean_name,
        v_clean_doc,
        v_norm_doc,
        v_clean_phone,
        COALESCE(NULLIF(trim(p_certification_level), ''), 'local'),
        NULLIF(trim(p_first_name), ''),
        NULLIF(trim(p_second_name), ''),
        NULLIF(trim(p_first_surname), ''),
        NULLIF(trim(p_second_surname), ''),
        NULLIF(trim(p_sex), ''),
        p_birth_date,
        NULLIF(trim(p_blood_type), ''),
        NULLIF(trim(p_department), ''),
        NULLIF(trim(p_municipality), ''),
        NULLIF(trim(p_document_front_url), ''),
        NULLIF(trim(p_document_back_url), ''),
        NULLIF(trim(p_certification_document_url), ''),
        NULLIF(trim(p_photo_url), '')
      )
      RETURNING id INTO v_linked_referee_id;
    END IF;
  END IF;

  -- Update user_accounts row
  UPDATE vifutbolprod.user_accounts
  SET
    active_role = p_active_role,
    authorized_roles = v_roles,
    onboarding_completed = COALESCE(p_onboarding_completed, true),
    full_name = v_clean_name,
    phone = v_clean_phone,
    document_id = v_clean_doc,
    normalized_document_id = v_norm_doc,
    photo_url = COALESCE(NULLIF(trim(p_photo_url), ''), photo_url),
    is_guest_fan = CASE WHEN p_active_role = 'fan' THEN v_account.is_guest_fan ELSE false END,
    updated_at = timezone('utc', now())
  WHERE id = v_account.id
  RETURNING * INTO v_account;

  -- Upsert role-specific profiles
  IF p_active_role = 'coach' THEN
    INSERT INTO vifutbolprod.coach_profiles (
      user_account_id,
      club_name,
      license_level,
      phone,
      first_name,
      second_name,
      first_surname,
      second_surname,
      sex,
      birth_date,
      blood_type,
      department,
      municipality,
      document_front_url,
      document_back_url,
      updated_at
    )
    VALUES (
      v_account.id,
      NULLIF(trim(p_club_name), ''),
      NULLIF(trim(p_license_level), ''),
      v_clean_phone,
      NULLIF(trim(p_first_name), ''),
      NULLIF(trim(p_second_name), ''),
      NULLIF(trim(p_first_surname), ''),
      NULLIF(trim(p_second_surname), ''),
      NULLIF(trim(p_sex), ''),
      p_birth_date,
      NULLIF(trim(p_blood_type), ''),
      NULLIF(trim(p_department), ''),
      NULLIF(trim(p_municipality), ''),
      NULLIF(trim(p_document_front_url), ''),
      NULLIF(trim(p_document_back_url), ''),
      timezone('utc', now())
    )
    ON CONFLICT (user_account_id) DO UPDATE SET
      club_name = COALESCE(NULLIF(trim(EXCLUDED.club_name), ''), coach_profiles.club_name),
      license_level = COALESCE(NULLIF(trim(EXCLUDED.license_level), ''), coach_profiles.license_level),
      phone = COALESCE(NULLIF(trim(EXCLUDED.phone), ''), coach_profiles.phone),
      first_name = COALESCE(NULLIF(trim(EXCLUDED.first_name), ''), coach_profiles.first_name),
      second_name = CASE
        WHEN p_second_name IS NULL THEN coach_profiles.second_name
        ELSE NULLIF(trim(p_second_name), '')
      END,
      first_surname = COALESCE(NULLIF(trim(EXCLUDED.first_surname), ''), coach_profiles.first_surname),
      second_surname = CASE
        WHEN p_second_surname IS NULL THEN coach_profiles.second_surname
        ELSE NULLIF(trim(p_second_surname), '')
      END,
      sex = COALESCE(NULLIF(trim(EXCLUDED.sex), ''), coach_profiles.sex),
      birth_date = COALESCE(EXCLUDED.birth_date, coach_profiles.birth_date),
      blood_type = COALESCE(NULLIF(trim(EXCLUDED.blood_type), ''), coach_profiles.blood_type),
      department = COALESCE(NULLIF(trim(EXCLUDED.department), ''), coach_profiles.department),
      municipality = COALESCE(NULLIF(trim(EXCLUDED.municipality), ''), coach_profiles.municipality),
      document_front_url = COALESCE(NULLIF(trim(EXCLUDED.document_front_url), ''), coach_profiles.document_front_url),
      document_back_url = COALESCE(NULLIF(trim(EXCLUDED.document_back_url), ''), coach_profiles.document_back_url),
      updated_at = timezone('utc', now())
    RETURNING * INTO v_coach_row;
  ELSIF p_active_role = 'organizer' THEN
    INSERT INTO vifutbolprod.organizer_profiles (
      user_account_id,
      organization_name,
      base_city,
      phone,
      first_name,
      second_name,
      first_surname,
      second_surname,
      sex,
      birth_date,
      blood_type,
      department,
      municipality,
      document_front_url,
      document_back_url,
      photo_url,
      updated_at
    )
    VALUES (
      v_account.id,
      NULLIF(trim(p_organization_name), ''),
      NULLIF(trim(p_base_city), ''),
      v_clean_phone,
      NULLIF(trim(p_first_name), ''),
      NULLIF(trim(p_second_name), ''),
      NULLIF(trim(p_first_surname), ''),
      NULLIF(trim(p_second_surname), ''),
      NULLIF(trim(p_sex), ''),
      p_birth_date,
      NULLIF(trim(p_blood_type), ''),
      NULLIF(trim(p_department), ''),
      NULLIF(trim(p_municipality), ''),
      NULLIF(trim(p_document_front_url), ''),
      NULLIF(trim(p_document_back_url), ''),
      NULLIF(trim(p_photo_url), ''),
      timezone('utc', now())
    )
    ON CONFLICT (user_account_id) DO UPDATE SET
      organization_name = COALESCE(NULLIF(trim(EXCLUDED.organization_name), ''), organizer_profiles.organization_name),
      base_city = COALESCE(NULLIF(trim(EXCLUDED.base_city), ''), organizer_profiles.base_city),
      phone = COALESCE(NULLIF(trim(EXCLUDED.phone), ''), organizer_profiles.phone),
      first_name = COALESCE(NULLIF(trim(EXCLUDED.first_name), ''), organizer_profiles.first_name),
      second_name = CASE
        WHEN p_second_name IS NULL THEN organizer_profiles.second_name
        ELSE NULLIF(trim(p_second_name), '')
      END,
      first_surname = COALESCE(NULLIF(trim(EXCLUDED.first_surname), ''), organizer_profiles.first_surname),
      second_surname = CASE
        WHEN p_second_surname IS NULL THEN organizer_profiles.second_surname
        ELSE NULLIF(trim(p_second_surname), '')
      END,
      sex = COALESCE(NULLIF(trim(EXCLUDED.sex), ''), organizer_profiles.sex),
      birth_date = COALESCE(EXCLUDED.birth_date, organizer_profiles.birth_date),
      blood_type = COALESCE(NULLIF(trim(EXCLUDED.blood_type), ''), organizer_profiles.blood_type),
      department = COALESCE(NULLIF(trim(EXCLUDED.department), ''), organizer_profiles.department),
      municipality = COALESCE(NULLIF(trim(EXCLUDED.municipality), ''), organizer_profiles.municipality),
      document_front_url = COALESCE(NULLIF(trim(EXCLUDED.document_front_url), ''), organizer_profiles.document_front_url),
      document_back_url = COALESCE(NULLIF(trim(EXCLUDED.document_back_url), ''), organizer_profiles.document_back_url),
      photo_url = COALESCE(NULLIF(trim(EXCLUDED.photo_url), ''), organizer_profiles.photo_url),
      updated_at = timezone('utc', now())
    RETURNING * INTO v_organizer_row;
  ELSIF p_active_role = 'fan' THEN
    INSERT INTO vifutbolprod.fan_profiles (
      user_account_id,
      city,
      phone,
      preferences,
      photo_url,
      updated_at
    )
    VALUES (
      v_account.id,
      NULLIF(trim(p_city), ''),
      v_clean_phone,
      NULLIF(trim(p_preferences), ''),
      NULLIF(trim(p_photo_url), ''),
      timezone('utc', now())
    )
    ON CONFLICT (user_account_id) DO UPDATE SET
      city = COALESCE(NULLIF(trim(EXCLUDED.city), ''), fan_profiles.city),
      phone = COALESCE(NULLIF(trim(EXCLUDED.phone), ''), fan_profiles.phone),
      preferences = COALESCE(NULLIF(trim(EXCLUDED.preferences), ''), fan_profiles.preferences),
      photo_url = COALESCE(NULLIF(trim(EXCLUDED.photo_url), ''), fan_profiles.photo_url),
      updated_at = timezone('utc', now())
    RETURNING * INTO v_fan_row;
  END IF;

  -- Preserve existing satellite profile rows for response hydration
  IF v_coach_row.user_account_id IS NULL THEN
    SELECT * INTO v_coach_row FROM vifutbolprod.coach_profiles WHERE user_account_id = v_account.id;
  END IF;
  IF v_organizer_row.user_account_id IS NULL THEN
    SELECT * INTO v_organizer_row FROM vifutbolprod.organizer_profiles WHERE user_account_id = v_account.id;
  END IF;
  IF v_fan_row.user_account_id IS NULL THEN
    SELECT * INTO v_fan_row FROM vifutbolprod.fan_profiles WHERE user_account_id = v_account.id;
  END IF;

  IF v_linked_player_id IS NULL THEN
    SELECT id INTO v_linked_player_id FROM vifutbolprod.players WHERE user_account_id = v_account.id LIMIT 1;
  END IF;
  IF v_linked_referee_id IS NULL THEN
    SELECT id INTO v_linked_referee_id FROM vifutbolprod.match_referees WHERE user_account_id = v_account.id LIMIT 1;
  END IF;

  IF v_linked_player_id IS NOT NULL THEN
    SELECT * INTO v_player_row FROM vifutbolprod.players WHERE id = v_linked_player_id;
  END IF;
  IF v_linked_referee_id IS NOT NULL THEN
    SELECT * INTO v_referee_row FROM vifutbolprod.match_referees WHERE id = v_linked_referee_id;
  END IF;

  RETURN jsonb_build_object(
    'id', v_account.id,
    'auth_user_id', v_account.auth_user_id,
    'full_name', v_account.full_name,
    'email', v_account.email,
    'active_role', v_account.active_role,
    'authorized_roles', v_account.authorized_roles,
    'is_guest_fan', v_account.is_guest_fan,
    'onboarding_completed', v_account.onboarding_completed,
    'phone', v_account.phone,
    'document_id', v_account.document_id,
    'photo_url', v_account.photo_url,
    'role_profile', jsonb_build_object(
      'club_name', v_coach_row.club_name,
      'license_level', v_coach_row.license_level,
      'organization_name', v_organizer_row.organization_name,
      'base_city', v_organizer_row.base_city,
      'city', v_fan_row.city,
      'preferences', v_fan_row.preferences,
      'certification_level', v_referee_row.certification_level,
      'certification_document_url', v_referee_row.certification_document_url,
      'linked_player_id', v_linked_player_id,
      'linked_referee_id', v_linked_referee_id,
      'first_name', CASE WHEN p_active_role = 'coach' THEN COALESCE(v_coach_row.first_name, v_player_row.first_name, v_referee_row.first_name, v_organizer_row.first_name) WHEN p_active_role = 'organizer' THEN COALESCE(v_organizer_row.first_name, v_player_row.first_name, v_referee_row.first_name, v_coach_row.first_name) ELSE COALESCE(v_player_row.first_name, v_referee_row.first_name, v_coach_row.first_name, v_organizer_row.first_name) END,
      'second_name', CASE WHEN p_active_role = 'coach' THEN COALESCE(v_coach_row.second_name, v_player_row.second_name, v_referee_row.second_name, v_organizer_row.second_name) WHEN p_active_role = 'organizer' THEN COALESCE(v_organizer_row.second_name, v_player_row.second_name, v_referee_row.second_name, v_coach_row.second_name) ELSE COALESCE(v_player_row.second_name, v_referee_row.second_name, v_coach_row.second_name, v_organizer_row.second_name) END,
      'first_surname', CASE WHEN p_active_role = 'coach' THEN COALESCE(v_coach_row.first_surname, v_player_row.first_surname, v_referee_row.first_surname, v_organizer_row.first_surname) WHEN p_active_role = 'organizer' THEN COALESCE(v_organizer_row.first_surname, v_player_row.first_surname, v_referee_row.first_surname, v_coach_row.first_surname) ELSE COALESCE(v_player_row.first_surname, v_referee_row.first_surname, v_coach_row.first_surname, v_organizer_row.first_surname) END,
      'second_surname', CASE WHEN p_active_role = 'coach' THEN COALESCE(v_coach_row.second_surname, v_player_row.second_surname, v_referee_row.second_surname, v_organizer_row.second_surname) WHEN p_active_role = 'organizer' THEN COALESCE(v_organizer_row.second_surname, v_player_row.second_surname, v_referee_row.second_surname, v_coach_row.second_surname) ELSE COALESCE(v_player_row.second_surname, v_referee_row.second_surname, v_coach_row.second_surname, v_organizer_row.second_surname) END,
      'sex', CASE WHEN p_active_role = 'coach' THEN COALESCE(v_coach_row.sex, v_player_row.sex, v_referee_row.sex, v_organizer_row.sex) WHEN p_active_role = 'organizer' THEN COALESCE(v_organizer_row.sex, v_player_row.sex, v_referee_row.sex, v_coach_row.sex) ELSE COALESCE(v_player_row.sex, v_referee_row.sex, v_coach_row.sex, v_organizer_row.sex) END,
      'birth_date', CASE WHEN p_active_role = 'coach' THEN COALESCE(v_coach_row.birth_date, v_player_row.birth_date, v_referee_row.birth_date, v_organizer_row.birth_date) WHEN p_active_role = 'organizer' THEN COALESCE(v_organizer_row.birth_date, v_player_row.birth_date, v_referee_row.birth_date, v_coach_row.birth_date) ELSE COALESCE(v_player_row.birth_date, v_referee_row.birth_date, v_coach_row.birth_date, v_organizer_row.birth_date) END,
      'blood_type', CASE WHEN p_active_role = 'coach' THEN COALESCE(v_coach_row.blood_type, v_player_row.blood_type, v_referee_row.blood_type, v_organizer_row.blood_type) WHEN p_active_role = 'organizer' THEN COALESCE(v_organizer_row.blood_type, v_player_row.blood_type, v_referee_row.blood_type, v_coach_row.blood_type) ELSE COALESCE(v_player_row.blood_type, v_referee_row.blood_type, v_coach_row.blood_type, v_organizer_row.blood_type) END,
      'department', CASE WHEN p_active_role = 'coach' THEN COALESCE(v_coach_row.department, v_player_row.department, v_referee_row.department, v_organizer_row.department) WHEN p_active_role = 'organizer' THEN COALESCE(v_organizer_row.department, v_player_row.department, v_referee_row.department, v_coach_row.department) ELSE COALESCE(v_player_row.department, v_referee_row.department, v_coach_row.department, v_organizer_row.department) END,
      'municipality', CASE WHEN p_active_role = 'coach' THEN COALESCE(v_coach_row.municipality, v_player_row.municipality, v_referee_row.municipality, v_organizer_row.municipality) WHEN p_active_role = 'organizer' THEN COALESCE(v_organizer_row.municipality, v_player_row.municipality, v_referee_row.municipality, v_coach_row.municipality) ELSE COALESCE(v_player_row.municipality, v_referee_row.municipality, v_coach_row.municipality, v_organizer_row.municipality) END,
      'primary_position', v_player_row.position,
      'secondary_positions', COALESCE(v_player_row.secondary_positions, '{}'::text[]),
      'document_front_url', CASE WHEN p_active_role = 'coach' THEN COALESCE(v_coach_row.document_front_url, v_player_row.document_front_url, v_referee_row.document_front_url, v_organizer_row.document_front_url) WHEN p_active_role = 'organizer' THEN COALESCE(v_organizer_row.document_front_url, v_player_row.document_front_url, v_referee_row.document_front_url, v_coach_row.document_front_url) ELSE COALESCE(v_player_row.document_front_url, v_referee_row.document_front_url, v_coach_row.document_front_url, v_organizer_row.document_front_url) END,
      'document_back_url', CASE WHEN p_active_role = 'coach' THEN COALESCE(v_coach_row.document_back_url, v_player_row.document_back_url, v_referee_row.document_back_url, v_organizer_row.document_back_url) WHEN p_active_role = 'organizer' THEN COALESCE(v_organizer_row.document_back_url, v_player_row.document_back_url, v_referee_row.document_back_url, v_coach_row.document_back_url) ELSE COALESCE(v_player_row.document_back_url, v_referee_row.document_back_url, v_coach_row.document_back_url, v_organizer_row.document_back_url) END,
      'photo_url', CASE WHEN p_active_role = 'organizer' THEN COALESCE(v_organizer_row.photo_url, v_account.photo_url, v_player_row.photo_url, v_referee_row.photo_url, v_fan_row.photo_url) WHEN p_active_role = 'referee' THEN COALESCE(v_referee_row.photo_url, v_account.photo_url, v_player_row.photo_url, v_organizer_row.photo_url, v_fan_row.photo_url) WHEN p_active_role = 'fan' THEN COALESCE(v_fan_row.photo_url, v_account.photo_url, v_player_row.photo_url, v_referee_row.photo_url, v_organizer_row.photo_url) ELSE COALESCE(v_player_row.photo_url, v_account.photo_url, v_referee_row.photo_url, v_organizer_row.photo_url, v_fan_row.photo_url) END
    )
  );
END;
$$;

CREATE OR REPLACE FUNCTION vifutbolprod.current_user_account_id() RETURNS uuid
    LANGUAGE plpgsql STABLE SECURITY DEFINER
    SET search_path TO ''
    AS $$
DECLARE
  v_uid uuid;
  v_account_id uuid;
BEGIN
  v_uid := (SELECT auth.uid());
  IF v_uid IS NULL THEN
    RETURN NULL;
  END IF;

  SELECT ua.id
  INTO v_account_id
  FROM vifutbolprod.user_accounts AS ua
  WHERE ua.auth_user_id = v_uid
  LIMIT 1;

  RETURN v_account_id;
END;
$$;

CREATE OR REPLACE FUNCTION vifutbolprod.current_user_has_role(allowed_roles text[]) RETURNS boolean
    LANGUAGE plpgsql STABLE SECURITY DEFINER
    SET search_path TO ''
    AS $$
DECLARE
  v_uid uuid;
  v_matched boolean;
BEGIN
  v_uid := (SELECT auth.uid());
  IF v_uid IS NULL OR allowed_roles IS NULL OR array_length(allowed_roles, 1) IS NULL THEN
    RETURN false;
  END IF;

  SELECT EXISTS (
    SELECT 1
    FROM vifutbolprod.user_accounts AS ua
    WHERE ua.auth_user_id = v_uid
      AND ua.active_role = ANY (allowed_roles)
  )
  INTO v_matched;

  RETURN COALESCE(v_matched, false);
END;
$$;

CREATE OR REPLACE FUNCTION vifutbolprod.delete_my_account() RETURNS void
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'vifutbolprod', 'public', 'auth', 'storage'
    AS $$
DECLARE
  v_auth_uid uuid := auth.uid();
  v_account_id uuid;
BEGIN
  IF v_auth_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required'
      USING ERRCODE = '42501';
  END IF;

  SELECT id
  INTO v_account_id
  FROM vifutbolprod.user_accounts
  WHERE auth_user_id = v_auth_uid
  LIMIT 1;

  IF v_account_id IS NOT NULL THEN
    UPDATE vifutbolprod.players
    SET
      user_account_id = NULL,
      phone = NULL,
      photo_url = NULL,
      document_front_url = NULL,
      document_back_url = NULL
    WHERE user_account_id = v_account_id
      AND tournament_id IS NOT NULL;

    DELETE FROM vifutbolprod.players
    WHERE user_account_id = v_account_id
      AND tournament_id IS NULL;

    UPDATE vifutbolprod.match_referees
    SET
      user_account_id = NULL,
      phone = NULL,
      photo_url = NULL,
      document_front_url = NULL,
      document_back_url = NULL,
      certification_document_url = NULL
    WHERE user_account_id = v_account_id;

    DELETE FROM vifutbolprod.user_accounts
    WHERE id = v_account_id;
  END IF;

  -- Personal media in ('player-avatars-prod', 'player-documents-prod') is
  -- removed via Supabase Storage API prior to calling delete_my_account
  -- (storage.objects blocks direct SQL DELETE via protect_delete trigger).

  DELETE FROM auth.users
  WHERE id = v_auth_uid;
END;
$$;

CREATE OR REPLACE FUNCTION vifutbolprod.get_player_dossier(p_player_id uuid DEFAULT NULL::uuid, p_document_id text DEFAULT NULL::text) RETURNS jsonb
    LANGUAGE plpgsql STABLE SECURITY DEFINER
    SET search_path TO ''
    AS $$
DECLARE
  v_player vifutbolprod.players%ROWTYPE;
  v_account vifutbolprod.user_accounts%ROWTYPE;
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
    FROM vifutbolprod.players
    WHERE id = p_player_id
    LIMIT 1;
  END IF;

  IF v_player.id IS NULL AND v_norm_doc IS NOT NULL THEN
    SELECT * INTO v_player
    FROM vifutbolprod.players
    WHERE normalized_document_id = v_norm_doc
    ORDER BY updated_at DESC
    LIMIT 1;
  END IF;

  IF v_player.user_account_id IS NOT NULL THEN
    SELECT * INTO v_account
    FROM vifutbolprod.user_accounts
    WHERE id = v_player.user_account_id
    LIMIT 1;
  END IF;

  IF v_account.id IS NULL AND (v_player.normalized_document_id IS NOT NULL OR v_norm_doc IS NOT NULL) THEN

    SELECT * INTO v_account
    FROM vifutbolprod.user_accounts
    WHERE upper(trim(COALESCE(document_id, ''))) = COALESCE(v_player.normalized_document_id, v_norm_doc)
    ORDER BY updated_at DESC
    LIMIT 1;
  END IF;

  IF v_account.id IS NULL AND p_player_id IS NOT NULL THEN
    SELECT * INTO v_account
    FROM vifutbolprod.user_accounts
    WHERE id = p_player_id
    LIMIT 1;
  END IF;

  v_is_privileged :=
    COALESCE((SELECT vifutbolprod.current_user_has_role(ARRAY['organizer', 'coach'])), false)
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

CREATE OR REPLACE FUNCTION vifutbolprod.handle_new_auth_user() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
DECLARE
  v_target_schema text;
  v_email text;
  v_raw_name text;
  v_full_name text;
BEGIN
  v_target_schema := lower(trim(COALESCE(NEW.raw_user_meta_data ->> 'target_schema', '')));
  IF v_target_schema <> 'vifutbolprod' THEN
    RETURN NEW;
  END IF;

  v_email := lower(trim(COALESCE(NEW.email, '')));
  v_raw_name := COALESCE(
    NULLIF(trim(NEW.raw_user_meta_data ->> 'full_name'), ''),
    NULLIF(split_part(v_email, '@', 1), ''),
    'Usuario KickPulse'
  );
  v_full_name := CASE
    WHEN char_length(v_raw_name) >= 2 THEN v_raw_name
    ELSE 'Usuario KickPulse'
  END;

  INSERT INTO vifutbolprod.user_accounts (
    id,
    auth_user_id,
    full_name,
    email,
    active_role,
    authorized_roles,
    is_guest_fan,
    onboarding_completed
  )
  VALUES (
    NEW.id,
    NEW.id,
    v_full_name,
    v_email,
    'fan',
    ARRAY['fan']::text[],
    false,
    false
  )
  ON CONFLICT (auth_user_id) DO NOTHING;

  RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION vifutbolprod.is_assigned_referee_for_match(p_match_id uuid) RETURNS boolean
    LANGUAGE plpgsql STABLE SECURITY DEFINER
    SET search_path TO ''
    AS $$
DECLARE
  v_account_id uuid;
BEGIN
  IF p_match_id IS NULL THEN
    RETURN false;
  END IF;

  IF NOT (SELECT vifutbolprod.current_user_has_role(ARRAY['referee'::text])) THEN
    RETURN false;
  END IF;

  v_account_id := (SELECT vifutbolprod.current_user_account_id());
  IF v_account_id IS NULL THEN
    RETURN false;
  END IF;

  RETURN EXISTS (
    SELECT 1
    FROM vifutbolprod.matches AS m
    WHERE m.id = p_match_id
      AND (
        m.referee_id IS NULL
        OR m.referee_id = v_account_id
        OR EXISTS (
          SELECT 1
          FROM vifutbolprod.match_referees AS mr
          WHERE mr.id = m.referee_id
            AND mr.user_account_id = v_account_id
        )
      )
  );
END;
$$;

CREATE OR REPLACE FUNCTION vifutbolprod.notify_referee_match_assigned() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
DECLARE
  v_recipient_user_id uuid;
  v_home_name text;
  v_away_name text;
  v_tournament_name text;
  v_schedule_text text;
  v_message text;
BEGIN
  IF NEW.referee_id IS NULL THEN
    RETURN NEW;
  END IF;

  IF TG_OP = 'UPDATE' AND OLD.referee_id IS NOT DISTINCT FROM NEW.referee_id THEN
    RETURN NEW;
  END IF;

  SELECT user_account_id
  INTO v_recipient_user_id
  FROM vifutbolprod.match_referees
  WHERE id = NEW.referee_id
  LIMIT 1;

  IF v_recipient_user_id IS NULL THEN
    RETURN NEW;
  END IF;

  SELECT t.name INTO v_home_name
  FROM vifutbolprod.tournament_teams tt
  JOIN vifutbolprod.teams t ON t.id = tt.team_id
  WHERE tt.id = NEW.home_tournament_team_id
  LIMIT 1;

  SELECT t.name INTO v_away_name
  FROM vifutbolprod.tournament_teams tt
  JOIN vifutbolprod.teams t ON t.id = tt.team_id
  WHERE tt.id = NEW.away_tournament_team_id
  LIMIT 1;

  SELECT name INTO v_tournament_name
  FROM vifutbolprod.tournaments
  WHERE id = NEW.tournament_id
  LIMIT 1;

  IF NEW.scheduled_at IS NOT NULL THEN
    v_schedule_text := to_char(
      NEW.scheduled_at AT TIME ZONE 'America/Bogota',
      'DD/MM/YYYY HH12:MI AM'
    );
  ELSE
    v_schedule_text := 'Fecha por definir';
  END IF;

  v_message :=
    COALESCE(NULLIF(trim(v_home_name), ''), 'Equipo Local')
    || ' vs '
    || COALESCE(NULLIF(trim(v_away_name), ''), 'Equipo Visitante')
    || COALESCE(' · ' || NULLIF(trim(v_tournament_name), ''), '')
    || ' · '
    || v_schedule_text
    || COALESCE(' · ' || NULLIF(trim(NEW.pitch_name), ''), '');

  INSERT INTO vifutbolprod.match_live_alerts (
    id,
    match_id,
    tournament_id,
    recipient_user_id,
    alert_type,
    title,
    message,
    alert_timestamp,
    is_read,
    updated_at
  )
  VALUES (
    gen_random_uuid(),
    NEW.id,
    NEW.tournament_id,
    v_recipient_user_id,
    'refereeMatchAssigned',
    'Nuevo partido asignado',
    v_message,
    timezone('utc', now()),
    false,
    timezone('utc', now())
  );

  RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION vifutbolprod.respond_team_join_request(p_request_id uuid, p_accept boolean) RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
DECLARE
  v_req vifutbolprod.team_join_requests%ROWTYPE;
  v_player_account vifutbolprod.user_accounts%ROWTYPE;
  v_player_id uuid;
  v_clean_doc text;
  v_norm_doc text;
BEGIN
  SELECT * INTO v_req
  FROM vifutbolprod.team_join_requests
  WHERE id = p_request_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'REQUEST_NOT_FOUND' USING ERRCODE = 'P0002';
  END IF;

  IF v_req.player_account_id <> (SELECT vifutbolprod.current_user_account_id()) THEN
    RAISE EXCEPTION 'UNAUTHORIZED' USING ERRCODE = '42501';
  END IF;

  IF v_req.status <> 'pending' THEN
    RAISE EXCEPTION 'REQUEST_NOT_PENDING' USING ERRCODE = 'P0003';
  END IF;

  IF NOT p_accept THEN
    UPDATE vifutbolprod.team_join_requests
    SET status = 'rejected', updated_at = timezone('utc', now())
    WHERE id = p_request_id;

    RETURN jsonb_build_object(
      'id', p_request_id,
      'status', 'rejected'
    );
  END IF;

  -- Player accepted
  SELECT * INTO v_player_account
  FROM vifutbolprod.user_accounts
  WHERE id = v_req.player_account_id;

  v_clean_doc := COALESCE(NULLIF(trim(v_player_account.document_id), ''), 'DOC-' || substring(v_player_account.id::text from 1 for 8));
  v_norm_doc := COALESCE(NULLIF(trim(v_player_account.normalized_document_id), ''), regexp_replace(upper(v_clean_doc), '[^A-Z0-9]', '', 'g'));

  -- Check if shirt_number is already taken in the target team
  IF v_req.tournament_team_id IS NOT NULL THEN
    IF EXISTS (
      SELECT 1 FROM vifutbolprod.players
      WHERE tournament_team_id = v_req.tournament_team_id
        AND shirt_number = v_req.shirt_number
    ) THEN
      RAISE EXCEPTION 'SHIRT_NUMBER_ALREADY_TAKEN' USING ERRCODE = 'P0004';
    END IF;
  END IF;

  -- Upsert player into vifutbolprod.players
  INSERT INTO vifutbolprod.players (
    tournament_team_id,
    tournament_id,
    user_account_id,
    full_name,
    document_id,
    normalized_document_id,
    shirt_number,
    position,
    phone,
    is_eligible
  ) VALUES (
    v_req.tournament_team_id,
    (SELECT tournament_id FROM vifutbolprod.tournament_teams WHERE id = v_req.tournament_team_id),
    v_req.player_account_id,
    v_player_account.full_name,
    v_clean_doc,
    v_norm_doc,
    v_req.shirt_number,
    v_req.position,
    v_player_account.phone,
    true
  )
  RETURNING id INTO v_player_id;

  UPDATE vifutbolprod.team_join_requests
  SET status = 'accepted', updated_at = timezone('utc', now())
  WHERE id = p_request_id;

  RETURN jsonb_build_object(
    'id', p_request_id,
    'status', 'accepted',
    'player_id', v_player_id
  );
END;
$$;

CREATE OR REPLACE FUNCTION vifutbolprod.search_registered_players(p_query text DEFAULT ''::text) RETURNS TABLE(user_account_id uuid, full_name text, document_id text, normalized_document_id text)
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
DECLARE
  v_norm_query text;
BEGIN
  IF NOT (SELECT vifutbolprod.current_user_has_role(ARRAY['coach', 'organizer'])) THEN
    RAISE EXCEPTION 'UNAUTHORIZED' USING ERRCODE = '42501';
  END IF;

  v_norm_query := trim(lower(COALESCE(p_query, '')));

  RETURN QUERY
  SELECT
    ua.id AS user_account_id,
    ua.full_name,
    COALESCE(ua.document_id, '') AS document_id,
    COALESCE(ua.normalized_document_id, '') AS normalized_document_id
  FROM vifutbolprod.user_accounts ua
  WHERE ('player' = ANY(ua.authorized_roles) OR ua.active_role = 'player')
    AND (
      v_norm_query = ''
      OR lower(ua.full_name) LIKE '%' || v_norm_query || '%'
      OR lower(COALESCE(ua.document_id, '')) LIKE '%' || v_norm_query || '%'
      OR lower(COALESCE(ua.normalized_document_id, '')) LIKE '%' || v_norm_query || '%'
    )
  ORDER BY ua.full_name ASC
  LIMIT 50;
END;
$$;

CREATE OR REPLACE FUNCTION vifutbolprod.set_updated_at() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO ''
    AS $$
BEGIN
  NEW.updated_at := timezone('utc', now());
  RETURN NEW;
END;
$$;


SET default_tablespace = '';

SET default_table_access_method = heap;

-- Controlled EXECUTE grants matching DEV least-privilege posture
REVOKE ALL ON FUNCTION vifutbolprod.set_updated_at() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION vifutbolprod.notify_referee_match_assigned() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION vifutbolprod.handle_new_auth_user() FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION vifutbolprod.current_user_account_id() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION vifutbolprod.current_user_account_id() TO authenticated, service_role;

REVOKE ALL ON FUNCTION vifutbolprod.current_user_has_role(text[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION vifutbolprod.current_user_has_role(text[]) TO authenticated, service_role;

REVOKE ALL ON FUNCTION vifutbolprod.is_assigned_referee_for_match(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION vifutbolprod.is_assigned_referee_for_match(uuid) TO authenticated, service_role;

REVOKE ALL ON FUNCTION vifutbolprod.delete_my_account() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION vifutbolprod.delete_my_account() TO authenticated, service_role;

REVOKE ALL ON FUNCTION vifutbolprod.respond_team_join_request(uuid, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION vifutbolprod.respond_team_join_request(uuid, boolean) TO authenticated, service_role;

REVOKE ALL ON FUNCTION vifutbolprod.search_registered_players(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION vifutbolprod.search_registered_players(text) TO authenticated, service_role;

REVOKE ALL ON FUNCTION vifutbolprod.get_player_dossier(uuid, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION vifutbolprod.get_player_dossier(uuid, text) TO anon, authenticated, service_role;

REVOKE ALL ON FUNCTION vifutbolprod.complete_role_profile(
  text, text[], boolean, text, text, text, text, text, text, text, text, text, text,
  text, text, text, text, text, date, text, text, text, text, text[], text, text, text, text
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION vifutbolprod.complete_role_profile(
  text, text[], boolean, text, text, text, text, text, text, text, text, text, text,
  text, text, text, text, text, date, text, text, text, text, text[], text, text, text, text
) TO authenticated, service_role;

-- 21 Table triggers on vifutbolprod
DROP TRIGGER IF EXISTS trg_digital_match_reports_updated_at ON vifutbolprod.digital_match_reports;
CREATE TRIGGER trg_digital_match_reports_updated_at BEFORE UPDATE ON vifutbolprod.digital_match_reports FOR EACH ROW EXECUTE FUNCTION vifutbolprod.set_updated_at();

DROP TRIGGER IF EXISTS trg_fan_favorite_teams_updated_at ON vifutbolprod.fan_favorite_teams;
CREATE TRIGGER trg_fan_favorite_teams_updated_at BEFORE UPDATE ON vifutbolprod.fan_favorite_teams FOR EACH ROW EXECUTE FUNCTION vifutbolprod.set_updated_at();

DROP TRIGGER IF EXISTS trg_fan_favorites_updated_at ON vifutbolprod.fan_favorites;
CREATE TRIGGER trg_fan_favorites_updated_at BEFORE UPDATE ON vifutbolprod.fan_favorites FOR EACH ROW EXECUTE FUNCTION vifutbolprod.set_updated_at();

DROP TRIGGER IF EXISTS trg_match_events_updated_at ON vifutbolprod.match_events;
CREATE TRIGGER trg_match_events_updated_at BEFORE UPDATE ON vifutbolprod.match_events FOR EACH ROW EXECUTE FUNCTION vifutbolprod.set_updated_at();

DROP TRIGGER IF EXISTS trg_match_lineup_convocations_updated_at ON vifutbolprod.match_lineup_convocations;
CREATE TRIGGER trg_match_lineup_convocations_updated_at BEFORE UPDATE ON vifutbolprod.match_lineup_convocations FOR EACH ROW EXECUTE FUNCTION vifutbolprod.set_updated_at();

DROP TRIGGER IF EXISTS trg_match_live_alerts_updated_at ON vifutbolprod.match_live_alerts;
CREATE TRIGGER trg_match_live_alerts_updated_at BEFORE UPDATE ON vifutbolprod.match_live_alerts FOR EACH ROW EXECUTE FUNCTION vifutbolprod.set_updated_at();

DROP TRIGGER IF EXISTS trg_match_referees_updated_at ON vifutbolprod.match_referees;
CREATE TRIGGER trg_match_referees_updated_at BEFORE UPDATE ON vifutbolprod.match_referees FOR EACH ROW EXECUTE FUNCTION vifutbolprod.set_updated_at();

DROP TRIGGER IF EXISTS trg_matches_updated_at ON vifutbolprod.matches;
CREATE TRIGGER trg_matches_updated_at BEFORE UPDATE ON vifutbolprod.matches FOR EACH ROW EXECUTE FUNCTION vifutbolprod.set_updated_at();

DROP TRIGGER IF EXISTS trg_notify_referee_match_assigned ON vifutbolprod.matches;
CREATE TRIGGER trg_notify_referee_match_assigned AFTER INSERT OR UPDATE OF referee_id ON vifutbolprod.matches FOR EACH ROW EXECUTE FUNCTION vifutbolprod.notify_referee_match_assigned();

DROP TRIGGER IF EXISTS trg_player_internal_trackings_updated_at ON vifutbolprod.player_internal_trackings;
CREATE TRIGGER trg_player_internal_trackings_updated_at BEFORE UPDATE ON vifutbolprod.player_internal_trackings FOR EACH ROW EXECUTE FUNCTION vifutbolprod.set_updated_at();

DROP TRIGGER IF EXISTS trg_players_updated_at ON vifutbolprod.players;
CREATE TRIGGER trg_players_updated_at BEFORE UPDATE ON vifutbolprod.players FOR EACH ROW EXECUTE FUNCTION vifutbolprod.set_updated_at();

DROP TRIGGER IF EXISTS trg_rule_audit_entries_updated_at ON vifutbolprod.rule_audit_entries;
CREATE TRIGGER trg_rule_audit_entries_updated_at BEFORE UPDATE ON vifutbolprod.rule_audit_entries FOR EACH ROW EXECUTE FUNCTION vifutbolprod.set_updated_at();

DROP TRIGGER IF EXISTS trg_season_honor_rolls_updated_at ON vifutbolprod.season_honor_rolls;
CREATE TRIGGER trg_season_honor_rolls_updated_at BEFORE UPDATE ON vifutbolprod.season_honor_rolls FOR EACH ROW EXECUTE FUNCTION vifutbolprod.set_updated_at();

DROP TRIGGER IF EXISTS trg_sports_venues_updated_at ON vifutbolprod.sports_venues;
CREATE TRIGGER trg_sports_venues_updated_at BEFORE UPDATE ON vifutbolprod.sports_venues FOR EACH ROW EXECUTE FUNCTION vifutbolprod.set_updated_at();

DROP TRIGGER IF EXISTS trg_team_join_requests_updated_at ON vifutbolprod.team_join_requests;
CREATE TRIGGER trg_team_join_requests_updated_at BEFORE UPDATE ON vifutbolprod.team_join_requests FOR EACH ROW EXECUTE FUNCTION vifutbolprod.set_updated_at();

DROP TRIGGER IF EXISTS trg_teams_updated_at ON vifutbolprod.teams;
CREATE TRIGGER trg_teams_updated_at BEFORE UPDATE ON vifutbolprod.teams FOR EACH ROW EXECUTE FUNCTION vifutbolprod.set_updated_at();

DROP TRIGGER IF EXISTS trg_tournament_news_updated_at ON vifutbolprod.tournament_news;
CREATE TRIGGER trg_tournament_news_updated_at BEFORE UPDATE ON vifutbolprod.tournament_news FOR EACH ROW EXECUTE FUNCTION vifutbolprod.set_updated_at();

DROP TRIGGER IF EXISTS trg_tournament_teams_updated_at ON vifutbolprod.tournament_teams;
CREATE TRIGGER trg_tournament_teams_updated_at BEFORE UPDATE ON vifutbolprod.tournament_teams FOR EACH ROW EXECUTE FUNCTION vifutbolprod.set_updated_at();

DROP TRIGGER IF EXISTS trg_tournaments_updated_at ON vifutbolprod.tournaments;
CREATE TRIGGER trg_tournaments_updated_at BEFORE UPDATE ON vifutbolprod.tournaments FOR EACH ROW EXECUTE FUNCTION vifutbolprod.set_updated_at();

DROP TRIGGER IF EXISTS trg_user_accounts_updated_at ON vifutbolprod.user_accounts;
CREATE TRIGGER trg_user_accounts_updated_at BEFORE UPDATE ON vifutbolprod.user_accounts FOR EACH ROW EXECUTE FUNCTION vifutbolprod.set_updated_at();

DROP TRIGGER IF EXISTS trg_venue_pitches_updated_at ON vifutbolprod.venue_pitches;
CREATE TRIGGER trg_venue_pitches_updated_at BEFORE UPDATE ON vifutbolprod.venue_pitches FOR EACH ROW EXECUTE FUNCTION vifutbolprod.set_updated_at();

-- Auth trigger isolated strictly to metadata target_schema = 'vifutbolprod'
DROP TRIGGER IF EXISTS on_auth_user_created_vifutbolprod ON auth.users;
CREATE TRIGGER on_auth_user_created_vifutbolprod
  AFTER INSERT ON auth.users
  FOR EACH ROW
  EXECUTE FUNCTION vifutbolprod.handle_new_auth_user();
