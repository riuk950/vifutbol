# Contracts: Visualización de Ficha Completa del Jugador para Organizador y Entrenador (RBAC)

## 1. Backend RPC Contract (`vifutboldev.get_player_dossier`)
- **Signature**: `vifutboldev.get_player_dossier(p_player_id uuid DEFAULT NULL, p_document_id text DEFAULT NULL) RETURNS jsonb`
- **Security**: `SECURITY DEFINER`, `SET search_path = ''`, `GRANT EXECUTE TO authenticated, anon, service_role` (devolviendo solo campos públicos a `anon` / roles no privilegiados).
- **Response JSON**:
  - Campos públicos: `full_name`, `photo_url`, `sex`, `birth_date`, `blood_type`, `department`, `municipality`, `primary_position`, `secondary_positions`, `shirt_number`, `team_name`, `team_short_code`.
  - Campos sensibles (solo si `current_user_has_role(ARRAY['organizer', 'coach'])` o titular): `document_id`, `phone`, `email`, `document_front_url`, `document_back_url`.

## 2. Storage RLS Contract (`storage.objects`)
- Política `player_documents_organizer_coach_select` en `storage.objects` (`FOR SELECT TO authenticated`):
  - `bucket_id = 'player-documents' AND (SELECT vifutboldev.current_user_has_role(ARRAY['organizer', 'coach']))`.

## 3. Navigation & Entry Points Contract
- Ruta `/players/dossier` en `AppRouter` aceptando `PlayerDossier` (o apertura directa con `PlayerDossierDetailScreen(initialDossier: ...)`).
- Puntos de entrada conectados:
  1. `PlayersDirectoryScreen`: tocar tarjeta de jugador abre `PlayerDossierDetailScreen`.
  2. `TeamSquadTabView`: tocar fila de jugador abre `PlayerDossierDetailScreen`.
  3. `TeamRosterDetailScreen`: tocar fila de jugador en la planilla abre `PlayerDossierDetailScreen`.
  4. `CoachPositionalRosterSection`: tocar fila de jugador en la plantilla posicional del Panel Técnico abre `PlayerDossierDetailScreen`.

## 4. UI Contract (`PlayerDossierDetailScreen`)
- Nunca muestra botón "Editar" (`player_summary_edit_action` ausente).
- Para `Organizador` y `Entrenador`: muestra las 4 secciones (`player_dossier_header_card`, `player_dossier_demographics_card`, `player_dossier_tactical_card`, `player_dossier_documentation_card`) con miniaturas firmadas de cédula anverso/reverso y visor con `InteractiveViewer` zoom dialog.
- Para otros roles (`fan`, `referee`, otro `player`): oculta `documentId`, contacto y `player_dossier_documentation_card` (sin solicitar URLs firmadas).
