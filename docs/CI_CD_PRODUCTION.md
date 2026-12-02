# Guía Operativa: CI/CD de Producción en `main` (HU 31.4)

Este documento describe la configuración, secretos requeridos, canales de distribución y solución de problemas del pipeline productivo definido en [`.github/workflows/ci-cd-prod.yml`](../.github/workflows/ci-cd-prod.yml). **No contiene ni debe contener valores reales de credenciales.**

---

## 1. Arquitectura y Aislamiento frente a Desarrollo

| Aspecto | Pipeline DEV (`ci-cd-dev.yml`) | Pipeline PROD (`ci-cd-prod.yml`) |
|---|---|---|
| **Rama automática (`push`)** | Exclusivamente `develop` | Exclusivamente `main` |
| **Application ID Android** | `com.vifutbol.vifutbol.dev` | `com.vifutbol.vifutbol` |
| **Flavor & Entrypoint** | `--flavor dev -t lib/main_dev.dart` | `--flavor prod -t lib/main_prod.dart` |
| **Esquema Supabase** | `vifutboldev` | `vifutbolprod` (validado obligatoriamente) |
| **Artefactos generados** | APK DEV (retención 14 días) | **APK + App Bundle (`.aab`)** firmados (retención 30 días) |
| **Canales de distribución** | Firebase App Distribution (`testers-dev`) | Firebase App Distribution (`testers-prod`, por defecto) y/o Google Play Console (vía `workflow_dispatch`) |

### Flujo de Ejecución en 2 Jobs (*Fail-Fast*)

1. **`preflight-secrets`** (`< 1 minuto`, sin checkout ni SDK):
   - Resuelve el canal de destino (`firebase` por defecto en `push` a `main`, o el seleccionado en `workflow_dispatch`).
   - Verifica la presencia de los **6 secretos base** y **solo** los secretos del canal seleccionado.
   - Si falta un secreto, falla de inmediato emitiendo `::error::Missing required GitHub Secret: <NOMBRE>` sin imprimir ningún valor.
2. **`quality-build-distribute`** (`needs: preflight-secrets`):
   - Ejecuta `flutter pub get`, `flutter gen-l10n`, `flutter analyze` y `flutter test` **sin secretos enlazados** antes de tocar credenciales.
   - Materializa efímeramente `.env.prod`, `android/app/google-services.json` y el keystore de lanzamiento.
   - Compila APK + AAB firmados con versionado monotónico, verifica que ninguno tenga firma `Android Debug`, archiva ambos artefactos, publica al canal seleccionado con notas en español y limpia todas las credenciales con `if: always()`.

---

## 2. Inventario de GitHub Secrets (9 Secretos)

Configurar en **GitHub → Settings → Secrets and variables → Actions**:

| # | Nombre del Secret | Alcance / Cuándo es obligatorio | Formato y Validación Automática |
|---|---|---|---|
| 1 | `ENV_PROD_FILE` | **Base** (siempre) | Contenido multilínea de `.env.prod`. Debe incluir `SUPABASE_URL` (`https://`, sin `dev`), `SUPABASE_ANON_KEY`, `SUPABASE_SCHEMA=vifutbolprod` y `GOOGLE_WEB_CLIENT_ID` (`*.apps.googleusercontent.com`). |
| 2 | `GOOGLE_SERVICES_JSON_PROD` | **Base** (siempre) | JSON completo de `google-services.json` con `project_info.project_id`, cliente `com.vifutbol.vifutbol` y clientes OAuth tipo `1` (Android con SHA-1/SHA-256 de release) y tipo `3` (Web). |
| 3 | `ANDROID_KEYSTORE_BASE64` | **Base** (siempre) | Archivo `.jks` de release codificado en Base64 en una sola línea. |
| 4 | `ANDROID_KEYSTORE_PASSWORD` | **Base** (siempre) | Contraseña del almacén de llaves (`storePassword`). |
| 5 | `ANDROID_KEY_PASSWORD` | **Base** (siempre) | Contraseña del alias de firma (`keyPassword`). |
| 6 | `ANDROID_KEY_ALIAS` | **Base** (siempre) | Alias de la llave de firma (ej. `upload`), validado con `keytool -list`. |
| 7 | `FIREBASE_SERVICE_ACCOUNT_JSON` | **Canal Firebase** (`firebase` o `both`) | JSON de Service Account con `type: "service_account"` y rol **Firebase App Distribution Admin**. |
| 8 | `FIREBASE_APP_ID_PROD` | **Canal Firebase** (`firebase` o `both`) | App ID Android PROD (`1:<project_number>:android:<hash>`) para `com.vifutbol.vifutbol`. |
| 9 | `PLAY_CONSOLE_SERVICE_ACCOUNT_JSON` | **Canal Play Console** (`play_console` o `both`) | JSON de Service Account de Google Cloud vinculada en Google Play Console con permiso de publicación de versiones. |

---

## 3. Registro de Huellas SHA-1 / SHA-256 para `GOOGLE_SERVICES_JSON_PROD`

Para que Google Sign-In funcione en los binarios firmados de producción:

1. Extrae las huellas del keystore oficial de release:
   ```bash
   keytool -list -v -keystore /ruta/segura/upload-keystore.jks -alias upload
   ```
2. En **Firebase Console → Configuración del proyecto → Tus apps → `com.vifutbol.vifutbol`**, agrega las huellas **SHA-1** y **SHA-256** del keystore de release (y las de App Signing de Google Play Console cuando publiques en tienda).
3. Descarga el nuevo `google-services.json` y guarda su contenido íntegro en el secreto **`GOOGLE_SERVICES_JSON_PROD`**.

---

## 4. Disparos, Parámetros Manuales y Pistas de Google Play

- **Automático (`push` a `main`)**:
  - Compila y archiva APK + AAB firmados (`30 días`).
  - Publica el APK al grupo `testers-prod` en Firebase App Distribution (`distribution_channel = firebase`).
  - No publica en Google Play Console de forma automática para evitar envíos accidentales a tienda.
- **Manual (`workflow_dispatch` sobre `main`)**:
  - `distribution_channel`: `firebase` (defecto) | `play_console` | `both` | `none` (solo compilar y archivar).
  - `play_track`: `internal` (defecto) | `alpha` | `beta` | `production`.
  - `firebase_groups`: lista separada por comas (defecto `testers-prod`).

---

## 5. Política de Versionado Monotónico

El workflow toma la versión semántica (`X.Y.Z`) de `pubspec.yaml` y calcula automáticamente el `--build-number` (`versionCode`) como:

```text
offset = (base_build >= 1000) ? base_build : 1000
build_number = offset + github.run_number
```

Esto garantiza un identificador estrictamente creciente en cada ejecución tanto para Firebase App Distribution como para Google Play Console, sin requerir commits manuales de incremento de versión antes de cada fusión a `main`.

---

## 6. Solución de Problemas Frecuentes

- **`Missing required GitHub Secret: ...` en menos de 1 minuto**: Verifica el nombre exacto del secreto en GitHub Actions para el canal seleccionado.
- **`SUPABASE_SCHEMA must be 'vifutbolprod'`**: Revisa el contenido de `ENV_PROD_FILE`; nunca uses `public` ni `vifutboldev` en producción.
- **`GOOGLE_SERVICES_JSON_PROD missing OAuth client_type 1 and 3`**: Asegúrate de haber registrado la huella SHA-1 de release en Firebase Console antes de descargar el JSON.
- **`Artifact ... is signed with Android Debug certificate!`**: Verifica que `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEY_ALIAS` y las contraseñas coincidan con el keystore real.
