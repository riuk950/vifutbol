# Data Model: Firebase Cloud Messaging (FCM) Push Notifications (HU 32.1)

**Feature**: `080-fcm-push-notifications`  
**Date**: 2026-12-04  
**Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/080-fcm-push-notifications/spec.md)

---

## 1. Relational Schema: `<schema>.user_device_tokens`

Provisioned idempotently in **both** `vifutboldev` and `vifutbolprod` via `supabase/migrations/202612040001_user_device_tokens_fcm.sql`.

| Column | Type | Constraints | Description |
|---|---|---|---|
| `id` | `uuid` | `PRIMARY KEY DEFAULT gen_random_uuid()` | Immutable record identifier |
| `user_account_id` | `uuid` | `NOT NULL REFERENCES <schema>.user_accounts(id) ON DELETE CASCADE` | Owner account; cascade-deletes all devices on account deletion (`FR-005`) |
| `token` | `text` | `NOT NULL UNIQUE CHECK (char_length(trim(token)) > 0)` | Physical device FCM registration token (single active owner per device) |
| `platform` | `text` | `NOT NULL CHECK (platform IN ('android', 'ios', 'web'))` | Device OS platform |
| `created_at` | `timestamptz` | `NOT NULL DEFAULT timezone('utc', now())` | Creation timestamp (UTC) |
| `updated_at` | `timestamptz` | `NOT NULL DEFAULT timezone('utc', now())` | Auto-updated via `<schema>.set_updated_at()` trigger |

### Indexes & Security
- Index: `idx_user_device_tokens_user_updated ON <schema>.user_device_tokens (user_account_id, updated_at DESC)`
- RLS: Enabled (`SELECT`, `INSERT`, `UPDATE`, `DELETE` for `authenticated` strictly where `user_account_id = (SELECT <schema>.current_user_account_id())`; full access for `service_role`).
- Atomic ownership transfer RPC: `<schema>.upsert_user_device_token(p_token text, p_platform text)` (`SECURITY DEFINER`, scoped to `current_user_account_id()`, `ON CONFLICT (token) DO UPDATE SET user_account_id = EXCLUDED.user_account_id, platform = EXCLUDED.platform, updated_at = timezone('utc', now())`).

---

## 2. Domain Entities

### 2.1 `DevicePushToken` (`lib/domain/entities/device_push_token.dart`)
| Field | Type | Validation / Privacy Rule |
|---|---|---|
| `id` | `String?` | Optional UUID assigned by backend |
| `userAccountId` | `String` | Non-empty owner account ID |
| `token` | `String` | Non-empty FCM token; **NEVER** printed in `toString()` or logs (`redactedToken` returns `[REDACTED]` or `len=<N>`) |
| `platform` | `DevicePushPlatform` (`android`, `ios`, `web`) | Matches SQL `CHECK` constraint |
| `updatedAt` | `DateTime` | UTC timestamp |

### 2.2 `PushNotificationPayload` (`lib/domain/entities/push_notification_payload.dart`)
| Field | Type | Source (`data` map / notification) | Notes |
|---|---|---|---|
| `eventId` | `String` | `data['event_id'] ?? messageId ?? fallback` | Deduplication key (`FR-007`) |
| `targetType` | `PushNotificationTargetType` | Parsed from `data['type']` | `refereeMatchAssigned`, `matchDetail`, `competitionDetail`, `newsFeed`, `teamRequests`, `alertsTray`, `unknown` |
| `title` | `String` | `notification.title ?? data['title']` | Spanish visible title |
| `body` | `String` | `notification.body ?? data['body']` | Spanish visible summary |
| `matchId` | `String?` | `data['match_id']` | Optional match identifier |
| `tournamentId` | `String?` | `data['tournament_id']` | Optional tournament/competition identifier |
| `newsId` | `String?` | `data['news_id']` | Optional news identifier |
| `teamId` | `String?` | `data['team_id']` | Optional team identifier |
| `recipientUserId` | `String?` | `data['recipient_user_id']` | Optional targeted recipient (e.g., referee) |
| `receivedAt` | `DateTime` | `data['timestamp'] ?? now()` | Event timestamp |

- **Derived property `isPrivateResource`**: `true` for `refereeMatchAssigned` and `teamRequests`; `false` for `matchDetail`, `competitionDetail`, `newsFeed`, `alertsTray`, `unknown`.
- **Mapper `toMatchLiveAlert()`**: Converts payload into `MatchLiveAlert` with `id = eventId` so `MatchAlertsRepository` deduplicates cleanly.

### 2.3 `PushNavigationDecision` (`lib/domain/services/push_navigation_policy.dart`)
Sealed domain result produced by `PushNavigationPolicy.resolve(...)`:
- `OpenPushRoute({required String routePath, Map<String, Object?>? extra})`
- `RedirectToAuthDiscardingPrivate()` (when unauthenticated + `payload.isPrivateResource == true`)
- `FallbackToHomeWithNotice({required PushFallbackNoticeReason reason})` (`resourceNotFound`, `roleUnauthorized`, `invalidPayload`)

---

## 3. Local Storage Keys (Offline Resilience & Single-Prompt Guard)

| Key | Value | Purpose |
|---|---|---|
| `vifutbol.fcm_permission_prompted.v1` | `'true'` | Ensures OS notification permission is auto-prompted at most once per device (`FR-001`, Q2) |
| `vifutbol.fcm_cached_token.v1` | Last registered token string | Allows exact single-device unregistration on `signOut` |
| `vifutbol.fcm_pending_removal_token.v1` | Token string pending remote delete | Reconciled on next online launch if `signOut` happened offline (`FR-011`, `SC-004`) |

---

## 4. Token & Notification Lifecycle State Flow

```text
Authenticated Login (non-guest)
  ├─► Reconcile any pending_removal_token (if online)
  ├─► Check fcm_permission_prompted.v1
  │     ├─ Not yet prompted ──► Request OS permission once & mark prompted
  │     └─ Already prompted ──► Check current OS permission status silently
  ├─► Permission DENIED ──► Operate normally with internal alerts tray only (0 blocking errors)
  └─► Permission GRANTED
        ├─► getToken() ──► upsert_user_device_token(token, platform) + cache locally
        ├─► Listen onTokenRefresh ──► upsert_user_device_token(newToken, platform)
        ├─► Listen onMessage (foreground)
        │     └─► Deduplicate by eventId ──► Save to MatchAlertsRepository + Refresh bell badge + Show high-importance local notification
        ├─► Listen onMessageOpenedApp / getInitialMessage
        │     └─► PushNavigationPolicy.resolve(payload, authState, resourceExists) ──► Navigate / Auth / Home+SnackBar
        └─► signOut() / deleteAccount()
              └─► Delete remote device token (or queue pending_removal_token if offline) + deleteToken() locally + clear cache
```
