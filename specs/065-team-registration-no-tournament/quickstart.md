# Quickstart Validation: Ajuste de Registro de Equipo — Sin Asignación a Competencia y Retorno Reactivo al Panel Técnico

## Validación Automatizada

1. Análisis estático:
   ```bash
   flutter analyze
   ```
   **Esperado**: `No issues found!`.

2. Pruebas unitarias y de widget afectadas:
   ```bash
   flutter test \
     test/unit/application/manage_teams_eligibility_use_case_test.dart \
     test/unit/application/teams_controller_test.dart \
     test/widget/create_team_screen_test.dart \
     test/presentation/teams/create_team_dialog_test.dart \
     test/widget/coach_panel_teams_crud_test.dart
   ```
   **Esperado**: Todas las pruebas pasan (`0` fallos).

## Validación End-to-End en App

1. **Sin selector de competencia**: Abrir **Registrar equipo** como `Entrenador` -> verificar que no existe ningún campo de campeonato/competencia.
2. **Retorno reactivo al Panel Técnico**: Completar nombre, sigla, delegado, fecha, colores y escudo -> pulsar **Registrar equipo** -> verificar confirmación en español, regreso automático a `/panel` y aparición inmediata del equipo nuevo en el Panel Técnico sin recarga manual.
3. **Inscripción exclusiva por Organizador**: Iniciar sesión como `Organizador` -> abrir una competición -> agregar el equipo autónomo recién creado por el entrenador.
