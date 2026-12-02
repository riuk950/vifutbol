-- =============================================================================
-- HU 30.2 - Migration: Unified Team Favorites Support & Legacy Backfill
-- Target schema: vifutboldev
-- Idempotent: safe to run repeatedly
-- =============================================================================

BEGIN;

-- 1. Drop any pre-existing target_type CHECK constraint and allow 'team'
DO $$
DECLARE
  v_constraint_name text;
BEGIN
  FOR v_constraint_name IN
    SELECT con.conname
    FROM pg_constraint con
    JOIN pg_class rel ON rel.oid = con.conrelid
    JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace
    WHERE nsp.nspname = 'vifutboldev'
      AND rel.relname = 'fan_favorites'
      AND con.contype = 'c'
      AND pg_get_constraintdef(con.oid) LIKE '%target_type%'
  LOOP
    EXECUTE format(
      'ALTER TABLE vifutboldev.fan_favorites DROP CONSTRAINT IF EXISTS %I',
      v_constraint_name
    );
  END LOOP;
END
$$;

ALTER TABLE IF EXISTS vifutboldev.fan_favorites
  ADD CONSTRAINT fan_favorites_target_type_check
  CHECK (target_type IN ('competition', 'team', 'player'));

-- 2. Idempotent backfill of legacy tournament-scoped fan_favorite_teams
--    Preserves fan_favorite_teams untouched for match-alert subscriptions.
INSERT INTO vifutboldev.fan_favorites (
  user_account_id,
  target_type,
  target_id,
  target_name,
  target_subtitle,
  target_avatar_url,
  created_at,
  updated_at
)
SELECT DISTINCT ON (fft.user_id, fft.team_id)
  fft.user_id,
  'team',
  fft.team_id::text,
  fft.team_name,
  NULLIF(trim(t.short_code), ''),
  NULLIF(trim(t.crest_url), ''),
  COALESCE(fft.created_at, timezone('utc', now())),
  COALESCE(fft.updated_at, timezone('utc', now()))
FROM vifutboldev.fan_favorite_teams fft
INNER JOIN vifutboldev.user_accounts ua ON ua.id = fft.user_id
LEFT JOIN vifutboldev.teams t ON t.id = fft.team_id
WHERE char_length(trim(fft.team_id::text)) > 0
  AND char_length(trim(fft.team_name)) > 0
ORDER BY fft.user_id, fft.team_id, fft.created_at DESC
ON CONFLICT (user_account_id, target_type, target_id) DO NOTHING;

COMMIT;

NOTIFY pgrst, 'reload schema';
