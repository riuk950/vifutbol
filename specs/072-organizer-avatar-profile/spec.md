# Feature Specification: Captura y Subida de Foto de Avatar del Organizador y Visualización en Perfil

**Feature Branch**: `072-organizer-avatar-profile`  
**Created**: 2026-11-30  
**Status**: Draft  
**Input**: User description: "/speckit-specify de Notion HU 29.4 en curso — [Épica 29] HU 29.4: Captura y Subida de Foto de Avatar del Organizador y Visualización en Perfil (Notion: 4288442e-3f49-81a3-bb79-e20b5d8d669e)"

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Captura o selección y vista previa de foto de avatar en datos del organizador (Priority: P1)

Como organizador registrado en ViFutbol, quiero poder tomar una fotografía con la cámara o seleccionar una imagen de la galería dentro del formulario de mis datos personales, ver una vista previa circular inmediata y cambiarla si lo deseo antes de guardar, para asociar una imagen oficial a mi perfil de organizador.

**Why this priority**: Es la entrada principal para cargar el avatar del organizador y persistirlo junto con su perfil.

**Independent Test**: Abrir el formulario de datos personales del organizador, pulsar `"Tomar foto"` o `"Seleccionar de galería"`, elegir una imagen válida, confirmar que aparece la vista previa circular en tiempo real, cambiarla por otra si se desea y guardar verificando persistencia en la cuenta y en el perfil de organizador.

**Acceptance Scenarios**:

1. **Given** un organizador autenticado en su formulario de datos personales, **When** selecciona capturar foto desde cámara o elegir imagen desde galería con un archivo válido, **Then** el formulario muestra inmediatamente la vista previa circular del avatar y permite reemplazarla antes de guardar.
2. **Given** que el organizador seleccionó o actualizó su foto de avatar junto con sus datos personales, **When** guarda el formulario con conectividad disponible, **Then** la imagen se almacena de forma segura en la nube con invalidación de caché y su referencia queda persistida atómicamente en la cuenta del usuario y en el perfil de organizador.

---

### User Story 2 - Visualización reactiva del avatar en la pestaña Perfil y pantalla resumen (Priority: P1)

Como organizador registrado, quiero que una vez guardada mi fotografía de avatar se muestre automáticamente en formato circular dentro de la tarjeta de identidad de la pestaña Perfil y en el encabezado de la pantalla resumen de mis datos personales, reemplazando el ícono genérico y permitiéndome editarla cuando lo necesite.

**Why this priority**: Hace visible y útil el avatar cargado en los espacios principales de identidad del organizador dentro de la aplicación.

**Independent Test**: Guardar un perfil de organizador con avatar, navegar a la pestaña Perfil y a la pantalla resumen de datos del organizador, y comprobar que ambos muestran la fotografía circular del organizador en lugar del ícono genérico, con acceso directo para editarla.

**Acceptance Scenarios**:

1. **Given** un organizador que ya guardó su foto de avatar, **When** consulta la pestaña Perfil, **Then** la tarjeta de identidad renderiza su foto real en formato circular en lugar del ícono genérico.
2. **Given** el mismo organizador con avatar guardado, **When** abre la pantalla resumen de datos del organizador, **Then** el encabezado muestra su avatar circular junto a su nombre completo y organización, con acceso directo al modo edición para actualizarlo.

---

### User Story 3 - Actualización de avatar, continuidad sin conexión y manejo resiliente de permisos y errores (Priority: P2)

Como organizador que actualiza su imagen o trabaja en sedes deportivas con conectividad variable, quiero que al cambiar mi foto de avatar se reemplace inmediatamente sin mostrar versiones antiguas en caché, que sin conexión se conserve y muestre localmente para sincronizarse luego, y que ante permisos denegados o fallos de carga aparezcan mensajes claros en español sin perder los demás datos diligenciados.

**Why this priority**: Garantiza confiabilidad móvil en campo ante cambios repetidos, permisos rechazados o ausencia temporal de internet.

**Independent Test**: Reemplazar un avatar existente y validar actualización visual inmediata; intentar capturar sin permiso y validar aviso claro en español conservando campos del formulario; simular fallo de carga de red o modo sin conexión y confirmar respaldo visual o continuidad offline sin bloqueos.

**Acceptance Scenarios**:

1. **Given** un organizador con avatar previo guardado, **When** edita sus datos personales, selecciona una nueva imagen y guarda, **Then** la imagen anterior se reemplaza y el nuevo avatar se visualiza de inmediato en Perfil y Resumen sin caché obsoleta.
2. **Given** que el organizador guarda o consulta su perfil sin conexión a internet, **When** selecciona o revisa su avatar, **Then** el sistema muestra la foto desde la ruta local de manera inmediata y sincroniza el cambio cuando se recupera la conectividad.
3. **Given** que el sistema operativo deniega el permiso de cámara o galería, o falla la descarga/subida de la imagen remota, **When** ocurre el evento, **Then** el sistema muestra un aviso claro en español (o el ícono de respaldo al renderizar) sin cerrar la aplicación ni perder los demás datos del formulario.

---

### Edge Cases

- ¿Qué ocurre si el organizador selecciona un archivo con formato no soportado o que excede el tamaño máximo permitido (5 MB)? El sistema rechaza el archivo con un mensaje claro en español y conserva intactos los demás datos y la imagen previa del formulario.
- ¿Qué ocurre si la URL remota del avatar falla al descargarse o no está disponible temporalmente? El avatar circular recurre de forma segura al ícono genérico de organizador sin romper el diseño ni mostrar errores visuales en pantalla.
- ¿Qué ocurre si el organizador aún no ha cargado avatar? El perfil y el resumen muestran el ícono circular genérico sin impedir completar ni usar las demás funcionalidades del rol organizador.
- ¿Qué ocurre en pantallas móviles compactas (`320×640`) o con accesibilidad de texto al `130%`? El selector de avatar, la vista previa circular, los botones de cámara/galería, la tarjeta de Perfil y el encabezado del resumen se renderizan sin desbordamientos ni elementos recortados.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: El formulario de datos personales del organizador MUST incorporar un selector de foto de avatar que permita capturar imagen desde cámara o seleccionar imagen desde galería.
- **FR-002**: Al capturar o seleccionar una imagen válida en el formulario del organizador, el sistema MUST mostrar inmediatamente una vista previa circular en tiempo real y permitir sustituir la imagen antes de guardar.
- **FR-003**: Al guardar el formulario del organizador con conexión, el sistema MUST subir la fotografía del avatar a almacenamiento remoto con lectura controlada, escritura restringida exclusivamente al propietario autenticado e invalidación de caché, y persistir la referencia resultante atómicamente en la cuenta de usuario y en el perfil de organizador.
- **FR-004**: La tarjeta de identidad en la pestaña Perfil MUST renderizar reactivamente la fotografía circular real del organizador cuando exista, o mostrar el ícono genérico de respaldo cuando no exista o no pueda cargarse.
- **FR-005**: La pantalla resumen de datos personales del organizador MUST mostrar su avatar circular en el encabezado junto con su nombre y organización, manteniendo la acción directa de edición para actualizar la foto.
- **FR-006**: Al reemplazar un avatar existente y guardar cambios, el sistema MUST sobrescribir/reemplazar la imagen anterior y reflejar de inmediato el nuevo avatar en Perfil y Resumen sin requerir reinicio ni mostrar caché obsoleta.
- **FR-007**: El flujo MUST respetar la continuidad sin conexión: mostrar el avatar desde la ruta local cuando corresponda y permitir guardar para sincronizar posteriormente al recuperar conectividad.
- **FR-008**: Si se deniega el permiso de cámara o galería, el archivo incumple formato o límite de tamaño (5 MB), o falla una operación de red, el sistema MUST informar claramente en español (o mostrar el ícono de respaldo al visualizar) sin cerrar la aplicación ni perder los demás datos del formulario.
- **FR-009**: Todos los textos visibles, botones y mensajes de error del selector, vista previa y visualización del avatar MUST estar en español y renderizarse sin desbordamientos visuales en pantallas compactas (`320×640`) hasta `130%` de escala tipográfica.

### Key Entities

- **Foto de Avatar del Organizador**: Recurso visual asociado a la identidad del organizador autenticado, capturado o elegido localmente, validado en formato y tamaño, persistido remotamente con invalidación de caché y reflejado de forma reactiva en Perfil y Resumen con respaldo local offline.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: El 100% de las capturas o selecciones válidas de avatar en el formulario del organizador muestran vista previa circular inmediata y, tras guardar, se visualizan en Perfil y Resumen dentro de la misma sesión.
- **SC-002**: El 100% de las actualizaciones sobre un avatar existente reemplazan la imagen previa y reflejan la nueva fotografía de inmediato sin caché obsoleta ni reinicio de la aplicación.
- **SC-003**: El 100% de los rechazos de permisos, archivos inválidos o fallos de red muestran un mensaje comprensible en español o un ícono de respaldo seguro, con `0` cierres inesperados y `0` pérdida de datos previamente ingresados en el formulario.
- **SC-004**: El 100% de los escenarios sin conexión permiten visualizar localmente el avatar y continuar el guardado sin bloqueo de interfaz.
- **SC-005**: El selector de avatar en el formulario, la tarjeta de identidad en Perfil y el encabezado en Resumen se renderizan sin desbordamientos visuales en resoluciones desde `320×640` al `130%` de escala de fuente.

## Assumptions

- La foto de avatar del organizador es **opcional** respecto a la regla de completitud obligatoria de perfil definida en HU 29.1 y exigida en HU 29.2, de modo que ningún organizador con perfil completo existente quede bloqueado al crear competiciones o noticias por no haber cargado avatar.
- La validación de archivos de avatar reutiliza las reglas vigentes de imágenes de avatar de la plataforma (formatos de imagen estándar JPG/PNG/WebP y tamaño máximo de 5 MB).
