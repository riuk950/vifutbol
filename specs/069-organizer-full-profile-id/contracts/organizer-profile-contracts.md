# Contracts: Perfil Completo del Organizador (HU 29.1)

**Feature**: `069-organizer-full-profile-id`  
**Date**: 2026-11-30

## 1. Backend RPC Contract (`vifutboldev.complete_role_profile`)

Cuando `p_active_role = 'organizer'`:
- Conserva exactamente los 28 parámetros actuales de `vifutboldev.complete_role_profile(...)`.
- Realiza `UPDATE` atómico en `vifutboldev.user_accounts` (`full_name`, `phone`, `document_id`, `normalized_document_id`, `active_role`, `onboarding_completed`) e `INSERT ... ON CONFLICT (user_account_id) DO UPDATE` en `vifutboldev.organizer_profiles` guardando `organization_name`, `base_city`, `phone`, los 9 campos personales/ubicación y `document_front_url` / `document_back_url`.
- Permite limpiar explícitamente `second_name` y `second_surname` cuando llegan vacíos (`''`), mientras preserva valores existentes cuando el parámetro es `NULL` (usando `CASE WHEN p_second_name IS NULL ...`).
- Hidrata y retorna el payload JSON completo de `role_profile` fusionando `v_organizer_row` con el perfil previo de `user_accounts`.

## 2. Navigation & Profile Routing Contract

- **Rutas nuevas en `AppRouter`**:
  - `/profile/organizer-personal-data` -> `OrganizerPersonalDataScreen`
  - `/profile/organizer-personal-data/summary` -> `OrganizerPersonalDataSummaryScreen`
- **Acceso desde `ProfileTabView`**:
  - Botón "Completar perfil" (cuando `activeRole == UserRole.organizer`) navega a `/profile/organizer-personal-data`.
  - Tarjeta `KickPulseCard` (`Key('profile_organizer_personal_data_tile')`, visible para `UserRole.organizer`) navega a `/profile/organizer-personal-data/summary` si `user.isProfileCompleteForActiveRole == true`, o a `/profile/organizer-personal-data` si es `false`.

## 3. UI & Resilience Contract

- **Escaneo Dual**: Reutiliza `MlkitColombianIdScannerService` mediante botón de escaneo en `OrganizerPersonalDataScreen`, autocompletando documento, nombres, apellidos, fecha de nacimiento, sexo y RH con banner informativo o mensaje recuperable si el escaneo falla.
- **Captura Dual de Cédula**: Reutiliza `IdDocumentCaptureCard` para cara frontal y posterior; al guardar con rutas locales nuevas, sube al almacenamiento privado (`DocumentStorageRepository`) antes de invocar `completeRoleProfile`.
- **Single-Flight Lock**: Mientras `_isSaving == true`, el botón guardar muestra progreso y deshabilita pulsaciones adicionales para garantizar `0` envíos duplicados.
- **Permisos y Offline**: Si cámara/galería deniega permiso o no hay conectividad al subir/guardar, muestra `SnackBar` / banner recuperable en español sin limpiar ningún campo escrito.
- **Pantalla Resumen (`OrganizerPersonalDataSummaryScreen`)**: Muestra identidad completa, edad calculada, datos demográficos, `organizationName` y `baseCity`, miniaturas firmadas con visor `InteractiveViewer` para frente y reverso, y botón "Editar" en AppBar (`Key('organizer_summary_edit_button')`) que navega a `/profile/organizer-personal-data`.
