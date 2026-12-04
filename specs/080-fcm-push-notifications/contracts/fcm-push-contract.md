# Interface Contract: FCM Push Notifications & Remote Dispatch (HU 32.1)

**Feature**: `080-fcm-push-notifications`  
**Date**: 2026-12-04  
**Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/080-fcm-push-notifications/spec.md)

---

## 1. FCM `data` Payload Contract

All push notifications sent to ViFutbol (from `send-push-notification` Edge Function or Firebase Console) follow this canonical `data` payload structure:

```json
{
  "event_id": "alert-ref-match-123-user-456-1733340000000",
  "type": "referee_match_assigned",
  "title": "Nuevo partido asignado",
  "body": "Atlético Norte vs Real Sur · Copa Ciudad · 6:00 p. m.",
  "match_id": "match-123",
  "tournament_id": "tourn-001",
  "news_id": "",
  "team_id": "",
  "recipient_user_id": "user-456"
}
```

### Supported `type` Values & Route Resolution (`PushNavigationPolicy`)

| `data.type` | `PushNotificationTargetType` | Private? | Allowed Active Roles (when authenticated) | Target Route |
|---|---|---|---|---|
| `referee_match_assigned` | `refereeMatchAssigned` | **Yes** | `referee` | `/panel` (Referee assigned matches panel) |
| `team_request` / `team_requests` | `teamRequests` | **Yes** | `player`, `coach` | `/player/team-requests` (player) or `/panel` (coach) |
| `match_upcoming` / `match_started` / `goal_scored` / `match_ended` | `matchDetail` | No | Any (including guest/unauthenticated) | `/matches` |
| `competition_update` | `competitionDetail` | No | Any (including guest/unauthenticated) | `/competitions` |
| `news_published` | `newsFeed` | No | Any (including guest/unauthenticated) | `/news` |
| Missing / unknown | `unknown` | No | Any | `/` (AppShell + internal tray fallback) |

### Navigation Guard Rules (Clarification Q3)
1. If `authState.status == AuthStatus.unauthenticated`:
   - `payload.isPrivateResource == true` → `RedirectToAuthDiscardingPrivate()` (navigates to `/auth`, discards payload).
   - `payload.isPrivateResource == false` → `OpenPushRoute(routePath)` directly.
2. If `authState.status == AuthStatus.authenticated`:
   - If `recipientUserId` is present and differs from `currentUser.id` → `FallbackToHomeWithNotice(roleUnauthorized)`.
   - If `payload.isPrivateResource == true` and `currentUser.activeRole` is not in the allowed roles → `FallbackToHomeWithNotice(roleUnauthorized)`.
   - If resource is marked missing (`resourceExists == false`) → `FallbackToHomeWithNotice(resourceNotFound)`.
   - Otherwise → `OpenPushRoute(routePath)` with duplicate-tap protection (ignore identical `eventId` already navigated within the active session).

---

## 2. Mobile Gateway & Service Contracts

### `PushMessagingGateway` (`lib/domain/services/push_messaging_gateway.dart`)
- `Future<bool> isPermissionGranted()`
- `Future<bool> requestPermission()`
- `Future<String?> getToken()`
- `Future<void> deleteToken()`
- `Stream<String> get onTokenRefresh`
- `Stream<PushNotificationPayload> get onForegroundMessage`
- `Stream<PushNotificationPayload> get onNotificationOpenedApp`
- `Future<PushNotificationPayload?> getInitialNotification()`
- `Future<void> showLocalNotification(PushNotificationPayload payload)` (Android high-importance channel `vifutbol_high_importance`, Spanish label `Alertas de partidos y torneos`, monochrome icon)

### `DevicePushTokenRepository` (`lib/domain/repositories/device_push_token_repository.dart`)
- `Future<void> upsertToken({required String userAccountId, required String token, required DevicePushPlatform platform})`
- `Future<void> deleteToken({required String token})`
- `Future<String?> getCachedToken()`
- `Future<void> clearCachedToken()`
- `Future<String?> getPendingRemovalToken()`
- `Future<void> savePendingRemovalToken(String token)`
- `Future<void> clearPendingRemovalToken()`

### Redaction Invariant (`FR-012`, `SC-006`)
- `DevicePushToken.redactToken(String? token)` returns `'[EMPTY]'` when blank and `'[REDACTED:len=${token.length}]'` otherwise.
- No log line, `toString()`, or exception message may include any raw FCM token substring.

---

## 3. Supabase SQL Contract (`202612040001_user_device_tokens_fcm.sql`)

- Idempotent `DO $$ ... END $$;` across `vifutboldev` and `vifutbolprod`:
  - Creates `<schema>.user_device_tokens` with `ON DELETE CASCADE` from `<schema>.user_accounts(id)`.
  - Enables RLS with owner-only `SELECT`/`INSERT`/`UPDATE`/`DELETE` policies using `<schema>.current_user_account_id()`.
  - Creates `<schema>.upsert_user_device_token(p_token text, p_platform text)` (`SECURITY DEFINER`, `GRANT EXECUTE TO authenticated`) for atomic ownership transfer on account switch.

---

## 4. Remote Dispatch Edge Function Contract (`supabase/functions/send-push-notification/index.ts`)

### HTTP Request (`POST`)
- **Headers**: `Authorization: Bearer <SUPABASE_SERVICE_ROLE_KEY>` (or `x-internal-push-secret` matching `PUSH_DISPATCH_SECRET`).
- **Body (JSON)**:
  ```json
  {
    "schema": "vifutboldev",
    "user_account_ids": ["<uuid>"],
    "title": "Nuevo partido asignado",
    "body": "Atlético Norte vs Real Sur · 6:00 p. m.",
    "data": {
      "event_id": "alert-ref-match-123",
      "type": "referee_match_assigned",
      "match_id": "match-123",
      "tournament_id": "tourn-001",
      "recipient_user_id": "<uuid>"
    }
  }
  ```
- **Validation**:
  - `schema` MUST be strictly `'vifutboldev'` or `'vifutbolprod'` (rejects any other value with `400`).
  - `user_account_ids` non-empty array of UUIDs; `title` and `body` non-empty strings.
- **Behavior**:
  - Queries `<schema>.user_device_tokens` for `user_account_ids`.
  - Mints OAuth2 access token using `FCM_SERVICE_ACCOUNT_JSON` env secret (`https://www.googleapis.com/auth/firebase.messaging`).
  - Sends each message via FCM HTTP v1 (`POST https://fcm.googleapis.com/v1/projects/{project_id}/messages:send`) with Android `priority: "HIGH"` + `channel_id: "vifutbol_high_importance"` and APNs `sound: "default"`.
  - Automatically deletes any token returning `UNREGISTERED` or `INVALID_ARGUMENT` from `<schema>.user_device_tokens`.
- **Response (`200 OK`)**:
  ```json
  {
    "schema": "vifutboldev",
    "attempted": 2,
    "sent": 2,
    "pruned": 0,
    "failed": 0
  }
  ```
  *(Zero raw FCM tokens returned or logged.)*
