# Implementation Plan: Captura y Subida de Foto de Avatar del Organizador y Visualización en Perfil (HU 29.4)

**Branch**: `072-organizer-avatar-profile` | **Date**: 2026-11-30 | **Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/072-organizer-avatar-profile/spec.md)

**Input**: Feature specification from `/specs/072-organizer-avatar-profile/spec.md`

## Summary

Add organizer avatar photo capture/selection, real-time circular preview, validation (JPG/PNG/WebP, `<= 5 MB`), permission/offline resilience, and cloud upload (`uploadPlayerAvatar` with cache-busting `?t=<ms>`) inside `OrganizerPersonalDataScreen`; persist `photo_url` atomically in both `vifutboldev.user_accounts` and `vifutboldev.organizer_profiles` via SQL migration `202611300002_organizer_profile_avatar_photo_url.sql`; fix `SupabaseAuthRepository.fetchRoleProfileDetails` to hydrate `organizer_profiles.photo_url` cleanly; and display the circular avatar reactively in `OrganizerPersonalDataSummaryScreen` and `ProfileTabView` while keeping avatar optional for HU 29.1/HU 29.2 completeness.

## Technical Context

**Language/Version**: Dart `>=3.0.0` / Flutter `3.x`, PostgreSQL PL/pgSQL (`vifutboldev`)  
**Primary Dependencies**: `flutter_riverpod`, `material_ui`, `image_picker`, `supabase_flutter`, `flutter_localizations` — zero new external packages  
**Storage**: Supabase Storage `player-avatars` bucket (`$userId/avatar.jpg` with owner-only RLS, public read, `?t=<ms>` cache-buster) + PostgreSQL `vifutboldev.organizer_profiles.photo_url` & `vifutboldev.user_accounts.photo_url` + local offline auth cache  
**Testing**: `flutter_test` + `mocktail` (unit & widget tests including `320×640` at `TextScaler.linear(1.3)`) + live SQL schema verification on `supabase-db`  
**Target Platform**: Android & iOS mobile app + Supabase PostgreSQL (`vifutboldev`)  
**Project Type**: Mobile Flutter app using Clean Architecture + Supabase migrations  
**Performance Goals**: Immediate local circular preview upon pick; cache-busted public URL updates without stale avatar display  
**Constraints**: All code/tests/migrations in English; all visible text in Spanish via `l10n`; zero overflow on `320×640` at `130%` text scaling; avatar remains optional for organizer profile completeness  
**Scale/Scope**: 1 SQL migration, 1 ARB update, 1 repository hydration update, 2 UI screens updated + `ProfileTabView` verified, comprehensive unit & widget tests

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Status | Pre- & Post-Design Compliance Notes |
| --- | --- | --- |
| **I. La Spec Manda (Spec-Driven Development)** | PASS | Covers all FR-001..FR-009 and SC-001..SC-005 from [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/072-organizer-avatar-profile/spec.md); respects HU 29.1/29.2 optional-avatar assumption. |
| **II. Integridad de Datos y Fuente de Verdad Transparente** | PASS | `202611300002_organizer_profile_avatar_photo_url.sql` updates `user_accounts.photo_url` and `organizer_profiles.photo_url` atomically inside `complete_role_profile`; `fetchRoleProfileDetails` preserves `organizer_profiles.photo_url`. |
| **III. Pruebas Automatizadas como Puerta de Calidad** | PASS | Covers storage upload trigger, validation errors, permission denial, offline fallback, `ProfileTabView`, `OrganizerPersonalDataSummaryScreen`, and `320×640` @ `1.3x`. |
| **IV. Arquitectura Limpia y Separación de Responsabilidades** | PASS | Storage upload lives in `DocumentStorageRepository`; hydration in `SupabaseAuthRepository`; presentation widgets stay decoupled behind providers/test seams (`avatarPickerOverride`). |
| **V. Segregación de Roles y Fidelidad al Sistema de Diseño** | PASS | Scoped to `UserRole.organizer` form & summary + reactive `ProfileTabView`; uses KickPulse tokens (`KickPulseColors`, `KickPulseTypography`, `KickPulseRadiiSpacing`, `KickPulseCard`) and owner-scoped Storage RLS. |
| **VI. Convenciones de Idioma y Nomenclatura** | PASS | All identifiers, filenames, SQL, and tests in English; 100% of visible UI text and validation errors in Spanish via `lib/l10n/app_es.arb`. |
| **VII. Resiliencia y Experiencia Móvil** | PASS | Offline local `FileImage` continuity, OS permission denial banner with Open Settings, `onBackgroundImageError` icon fallback, `Wrap` layout at `320×640` & `1.3x` text scale. |

*Post-Design Re-check*: All Phase 1 design artifacts (`research.md`, `data-model.md`, `contracts/organizer-avatar-profile-contract.md`, `quickstart.md`) pass all 7 constitutional gates.

## Project Structure

### Documentation (this feature)

```text
specs/072-organizer-avatar-profile/
├── spec.md                                           # Feature specification (HU 29.4)
├── checklists/
│   └── requirements.md                               # Spec quality checklist (16/16)
├── plan.md                                           # This implementation plan
├── research.md                                       # Phase 0 architectural & schema decisions
├── data-model.md                                     # Phase 1 DB schema, validation rules & transitions
├── contracts/
│   └── organizer-avatar-profile-contract.md          # Phase 1 SQL, UI keys, constructor & l10n contracts
└── quickstart.md                                     # Phase 1 validation & test execution guide
```

### Source Code & Migrations (repository root)

```text
supabase/migrations/
└── 202611300002_organizer_profile_avatar_photo_url.sql   # NEW: add organizer_profiles.photo_url + update complete_role_profile

lib/
├── l10n/
│   ├── app_es.arb                                        # Add 9 Spanish organizer avatar localization keys
│   ├── app_localizations.dart                            # Regenerated via flutter gen-l10n
│   └── app_localizations_es.dart                         # Regenerated via flutter gen-l10n
├── infrastructure/auth/
│   └── supabase_auth_repository.dart                     # Select & merge organizer_profiles.photo_url
└── presentation/shell/tabs/
    ├── organizer_personal_data_screen.dart               # Add avatar picker card, validation, permission banner & upload on save
    ├── organizer_personal_data_summary_screen.dart       # Render circular organizer avatar & organization in header
    └── profile_tab_view.dart                             # Audited: already renders user.photoUrl reactively in _buildUserAvatar

test/
├── widget/
│   ├── organizer_personal_data_screen_test.dart          # Extend with avatar preview, upload, permission & validation coverage
│   ├── organizer_personal_data_summary_screen_test.dart  # Extend with summary avatar display & fallback coverage
│   └── organizer_avatar_profile_test.dart                # NEW: end-to-end ProfileTabView, Summary, offline fallback & 320x640 @ 1.3x tests
└── unit/infrastructure/
    └── supabase_auth_repository_profile_test.dart        # Or new unit check for organizer photo_url hydration if needed
```

**Structure Decision**: Clean Architecture Flutter layout + `supabase/migrations/`, reusing existing `DocumentStorageRepository.uploadPlayerAvatar`, `ProfileTabView._buildUserAvatar`, and `RefereePersonalDataScreen`'s proven avatar capture pattern.

## Complexity Tracking

No Constitution violations or complexity exceptions required.
