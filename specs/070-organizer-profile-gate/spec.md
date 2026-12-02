# Feature Specification: Requisito de Perfil Completo del Organizador para Crear Competiciones y Noticias

**Feature Branch**: `070-organizer-profile-gate`  
**Created**: 2026-11-30  
**Status**: Draft  
**Input**: User description: "/speckit-specify de Notion HU 29.2 en curso — [Épica 29] HU 29.2: Requisito de Perfil Completo del Organizador para Crear Competiciones y Noticias (Notion: 4288442e-3f49-81e4-9a1f-ff818ef7c82e)"

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Bloqueo guiado al crear competiciones con perfil incompleto (Priority: P1)

Como plataforma ViFutbol y organizador autenticado, quiero que al intentar crear una competición desde el Panel de Organización, la sección de competencias o una navegación directa sin haber completado mis datos personales y documentación de cédula, la apertura del formulario se bloquee mostrando un aviso claro en español con acceso directo a "Completar perfil".

**Why this priority**: Garantiza que todo campeonato registrado en la plataforma cuente con un organizador plenamente identificado antes de iniciar su creación.

**Independent Test**: Iniciar sesión con rol Organizador y perfil incompleto, intentar abrir la creación de competencia desde el Panel de Organización o mediante acceso directo al formulario; confirmar que se bloquea la creación, se muestra el diálogo explicativo en español y el botón "Completar perfil" redirige al formulario de datos personales del organizador.

**Acceptance Scenarios**:

1. **Given** un usuario autenticado con rol Organizador cuyo perfil está incompleto, **When** presiona "Crear competencia" desde el Panel de Organización o la sección de competiciones, **Then** el sistema bloquea la apertura del formulario de creación y presenta un aviso claro en español explicando que debe completar sus datos personales y fotos de cédula primero, junto con el botón "Completar perfil".
2. **Given** que el diálogo de bloqueo está abierto frente al organizador, **When** presiona "Completar perfil", **Then** navega directamente al formulario de datos personales del organizador; si presiona cancelar/cerrar, permanece en la pantalla actual sin efectos secundarios.

---

### User Story 2 - Bloqueo guiado al crear o publicar noticias con perfil incompleto (Priority: P1)

Como plataforma ViFutbol, quiero que el organizador con perfil incompleto también tenga bloqueada la creación o publicación de noticias desde el menú del Panel de Organización, la pestaña Noticias y el muro de noticias del campeonato, mostrando la misma guía en español con acceso directo a "Completar perfil".

**Why this priority**: Las publicaciones oficiales del campeonato deben provenir únicamente de organizadores acreditados para prevenir comunicados anónimos o sin respaldo de identidad.

**Independent Test**: Con un Organizador de perfil incompleto, pulsar "Publicar noticia" en el menú del Panel de Organización, "Crear noticia" en la pestaña Noticias y en el muro de noticias de torneo; verificar en los tres casos que no se abre el formulario de noticia y se muestra el aviso guiado con el botón "Completar perfil".

**Acceptance Scenarios**:

1. **Given** un organizador autenticado con perfil incompleto, **When** intenta crear o publicar una noticia desde el menú del Panel de Organización, la pestaña de Noticias o el muro de noticias del campeonato, **Then** el sistema bloquea la apertura del formulario de publicación y muestra el aviso en español con el botón directo "Completar perfil".

---

### User Story 3 - Validación defensiva y habilitación inmediata tras completar el perfil (Priority: P1)

Como arquitecto de seguridad funcional de ViFutbol, quiero que las operaciones de creación de competiciones y publicación de noticias validen defensivamente el perfil completo en la capa de aplicación, y que una vez que el organizador guarde su perfil completo pueda crear competiciones y noticias inmediatamente en la misma sesión.

**Why this priority**: Evita omisiones del bloqueo por rutas directas o estado desactualizado y asegura una transición fluida inmediatamente después de acreditar la identidad.

**Independent Test**: Invocar directamente la operación de creación de torneo o publicación de noticia con un perfil de organizador incompleto y confirmar rechazo defensivo sin persistencia; luego actualizar la sesión con el perfil completo del organizador y confirmar que todos los puntos de entrada abren y guardan competiciones y noticias de inmediato sin reiniciar la aplicación.

**Acceptance Scenarios**:

1. **Given** un intento directo de ejecutar la creación de competición o publicación de noticia mientras el organizador tiene el perfil incompleto, **When** la capa de aplicación valida el requisito, **Then** rechaza la operación con error claro en español sin crear registros.
2. **Given** que el organizador completa y guarda todos sus datos personales y ambas fotografías de cédula, **When** regresa al Panel de Organización o a Noticias y pulsa "Crear competencia" o "Publicar noticia", **Then** accede al formulario correspondiente y completa la creación normalmente en la misma sesión.

---

### Edge Cases

- ¿Qué ocurre si un organizador con perfil incompleto intenta editar una competición ya existente o consultar noticias ya publicadas? La restricción aplica exclusivamente a **crear** nuevas competiciones y **crear/publicar** nuevas noticias; la lectura y consulta permanecen habilitadas.
- ¿Qué ocurre si el organizador navega directamente hacia el formulario de creación de competición estando con el perfil incompleto? El formulario impide el guardado defensivamente y orienta al organizador a completar su perfil.
- ¿Qué ocurre si el organizador cierra o descarta el aviso de bloqueo sin pulsar "Completar perfil"? El aviso se cierra limpiamente dejando al usuario en la vista actual sin pérdida de contexto.
- ¿Qué ocurre en pantallas móviles compactas (`320×640`) o con accesibilidad de fuente ampliada al `130%`? El diálogo/aviso de requisito de perfil completo se adapta sin desbordamientos visuales ni botones recortados.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: El sistema MUST validar que el organizador autenticado tenga su perfil completo (todos los datos obligatorios de identidad, ubicación, organización, edad mínima de 18 años y ambas fotografías de cédula) antes de abrir cualquier flujo de creación de competición.
- **FR-002**: El sistema MUST validar que el organizador autenticado tenga su perfil completo antes de abrir cualquier flujo de creación o publicación de noticias desde el Panel de Organización, la pestaña de Noticias y el muro de noticias de torneo.
- **FR-003**: Cuando un organizador con perfil incompleto intenta crear una competición o publicar una noticia, el sistema MUST bloquear el acceso al formulario de creación y presentar un aviso claro en español explicando que debe completar sus datos personales y documentación antes de realizar esa acción.
- **FR-004**: El aviso de bloqueo MUST incluir una acción directa "Completar perfil" que navegue inmediatamente al formulario de datos personales del organizador, además de una opción para cerrar el aviso.
- **FR-005**: La lógica de aplicación para creación de competiciones y publicación de noticias MUST rechazar defensivamente cualquier creación solicitada por un organizador con perfil incompleto, garantizando que no se persistan registros no autorizados incluso ante navegación directa o estado desactualizado.
- **FR-006**: Cuando el organizador cuenta con perfil completo, todos los flujos de creación de competiciones y publicación de noticias MUST operar sin bloqueos adicionales.
- **FR-007**: Al completar y guardar el perfil del organizador, los puntos de entrada de creación de competiciones y noticias MUST habilitarse de inmediato en la sesión activa sin requerir reinicio de la aplicación.
- **FR-008**: Todos los textos del aviso de bloqueo, botones y errores defensivos MUST mostrarse en español y renderizarse sin desbordamientos visuales en pantallas compactas (`320×640`) hasta `130%` de escala tipográfica.

### Key Entities

- **Compuerta de Elegibilidad del Organizador**: Regla de negocio reutilizable que evalúa si el usuario organizador activo cumple el estado de perfil completo antes de habilitar la creación de competiciones o noticias.
- **Aviso Guiado de Perfil Incompleto**: Componente de notificación accionable en español que bloquea la acción restringida, informa el motivo y ofrece navegación en un toque hacia el formulario del organizador.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: El 100% de los intentos de crear competiciones o publicar noticias por un organizador con perfil incompleto resultan bloqueados tanto en los puntos de entrada de interfaz como en la validación defensiva de aplicación, con `0` registros creados sin perfil completo.
- **SC-002**: El 100% de los bloqueos presentan un aviso claro en español y permiten navegar al formulario de datos personales del organizador en `1` toque mediante "Completar perfil".
- **SC-003**: El 100% de los organizadores que completan su perfil quedan habilitados inmediatamente en la misma sesión para crear competiciones y publicar noticias sin reiniciar la aplicación.
- **SC-004**: Los avisos de bloqueo se renderizan sin desbordamientos visuales en resoluciones desde `320×640` con escala de fuente al `130%`.

## Assumptions

- El criterio exacto de completitud del perfil para el rol Organizador es el establecido en HU 29.1 (todos los 13 requisitos obligatorios de identidad, ubicación, organización, edad mínima de 18 años y ambas fotos de cédula).
- La unificación de botones duplicados de creación de competencias dentro del Panel de Organización pertenece a la HU 29.3; esta especificación garantiza el bloqueo completo en cada punto de entrada actualmente existente para crear competencias y noticias.
