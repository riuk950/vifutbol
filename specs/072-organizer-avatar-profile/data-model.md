# Data Model & State Transitions: Organizer Avatar Profile (HU 29.4)

**Feature Branch**: `072-organizer-avatar-profile` | **Date**: 2026-11-30  
**Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/072-organizer-avatar-profile/spec.md)

## 1. Database Schema Additions (`vifutboldev`)

### Table `vifutboldev.organizer_profiles`

| Column | Type | Nullable | Default | Purpose |
| --- | --- | --- | --- | --- |
| `photo_url` | `text` | YES | `NULL` | Cache-busted HTTPS avatar URL (from `player-avatars/<userId>/avatar.jpg?t=<ms>`) or persisted avatar reference |

### RPC `vifutboldev.complete_role_profile(...)`

- Preserves existing 28-parameter signature (`p_photo_url text DEFAULT NULL`).
- Updates `vifutboldev.user_accounts.photo_url` atomically AND persists `vifutboldev.organizer_profiles.photo_url` on `INSERT ... ON CONFLICT (user_account_id) DO UPDATE`.
- Hydrates `'role_profile' -> 'photo_url'` using `v_organizer_row.photo_url` priority when `p_active_role = 'organizer'`.

---

## 2. Domain & Application Model (Existing Structures)

- **`RoleProfileData.photoUrl`** (`String?`) & **`UserAccount.photoUrl`** (`String?` getter returning `roleProfile?.photoUrl`): Already support `photoUrl` JSON serialization (`photo_url` / `photoUrl`) and equality/copyWith.
- **Completeness Invariant**: `UserAccount.isProfileCompleteForActiveRole` for `UserRole.organizer` keeps its 13 mandatory fields (HU 29.1); `photoUrl` remains optional.

---

## 3. Client Validation Rules

| Rule | Constraint | Error Behavior |
| --- | --- | --- |
| Supported extensions | `.jpg`, `.jpeg`, `.png`, `.webp` (case-insensitive) | Rejects image selection, shows `l10n.organizerAvatarInvalidFormatError`, preserves existing avatar & form inputs |
| Maximum file size | `<= 5 MB` (`5 * 1024 * 1024` bytes) | Rejects image selection, shows `l10n.organizerAvatarMaxSizeError`, preserves existing avatar & form inputs |
| Permissions denied | Camera (`camera_access_denied` / `CameraPermissionDeniedFailure`) or Gallery (`photo_access_denied`) | Shows `organizer_avatar_permission_banner` with Spanish message + `"Abrir configuración"` button, preserves all form fields |
| Remote load failure | `NetworkImage` `onBackgroundImageError` | Silently falls back to circular organizer icon (`Icons.admin_panel_settings_outlined` / `Icons.sports_soccer`) |

---

## 4. State Transitions

```text
[No Avatar] (photoUrl == null, _localAvatarPath == null)
   │  Pick valid image via Camera or Gallery (<= 5 MB, JPG/PNG/WebP)
   ▼
[Local Preview] (_localAvatarPath = pickedPath, _isDirty = true)
   │  Displays circular FileImage immediately
   ├── Replace with another pick ─► updates _localAvatarPath immediately
   ├── Save (Online) ─► uploadPlayerAvatar -> https://.../player-avatars/<uid>/avatar.jpg?t=<ms>
   │                    -> complete_role_profile persists user_accounts + organizer_profiles
   │                    -> AuthController updates UserAccount -> ProfileTabView & Summary update immediately
   └── Save (Offline local/hybrid) ─► preserves local path in RoleProfileData.photoUrl
                                      -> ProfileTabView & Summary render FileImage locally
```
