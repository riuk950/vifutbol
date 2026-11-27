# Research: Visualización de Ficha Completa del Jugador para Organizador y Entrenador (RBAC)

## 1. Backend RBAC para ficha completa y documentos privados (`FR-008`)

- **Decision**: Crear migración `supabase/migrations/202611270001_player_dossier_rbac_select_policies.sql` con dos piezas:
  1. **Storage RLS (`storage.objects`)**: agregar política `player_documents_organizer_coach_select` (`FOR SELECT TO authenticated`) autorizando `bucket_id = 'player-documents' AND (SELECT vifutboldev.current_user_has_role(ARRAY['organizer', 'coach']))` para que Organizador y Entrenador puedan invocar `createSignedUrl(...)` sobre las cédulas de jugadores.
  2. **RPC `SECURITY DEFINER` `vifutboldev.get_player_dossier(p_player_id uuid DEFAULT NULL, p_document_id text DEFAULT NULL)`**: busca el jugador en `vifutboldev.players` (y/o cuenta coincidente en `vifutboldev.user_accounts` por `normalized_document_id` o `id`), evalúa internamente `vifutboldev.current_user_has_role(ARRAY['organizer', 'coach']) OR ua.auth_user_id = auth.uid()` y retorna la ficha completa solo a roles autorizados (enmascarando `document_id`, `phone`, `email`, `document_front_url` y `document_back_url` como `NULL` para cualquier otro rol).
- **Rationale**: `vifutboldev.user_accounts` restringe `SELECT` a `auth_user_id = auth.uid() OR organizer`. Usar una RPC `SECURITY DEFINER` evita abrir `SELECT` directo sobre toda la tabla `user_accounts` a entrenadores o aficionados, manteniendo el principio de mínimo privilegio y defense-in-depth.
- **Alternatives considered**: Abrir `SELECT` global en `user_accounts` para `coach`; descartado por sobreexposición de datos de cuentas de otros roles (organizadores, árbitros, aficionados).

## 2. Separación entre `PlayerPersonalDataSummaryScreen` y `PlayerDossierDetailScreen`

- **Decision**: Mantener `PlayerPersonalDataSummaryScreen` para el flujo del propio jugador desde Perfil (con su botón "Editar") y crear `PlayerDossierDetailScreen` en `lib/presentation/players/player_dossier_detail_screen.dart` en modo estrictamente solo lectura para consultas de terceros desde cualquier listado de jugadores.
- **Rationale**: Cumple `FR-002` (cero riesgo de mostrar botón "Editar" en ficha de terceros), reutiliza los mismos patrones visuales de `PlayerPersonalDataSummaryScreen` (avatar circular, edad calculada, tarjetas demográficas, chips tácticos y visor con zoom de URLs firmadas) y sirve como base única para HU 28.2 (vista restringida de Aficionado).

## 3. Resolución de datos offline y jugadores manuales (`FR-009`)

- **Decision**: Al abrir `PlayerDossierDetailScreen` con un `PlayerDossierArgs` (`RegisteredPlayer` + `teamName` / `teamShortCode` opcionales), se construye de inmediato un `PlayerDossier` inicial con los datos locales disponibles (`fullName`, `documentId`, `shirtNumber`, `position`, `isEligible`) y se consulta en paralelo `playerDossierRepository.fetchDossier(...)` para enriquecer avatar, contacto, demografía, posiciones secundarias y rutas de cédula. Si falla la red o el jugador no tiene cuenta vinculada, la ficha se renderiza limpiamente con respaldos en español ("No registrado" / "Sin documento cargado").
- **Rationale**: Cero pantallas en blanco y cumplimiento total de `docs/MOBILE_GUIDELINES.md` (offline-first, estados de carga/error recuperables).
