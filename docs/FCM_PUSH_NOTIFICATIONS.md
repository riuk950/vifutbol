# Guía Operativa: Notificaciones Push con Firebase Cloud Messaging (HU 32.1)

Este documento describe el despliegue de base de datos, la Edge Function de envío FCM HTTP v1, el contrato de payloads y la prueba en dispositivos reales. **No contiene credenciales ni tokens reales.**

---

## 1. Migración de Base de Datos (`vifutboldev` y `vifutbolprod`)

La migración [`supabase/migrations/202612040001_user_device_tokens_fcm.sql`](../supabase/migrations/202612040001_user_device_tokens_fcm.sql) es idempotente y crea en **ambos esquemas** (`vifutboldev` y `vifutbolprod`):

- Tabla `<schema>.user_device_tokens` (`id`, `user_account_id` con `ON DELETE CASCADE`, `token` único, `platform` en `android`/`ios`/`web`, `created_at`, `updated_at`).
- Políticas RLS estrictas por propietario usando `<schema>.current_user_account_id()`.
- Función RPC `<schema>.upsert_user_device_token(p_token, p_platform)` (`SECURITY DEFINER`) para transferir atómicamente la propiedad del dispositivo si otro usuario inicia sesión en el mismo teléfono.

---

## 2. Despliegue de la Edge Function FCM HTTP v1

1. Genera una clave JSON de Service Account en **Firebase Console → Configuración del proyecto → Cuentas de servicio → Generar nueva clave privada** (o Google Cloud IAM con rol *Firebase Cloud Messaging API Admin*).
2. Registra el secreto en Supabase / servidor:
   - `FCM_SERVICE_ACCOUNT_JSON`: JSON completo de la Service Account.
3. Despliega [`supabase/functions/send-push-notification/index.ts`](../supabase/functions/send-push-notification/index.ts).

---

## 3. Contrato de Payload y Enlace Profundo (*Deep-Linking*)

| `data.type` | Privado (requiere sesión) | Roles permitidos | Ruta destino |
|---|---|---|---|
| `referee_match_assigned` | Sí | `referee` | `/panel` |
| `team_request` | Sí | `player` / `coach` | `/profile/team-requests` / `/panel` |
| `match_upcoming` / `match_started` / `goal_scored` / `match_ended` | No | Todos | `/matches` |
| `competition_update` | No | Todos | `/competitions` |
| `news_published` | No | Todos | `/news` |

Si el usuario no tiene sesión y toca una notificación privada, la app abre `/auth` descartando el destino privado. Si tiene sesión pero el rol no coincide o el recurso ya no existe, abre `/shell` con un aviso breve en español.

---

## 4. Prueba Manual Rápida (FCM HTTP v1)

```bash
curl -X POST "https://<tu-host-supabase>/functions/v1/send-push-notification" \
  -H "Authorization: Bearer <SUPABASE_SERVICE_ROLE_KEY>" \
  -H "Content-Type: application/json" \
  -d '{
    "schema": "vifutboldev",
    "user_account_ids": ["<uuid-usuario>"],
    "title": "Nuevo partido asignado",
    "body": "Atlético Norte vs Real Sur · 6:00 p. m.",
    "data": {
      "event_id": "alert-ref-demo-1",
      "type": "referee_match_assigned",
      "match_id": "<uuid-partido>",
      "recipient_user_id": "<uuid-usuario>"
    }
  }'
```

---

## 5. Disparadores Automáticos Recomendados (Siguiente Fase)

Conecta `send-push-notification` desde webhooks o triggers `pg_net` en:
1. **Asignación de árbitro** (`matches.referee_id` actualizado) → `type: referee_match_assigned`.
2. **Eventos de favoritos** (`match_live_alerts` insertados para seguidores en `fan_favorite_teams` / `fan_favorites`) → `type: match_started` / `goal_scored`.
3. **Solicitudes de equipo** (`team_membership_requests`) → `type: team_request`.
4. **Noticias oficiales** (`tournament_news`) → `type: news_published`.
