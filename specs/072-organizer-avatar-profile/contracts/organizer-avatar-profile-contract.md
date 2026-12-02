# Contract: Organizer Avatar Capture, Upload & Profile Display (HU 29.4)

**Feature Branch**: `072-organizer-avatar-profile` | **Date**: 2026-11-30  
**Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/072-organizer-avatar-profile/spec.md)

## 1. Supabase Migration & Auth Repository Contract

- **Migration file**: `supabase/migrations/202611300002_organizer_profile_avatar_photo_url.sql`
  - Adds `photo_url text` column (`ADD COLUMN IF NOT EXISTS`) to `vifutboldev.organizer_profiles`.
  - Updates `vifutboldev.complete_role_profile` to write `photo_url` into `organizer_profiles` and hydrate `'photo_url'` cleanly for `p_active_role = 'organizer'`.
  - Grants `EXECUTE` to `authenticated, service_role` and runs `NOTIFY pgrst, 'reload schema';`.
- **`SupabaseAuthRepository.fetchRoleProfileDetails`** (`lib/infrastructure/auth/supabase_auth_repository.dart`):
  - Selects `photo_url` from `organizer_profiles`.
  - Resolves `merged['photo_url']` cleanly without overwriting an organizer's `photo_url` with `null` from empty `players` / `match_referees` rows.

---

## 2. Form Contract (`OrganizerPersonalDataScreen`)

**File**: `lib/presentation/shell/tabs/organizer_personal_data_screen.dart`

### Constructor Additions

```dart
const OrganizerPersonalDataScreen({
  super.key,
  this.avatarPickerOverride,
});

/// Optional test seam for simulating camera/gallery avatar selection or permission denials.
final Future<String?> Function(ImageSource source)? avatarPickerOverride;
```

### Widget Keys & Elements

| Component | Key | Behavior |
| --- | --- | --- |
| Live Circular Preview | `ValueKey('organizer_form_profile_avatar')` | `CircleAvatar(radius: 36)` showing `FileImage` -> `NetworkImage` -> fallback `Icons.admin_panel_settings_outlined` |
| Camera Picker Button | `ValueKey('organizer_avatar_camera_button')` | `OutlinedButton.icon` (`l10n.organizerAvatarCameraButton`), wrapped in `Wrap` |
| Gallery Picker Button | `ValueKey('organizer_avatar_gallery_button')` | `OutlinedButton.icon` (`l10n.organizerAvatarGalleryButton`), wrapped in `Wrap` |
| Permission / Validation Banner | `ValueKey('organizer_avatar_permission_banner')` | Shown when camera/gallery permission is denied (with Open Settings CTA) or on format/size/load error |

### Save & Validation Behavior

- Validates extension (`.jpg`, `.jpeg`, `.png`, `.webp`) and size (`<= 5 MB`) immediately on selection; preserves existing `_localAvatarPath` and all form inputs on rejection.
- On `_handleSave`, when `_localAvatarPath` is newly picked locally (non-HTTP/HTTPS path that differs from `_remoteAvatarUrl`), uploads via `storageRepo.uploadPlayerAvatar(userId: userId, localPath: _localAvatarPath!, existingPhotoUrl: _remoteAvatarUrl)`; falls back cleanly to `_localAvatarPath` if `OfflineAuthOperationFailure` occurs on upload.
- Sends `photoUrl: resolvedPhotoUrl` inside `RoleProfileData` to `authControllerProvider.notifier.updateRoleProfile(...)`.

---

## 3. Display Contracts (`OrganizerPersonalDataSummaryScreen` & `ProfileTabView`)

### `OrganizerPersonalDataSummaryScreen` (`lib/presentation/shell/tabs/organizer_personal_data_summary_screen.dart`)

| Component | Key | Behavior |
| --- | --- | --- |
| Summary Header Avatar | `ValueKey('organizer_summary_avatar')` | `CircleAvatar(radius: 36)` rendering `NetworkImage(photo)` or `FileImage(File(photo))` (when local file exists) with `onBackgroundImageError` safe handler and fallback `Icons.admin_panel_settings_outlined` |
| Organization Label in Header | `ValueKey('organizer_summary_organization_name')` | Displays `user.roleProfile?.organizationName` when non-empty in the summary header |
| Edit Button (existing) | `ValueKey('organizer_summary_edit_action')` | Navigates to `/profile/organizer-personal-data` |

### `ProfileTabView` (`lib/presentation/shell/tabs/profile_tab_view.dart`)

- Reactively renders `user?.photoUrl` inside `CircleAvatar(key: const ValueKey('profile_identity_avatar'), ...)` for `UserRole.organizer` whenever `authControllerProvider` updates.

---

## 4. Spanish Localization Contract (`lib/l10n/app_es.arb`)

| ARB Key | Spanish Text |
| --- | --- |
| `organizerAvatarSectionTitle` | `Foto de perfil del organizador` |
| `organizerAvatarSectionSubtitle` | `Opcional. Se mostrará en tu tarjeta de perfil y resumen.` |
| `organizerAvatarCameraButton` | `Tomar foto` |
| `organizerAvatarGalleryButton` | `Seleccionar de galería` |
| `organizerAvatarPermissionDeniedError` | `Permiso de cámara denegado. Habilítalo en la configuración para tomar tu foto.` |
| `organizerAvatarGalleryPermissionDeniedError` | `Permiso de galería denegado. Habilítalo en la configuración para elegir una imagen.` |
| `organizerAvatarLoadError` | `No se pudo cargar la imagen seleccionada. Intenta con otra fotografía.` |
| `organizerAvatarInvalidFormatError` | `Formato no compatible. Selecciona una imagen JPG, PNG o WebP.` |
| `organizerAvatarMaxSizeError` | `La imagen supera el tamaño máximo permitido de 5 MB.` |
