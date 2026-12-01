# Quickstart Validation Guide: HU 30.1 — Sistema de Favoritos para Aficionado

**Feature Branch**: `074-fan-favorites-profile-tab`  
**Date**: 2026-12-01  
**Spec**: [`spec.md`](spec.md) | **Data Model**: [`data-model.md`](data-model.md) | **Contracts**: [`contracts/fan-favorites-and-profile-contract.md`](contracts/fan-favorites-and-profile-contract.md)

## 1. Prerequisites

- Active branch: `develop`
- Flutter SDK configured and `flutter gen-l10n` available after `lib/l10n/app_es.arb` updates
- Access to DEV PostgreSQL / Supabase container (`supabase-db`, schema `vifutboldev`) for applying and verifying SQL migration `202612010002_fan_favorites_and_profile_avatar.sql`

---

## 2. Automated Verification Commands

### 2.1 Localization & Static Analysis
```bash
flutter gen-l10n
flutter analyze
```
Expected: `No issues found!`.

### 2.2 Targeted Unit & Widget Tests
Run unit tests covering:
- `FanFavoriteItem` entity JSON roundtrip & `UserAccount.isProfileCompleteForActiveRole` for `UserRole.fan` (avatar-only rule)
- `ManageFanFavoritesUseCase` (role gate for guest/non-fan + idempotent follow/unfollow + batch suggestions)
- `HybridFanEntityFavoritesRepository` & `FanEntityFavoritesController` (offline cache fallback + outbox queuing + duplicate tap protection)

Run widget tests covering:
- `test/presentation/app_shell_widget_test.dart`: 4-tab menu `[Partidos, Favoritos, Noticias, Perfil]` visible ONLY for authenticated `UserRole.fan` (3 tabs for Guest Fan and other 4 roles), plus `320×640` @ `1.3x` overflow check
- `FavoritesTabView` widget test: empty state shortcuts, grouped Competitions & Players cards, circular avatar rendering, unfollow action, competition/player navigation (with Fan privacy sanitization), and `320×640` @ `1.3x`
- `FanProfileCompletionScreen` & `ProfileTabView` tests: avatar upload & suggestions flow, empty suggestions handling, unsaved-changes guard, offline error retention, `"Perfil completo"` update, and `320×640` @ `1.3x`
- Competition & Player directories/detail tests: `FanFavoriteToggleButton` visibility/action by role

### 2.3 Full Test Suite
```bash
flutter test
```
Expected: `All tests passed!` with `0` failures or skipped assertions.

---

## 3. Supabase DEV SQL Verification

After applying `supabase/migrations/202612010002_fan_favorites_and_profile_avatar.sql` on `supabase-db`:
1. Verify `vifutboldev.fan_profiles` includes column `photo_url` (`text`).
2. Verify `vifutboldev.fan_favorites` exists with `UNIQUE (user_account_id, target_type, target_id)`, `CHECK (target_type IN ('competition', 'player'))`, and `ON DELETE CASCADE` FK to `vifutboldev.user_accounts(id)`.
3. Inspect `pg_policies` for `vifutboldev.fan_favorites` confirming all 4 `*_owner_fan` policies (`SELECT`, `INSERT`, `UPDATE`, `DELETE`) enforce `current_user_account_id()` and `current_user_has_role(ARRAY['fan'])`.
4. Verify `vifutboldev.complete_role_profile` function signature accepts `p_photo_url` and hydrates `fan_profiles.photo_url`.

---

## 4. End-to-End Manual Validation Scenarios

1. **US1 — Tab "Favoritos" Exclusivity**: Sign in as authenticated Fan -> confirm 4 tabs in order `Partidos · Favoritos · Noticias · Perfil`; check empty state shortcuts; switch/test Guest Fan and Organizer/Coach/Referee/Player sessions confirming only 3 tabs are shown (`Favoritos` absent).
2. **US2 — Fan Avatar & Suggestions**: Open `Completar mi perfil` from Fan `ProfileTabView` -> pick valid avatar photo + optionally check competitions/players -> tap `"Guardar perfil"` -> confirm `"Perfil completo"` and circular avatar in Profile, and selected items listed in `Favoritos`.
3. **US3 — Cross-View Follow & Offline Persistence**: Toggle follow on a competition and a player from Directories/Detail screens -> inspect `Favoritos` -> toggle airplane/offline mode -> restart app -> confirm favorites remain visible -> tap a followed player and verify ID/contact fields remain hidden.
4. **Compact Viewport (`320×640` @ `130%`)**: Verify bottom bar, `Favoritos` tab, and `Completar perfil Aficionado` render with `0` truncated controls or visual overflows.
