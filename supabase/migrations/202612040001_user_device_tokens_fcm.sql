-- =============================================================================
-- HU 32.1 - Migration: FCM User Device Tokens Table, Owner RLS & Upsert RPC
-- Target schemas: vifutboldev and vifutbolprod (idempotent)
-- =============================================================================

BEGIN;

DO $$
DECLARE
  target_schema text;
  schemas text[] := ARRAY['vifutboldev', 'vifutbolprod'];
BEGIN
  FOREACH target_schema IN ARRAY schemas
  LOOP
    IF EXISTS (
      SELECT 1
      FROM information_schema.schemata
      WHERE schema_name = target_schema
    ) THEN
      -- 1. Create <schema>.user_device_tokens with cascade delete on user_accounts
      EXECUTE format($sql$
        CREATE TABLE IF NOT EXISTS %I.user_device_tokens (
          id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
          user_account_id uuid NOT NULL REFERENCES %I.user_accounts(id) ON DELETE CASCADE,
          token text NOT NULL UNIQUE CHECK (char_length(trim(token)) > 0),
          platform text NOT NULL CHECK (platform IN ('android', 'ios', 'web')),
          created_at timestamptz NOT NULL DEFAULT timezone('utc', now()),
          updated_at timestamptz NOT NULL DEFAULT timezone('utc', now())
        );
      $sql$, target_schema, target_schema);

      EXECUTE format($sql$
        CREATE INDEX IF NOT EXISTS idx_user_device_tokens_user_updated
          ON %I.user_device_tokens (user_account_id, updated_at DESC);
      $sql$, target_schema);

      -- 2. Reuse schema updated_at trigger helper
      IF EXISTS (
        SELECT 1
        FROM pg_proc p
        JOIN pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = target_schema
          AND p.proname = 'set_updated_at'
      ) THEN
        EXECUTE format($sql$
          DROP TRIGGER IF EXISTS trg_user_device_tokens_updated_at ON %I.user_device_tokens;
          CREATE TRIGGER trg_user_device_tokens_updated_at
            BEFORE UPDATE ON %I.user_device_tokens
            FOR EACH ROW EXECUTE FUNCTION %I.set_updated_at();
        $sql$, target_schema, target_schema, target_schema);
      END IF;

      -- 3. Least-privilege grants & strict owner-only RLS policies
      EXECUTE format(
        'REVOKE ALL ON %I.user_device_tokens FROM PUBLIC, anon, authenticated;',
        target_schema
      );
      EXECUTE format(
        'GRANT ALL ON %I.user_device_tokens TO service_role;',
        target_schema
      );
      EXECUTE format(
        'GRANT SELECT, INSERT, UPDATE, DELETE ON %I.user_device_tokens TO authenticated;',
        target_schema
      );

      EXECUTE format(
        'ALTER TABLE %I.user_device_tokens ENABLE ROW LEVEL SECURITY;',
        target_schema
      );

      EXECUTE format(
        'DROP POLICY IF EXISTS user_device_tokens_select_owner ON %I.user_device_tokens;',
        target_schema
      );
      EXECUTE format($sql$
        CREATE POLICY user_device_tokens_select_owner
          ON %I.user_device_tokens
          FOR SELECT
          TO authenticated
          USING (
            user_account_id = (SELECT %I.current_user_account_id())
          );
      $sql$, target_schema, target_schema);

      EXECUTE format(
        'DROP POLICY IF EXISTS user_device_tokens_insert_owner ON %I.user_device_tokens;',
        target_schema
      );
      EXECUTE format($sql$
        CREATE POLICY user_device_tokens_insert_owner
          ON %I.user_device_tokens
          FOR INSERT
          TO authenticated
          WITH CHECK (
            user_account_id = (SELECT %I.current_user_account_id())
          );
      $sql$, target_schema, target_schema);

      EXECUTE format(
        'DROP POLICY IF EXISTS user_device_tokens_update_owner ON %I.user_device_tokens;',
        target_schema
      );
      EXECUTE format($sql$
        CREATE POLICY user_device_tokens_update_owner
          ON %I.user_device_tokens
          FOR UPDATE
          TO authenticated
          USING (
            user_account_id = (SELECT %I.current_user_account_id())
          )
          WITH CHECK (
            user_account_id = (SELECT %I.current_user_account_id())
          );
      $sql$, target_schema, target_schema, target_schema);

      EXECUTE format(
        'DROP POLICY IF EXISTS user_device_tokens_delete_owner ON %I.user_device_tokens;',
        target_schema
      );
      EXECUTE format($sql$
        CREATE POLICY user_device_tokens_delete_owner
          ON %I.user_device_tokens
          FOR DELETE
          TO authenticated
          USING (
            user_account_id = (SELECT %I.current_user_account_id())
          );
      $sql$, target_schema, target_schema);

      -- 4. Atomic ownership transfer RPC for shared-device account switches
      EXECUTE format($sql$
        CREATE OR REPLACE FUNCTION %I.upsert_user_device_token(
          p_token text,
          p_platform text DEFAULT 'android'
        )
        RETURNS void
        LANGUAGE plpgsql
        SECURITY DEFINER
        SET search_path = %I, public
        AS $fn$
        DECLARE
          v_account_id uuid;
          v_clean_token text;
          v_clean_platform text;
        BEGIN
          v_account_id := %I.current_user_account_id();
          IF v_account_id IS NULL THEN
            RAISE EXCEPTION 'Authenticated user account is required';
          END IF;

          v_clean_token := trim(COALESCE(p_token, ''));
          IF char_length(v_clean_token) = 0 THEN
            RAISE EXCEPTION 'Push token cannot be empty';
          END IF;

          v_clean_platform := lower(trim(COALESCE(p_platform, 'android')));
          IF v_clean_platform NOT IN ('android', 'ios', 'web') THEN
            RAISE EXCEPTION 'Unsupported push platform: %%', v_clean_platform;
          END IF;

          INSERT INTO %I.user_device_tokens (user_account_id, token, platform)
          VALUES (v_account_id, v_clean_token, v_clean_platform)
          ON CONFLICT (token) DO UPDATE
            SET user_account_id = EXCLUDED.user_account_id,
                platform = EXCLUDED.platform,
                updated_at = timezone('utc', now());
        END;
        $fn$;
      $sql$, target_schema, target_schema, target_schema, target_schema);

      EXECUTE format(
        'REVOKE ALL ON FUNCTION %I.upsert_user_device_token(text, text) FROM PUBLIC, anon;',
        target_schema
      );
      EXECUTE format(
        'GRANT EXECUTE ON FUNCTION %I.upsert_user_device_token(text, text) TO authenticated, service_role;',
        target_schema
      );
    END IF;
  END LOOP;
END
$$;

COMMIT;
