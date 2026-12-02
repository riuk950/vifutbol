# Quickstart Validation Guide: HU 30.2

**Feature**: `075-guest-favorites-team-following` | **Date**: 2026-12-01

## 1. Prerequisites & Database Migration
1. Apply migration `supabase/migrations/202612010003_fan_favorites_teams_support.sql` to DEV Supabase (`vifutboldev`) via `supabase-db`:
   - Confirm `fan_favorites` `CHECK` constraint allows `('competition', 'team', 'player')`.
   - Confirm idempotent backfill from `vifutboldev.fan_favorite_teams` into `vifutboldev.fan_favorites` succeeds with `0` errors and re-running the migration causes `0` duplicates.
2. Regenerate localizations:
   ```bash
   flutter gen-l10n
   ```

## 2. Static Analysis Gate
```bash
flutter analyze
```
Expected: `No issues found!` (`0` errors, `0` warnings).

## 3. Targeted Automated Verification
Run all HU 30.2 unit and widget tests together:
```bash
flutter test \
  test/domain/entities/fan_favorite_item_test.dart \
  test/application/use_cases/manage_fan_favorites_use_case_test.dart \
  test/application/controllers/fan_entity_favorites_controller_test.dart \
  test/application/controllers/players_directory_controller_test.dart \
  test/infrastructure/sync/hybrid_fan_entity_favorites_repository_test.dart \
  test/presentation/app_shell_widget_test.dart \
  test/presentation/favorites/favorites_tab_view_test.dart \
  test/presentation/favorites/fan_favorite_toggle_button_test.dart \
  test/presentation/shell/fan_profile_completion_screen_test.dart \
  test/presentation/teams/teams_directory_team_favorites_test.dart
```
Expected:
- Visitor / unauthenticated sessions display `Partidos · Favoritos · Noticias · Perfil`, show `favorites_guest_cta_view`, and navigate to `/auth` on CTA tap.
- Authenticated `organizer`, `coach`, `referee`, and `player` hide `Favoritos` (`3` tabs only) and hide follow buttons everywhere.
- Authenticated `UserRole.fan` follows/unfollows autonomous and enrolled teams from directory, detail, and profile suggestions, views circular crests in `FavoritesTabView`, migrates legacy local team favorites without duplicates, and handles offline queueing + cascade deletion cleanly.
- Compact layout assertions at `320×640` with `TextScaler.linear(1.3)` pass with `0` `RenderFlex` overflows.

## 4. Full Regression Suite
```bash
flutter test
```
Expected: `100%` pass rate across the entire repository (`0` failures).
