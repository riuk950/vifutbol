-- =============================================================================
-- HU 31.1 - Read-Only Parity & Clean-Start Verification Script for vifutbolprod
-- Usage: psql -v ON_ERROR_STOP=1 -f supabase/prod/verify_vifutbolprod.sql
-- =============================================================================

DO $$
DECLARE
  v_prod_tables integer;
  v_dev_tables integer;
  v_missing_tables text;
  v_unprotected_tables integer;
  v_prod_policies integer;
  v_dev_policies integer;
  v_prod_functions integer;
  v_prod_table_triggers integer;
  v_auth_triggers integer;
  v_prod_buckets integer;
  v_prod_storage_policies integer;
  v_cross_refs integer;
  v_row_count bigint;
  v_total_rows bigint := 0;
  v_tbl text;
BEGIN
  -- 1. Schema & exact 23-table parity vs vifutboldev
  SELECT count(*) INTO v_prod_tables FROM pg_tables WHERE schemaname = 'vifutbolprod';
  SELECT count(*) INTO v_dev_tables FROM pg_tables WHERE schemaname = 'vifutboldev';

  SELECT string_agg(d.tablename, ', ' ORDER BY d.tablename)
  INTO v_missing_tables
  FROM pg_tables d
  LEFT JOIN pg_tables p
    ON p.schemaname = 'vifutbolprod' AND p.tablename = d.tablename
  WHERE d.schemaname = 'vifutboldev' AND p.tablename IS NULL;

  IF v_prod_tables <> 23 OR v_prod_tables <> v_dev_tables OR v_missing_tables IS NOT NULL THEN
    RAISE EXCEPTION 'PARITY_FAILURE_TABLES: prod=%, dev=%, missing=%',
      v_prod_tables, v_dev_tables, COALESCE(v_missing_tables, 'none');
  END IF;

  -- 2. 100% RLS enabled
  SELECT count(*) INTO v_unprotected_tables
  FROM pg_tables
  WHERE schemaname = 'vifutbolprod' AND rowsecurity = false;

  IF v_unprotected_tables <> 0 THEN
    RAISE EXCEPTION 'RLS_DISABLED_ON_TABLES: count=%', v_unprotected_tables;
  END IF;

  -- 3. RLS policies count parity (90)
  SELECT count(*) INTO v_prod_policies FROM pg_policies WHERE schemaname = 'vifutbolprod';
  SELECT count(*) INTO v_dev_policies FROM pg_policies WHERE schemaname = 'vifutboldev';

  IF v_prod_policies <> 90 OR v_prod_policies <> v_dev_policies THEN
    RAISE EXCEPTION 'PARITY_FAILURE_POLICIES: prod=%, dev=%', v_prod_policies, v_dev_policies;
  END IF;

  -- 4. 11 canonical functions in vifutbolprod
  SELECT count(*) INTO v_prod_functions
  FROM pg_proc p
  JOIN pg_namespace n ON n.oid = p.pronamespace
  WHERE n.nspname = 'vifutbolprod';

  IF v_prod_functions <> 11 THEN
    RAISE EXCEPTION 'PARITY_FAILURE_FUNCTIONS: expected=11, actual=%', v_prod_functions;
  END IF;

  -- 5. Triggers: 21 table triggers + 1 auth.users trigger (and 1 DEV guard trigger on auth.users)
  SELECT count(*) INTO v_prod_table_triggers
  FROM pg_trigger t
  JOIN pg_proc p ON p.oid = t.tgfoid
  JOIN pg_namespace n ON n.oid = p.pronamespace
  WHERE n.nspname = 'vifutbolprod'
    AND NOT t.tgisinternal
    AND t.tgrelid <> 'auth.users'::regclass;

  SELECT count(*) INTO v_auth_triggers
  FROM pg_trigger t
  WHERE t.tgrelid = 'auth.users'::regclass
    AND NOT t.tgisinternal
    AND t.tgname IN ('on_auth_user_created_vifutboldev', 'on_auth_user_created_vifutbolprod');

  IF v_prod_table_triggers <> 21 OR v_auth_triggers <> 2 THEN
    RAISE EXCEPTION 'PARITY_FAILURE_TRIGGERS: table_triggers=%, auth_triggers=%',
      v_prod_table_triggers, v_auth_triggers;
  END IF;

  -- 6. Zero hardcoded 'vifutboldev' references inside vifutbolprod functions or policies
  SELECT count(*) INTO v_cross_refs
  FROM pg_proc p
  JOIN pg_namespace n ON n.oid = p.pronamespace
  WHERE n.nspname = 'vifutbolprod'
    AND p.prokind IN ('f', 'p')
    AND p.prosrc ILIKE '%vifutboldev%';

  IF v_cross_refs <> 0 THEN
    RAISE EXCEPTION 'CROSS_SCHEMA_REFERENCE_IN_FUNCTIONS: count=%', v_cross_refs;
  END IF;

  SELECT count(*) INTO v_cross_refs
  FROM pg_policies
  WHERE schemaname = 'vifutbolprod'
    AND (
      COALESCE(qual, '') ILIKE '%vifutboldev%'
      OR COALESCE(with_check, '') ILIKE '%vifutboldev%'
    );

  IF v_cross_refs <> 0 THEN
    RAISE EXCEPTION 'CROSS_SCHEMA_REFERENCE_IN_POLICIES: count=%', v_cross_refs;
  END IF;

  -- 7. Dedicated PROD Storage buckets & policies
  SELECT count(*) INTO v_prod_buckets
  FROM storage.buckets
  WHERE id IN ('player-avatars-prod', 'player-documents-prod', 'team-crests-prod');

  SELECT count(*) INTO v_prod_storage_policies
  FROM pg_policies
  WHERE schemaname = 'storage'
    AND tablename = 'objects'
    AND policyname IN (
      'player_avatars_prod_public_select',
      'player_avatars_prod_owner_insert',
      'player_avatars_prod_owner_update',
      'player_avatars_prod_owner_delete',
      'player_documents_prod_owner_select',
      'player_documents_prod_organizer_coach_select',
      'player_documents_prod_owner_insert',
      'player_documents_prod_owner_update',
      'player_documents_prod_owner_delete',
      'team_crests_prod_public_select',
      'team_crests_prod_owner_insert',
      'team_crests_prod_owner_update',
      'team_crests_prod_owner_delete'
    );

  IF v_prod_buckets <> 3 OR v_prod_storage_policies <> 13 THEN
    RAISE EXCEPTION 'STORAGE_PARITY_FAILURE: buckets=%, policies=%',
      v_prod_buckets, v_prod_storage_policies;
  END IF;

  -- 8. Clean initial state: 0 rows across all 23 tables in vifutbolprod
  FOR v_tbl IN
    SELECT tablename FROM pg_tables WHERE schemaname = 'vifutbolprod' ORDER BY tablename
  LOOP
    EXECUTE format('SELECT count(*) FROM vifutbolprod.%I', v_tbl) INTO v_row_count;
    v_total_rows := v_total_rows + v_row_count;
  END LOOP;

  IF v_total_rows <> 0 THEN
    RAISE EXCEPTION 'PROD_SCHEMA_NOT_EMPTY: total_rows=%', v_total_rows;
  END IF;

  RAISE NOTICE 'VERIFY_VIFUTBOLPROD_OK: tables=%, policies=%, functions=%, table_triggers=%, auth_triggers=%, buckets=%, storage_policies=%, total_rows=%',
    v_prod_tables, v_prod_policies, v_prod_functions, v_prod_table_triggers, v_auth_triggers, v_prod_buckets, v_prod_storage_policies, v_total_rows;
END $$;
