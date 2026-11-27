# Quickstart Validation: Visualización de Ficha Completa del Jugador para Organizador y Entrenador (RBAC)

## Validación Automatizada

1. Análisis estático:
   ```bash
   flutter analyze
   ```
   **Esperado**: `No issues found!`.

2. Pruebas unitarias y de widget:
   ```bash
   flutter test \
     test/unit/player_dossier_visibility_policy_test.dart \
     test/widget/player_dossier_detail_screen_test.dart
   ```
   **Esperado**: Todas las pruebas pasan (`0` fallos).

## Validación en Supabase (`vifutboldev`)

- Aplicar la migración `supabase/migrations/202611270001_player_dossier_rbac_select_policies.sql` en `vifutboldev`.
- Verificar que `Organizador` y `Entrenador` obtienen la ficha completa y las URLs firmadas de `player-documents`, mientras que `Aficionado` o `Árbitro` solo reciben campos públicos sin acceso al bucket privado.

## Validación End-to-End en App

1. Iniciar sesión como `Organizador` o `Entrenador`.
2. Tocar un jugador desde `PlayersDirectoryScreen`, `TeamSquadTabView`, `TeamRosterDetailScreen` y `CoachPositionalRosterSection`.
3. Verificar modo solo lectura (sin botón Editar), encabezado con avatar/edad/documento/contacto, demografía, chips tácticos y vistas previas de cédula con zoom interactivo.
