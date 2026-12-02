# Feature Specification: Visualización de Ficha Completa del Jugador para Organizador y Entrenador (RBAC)

**Feature Branch**: `066-player-full-dossier-rbac`

**Created**: 2026-11-27

**Status**: Draft

**Input**: User description: "/speckit-specify de Notion HU 28.1 en curso — [Épica 28] HU 28.1: Visualización de Ficha Completa del Jugador para Organizador y Entrenador (RBAC)"

## Clarifications

### Session 2026-11-27

- Q: Cuando un usuario con un rol distinto a Organizador, Entrenador o el propio titular (por ejemplo, Árbitro, otro Jugador o Aficionado) toca un jugador en el Directorio o en la Plantilla del Equipo, ¿qué debe mostrar la ficha del jugador en esta entrega? → A: Mostrar la vista restringida (ocultando documento, contacto y fotos de cédula) para cualquier rol distinto de Organizador, Entrenador o el propio jugador.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Consulta de Ficha Completa del Jugador por Organizador y Entrenador (Priority: P1)

Como usuario autenticado con rol Organizador o Entrenador, quiero consultar la ficha completa de cualquier jugador en modo solo lectura para verificar su identidad, datos demográficos, perfil táctico y documentación oficial durante la gestión de equipos y campeonatos.

**Why this priority**: Es la capacidad central de verificación deportiva y administrativa de la historia: permite a organizadores y entrenadores auditar identidad, edad, contacto, posiciones y cédula oficial sin depender de capturas externas.

**Independent Test**: Se puede probar autenticándose como Organizador y como Entrenador, abriendo la ficha de un jugador con perfil completo y verificando que se muestran en modo solo lectura (sin botón "Editar") el encabezado de identidad, la información demográfica completa, el perfil táctico y la sección de documentación con ambos lados de la cédula.

**Acceptance Scenarios**:

1. **Given** que el usuario tiene sesión activa con rol Organizador o Entrenador, **When** abre la ficha de un jugador con datos completos, **Then** visualiza la pantalla en modo solo lectura (sin botón "Editar") con el encabezado de identidad: avatar circular, nombre completo, edad calculada, número de documento y datos de contacto (teléfono/correo cuando existan).
2. **Given** que un Organizador o Entrenador visualiza la ficha de un jugador, **When** inspecciona la sección de Información Demográfica y Perfil Táctico, **Then** visualiza sexo, fecha de nacimiento, tipo de sangre (RH), departamento, municipio, posición principal y posiciones secundarias.
3. **Given** que el propio jugador consulta su resumen personal desde su perfil, **When** visualiza su propia ficha, **Then** conserva acceso completo y mantiene disponible la acción de edición sobre sus propios datos.

---

### User Story 2 - Visualización Segura y Zoom de Documentación Oficial (Cédula por Ambos Lados) (Priority: P1)

Como Organizador o Entrenador, quiero ver las fotografías de ambos lados de la cédula colombiana del jugador mediante enlaces temporales seguros y poder ampliarlas con zoom para validar la autenticidad del documento.

**Why this priority**: La verificación documental es el control crítico para evitar suplantación de identidad y validar categorías de edad en campeonatos oficiales, protegiendo al mismo tiempo el almacenamiento privado frente a roles no autorizados.

**Independent Test**: Se puede probar abriendo la ficha de un jugador con cédula cargada en almacenamiento privado como Organizador o Entrenador, verificando la generación de enlaces temporales seguros, la renderización de ambas caras y la apertura del visor con zoom al tocar cada imagen; y verificando que roles no autorizados no acceden a esta documentación.

**Acceptance Scenarios**:

1. **Given** que un Organizador o Entrenador abre la ficha de un jugador con cédula cargada en almacenamiento privado, **When** se carga la sección de Documentación Oficial, **Then** el sistema obtiene enlaces firmados temporales válidos y renderiza la vista previa de la cara frontal y posterior de la cédula.
2. **Given** que el Organizador o Entrenador visualiza una vista previa de la cédula, **When** toca la imagen frontal o posterior, **Then** se abre un visor ampliado interactivo con zoom para inspeccionar el documento en detalle.
3. **Given** que un usuario con rol distinto a Organizador, Entrenador o el propio jugador intenta acceder a la documentación privada de un jugador, **When** el sistema evalúa permisos en interfaz y servidor, **Then** el acceso a documentos privados, número de documento y datos de contacto queda bloqueado.

---

### User Story 3 - Puntos de Entrada Unificados desde Directorio, Plantillas y Panel Técnico (Priority: P2)

Como Organizador o Entrenador, quiero poder tocar cualquier jugador desde el Directorio de Jugadores, la pestaña de Plantilla del Equipo, la gestión de Planilla del Equipo o la Plantilla Posicional del Panel Técnico para abrir directamente su ficha detallada.

**Why this priority**: Unifica la experiencia de consulta en todos los listados donde aparece un jugador, evitando navegación manual o vistas inconsistentes.

**Independent Test**: Se puede probar tocando una fila/tarjeta de jugador en cada uno de los cuatro puntos de entrada (Directorio de Jugadores, Plantilla del Equipo, Planilla del Equipo y Panel Técnico del Entrenador) y verificando que todos navegan a la ficha del jugador correspondiente respetando el rol del observador.

**Acceptance Scenarios**:

1. **Given** que un Organizador o Entrenador navega por el Directorio de Jugadores, la pestaña de Plantilla del Equipo, el detalle de Planilla del Equipo o la sección de Plantilla Posicional del Panel Técnico, **When** toca a cualquier jugador listado, **Then** se abre la ficha de detalle del jugador seleccionado en modo solo lectura respetando su rol activo.
2. **Given** que el Organizador o Entrenador regresa desde la ficha del jugador, **When** presiona el botón de volver, **Then** regresa a la pantalla anterior conservando su contexto y posición de listado.

---

### Edge Cases

- ¿Qué ocurre si el jugador seleccionado fue registrado manualmente en una plantilla sin cuenta de usuario asociada o sin haber completado aún sus datos personales o fotos de cédula? La ficha debe abrir igualmente sin fallos, mostrando los datos disponibles (nombre, número de documento si existe, posición principal) y etiquetas claras en español ("No registrado" / "Sin documento cargado") para los campos o documentos faltantes.
- ¿Qué ocurre si falla la obtención de un enlace firmado o el dispositivo está sin conexión a internet al abrir la sección de Documentación? La ficha debe mantener visibles los datos textuales en caché, mostrar un estado de error recuperable en español en la vista de documento y permitir reintentar sin cerrar la pantalla ni exponer errores técnicos crudos.
- ¿Qué ocurre con la privacidad y los registros cuando se cargan cédulas privadas? Los enlaces firmados y números de documento no deben exponerse en mensajes de error visibles ni en registros de depuración, y las reglas de seguridad del servidor deben impedir que usuarios sin rol `organizer` o `coach` (distintos del propietario) lean o firmen esos documentos.
- ¿Qué ocurre en pantallas compactas o con texto escalado al 130%? Las tarjetas de identidad, demografía, chips de posiciones y miniaturas de cédula deben adaptarse sin desbordamiento horizontal ni recorte de texto, manteniendo áreas táctiles mínimas de 48×48 dp para acciones interactivas y visor de zoom.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: El sistema MUST autorizar la visualización de la ficha completa del jugador únicamente a usuarios autenticados con rol **Organizador**, **Entrenador** o al **propio jugador** consultando su perfil personal (RBAC); cualquier otro rol (Árbitro, otro Jugador o Aficionado) MUST recibir la vista restringida que oculta número de documento, datos de contacto y documentación oficial.
- **FR-002**: La ficha completa para Organizador y Entrenador MUST presentarse estrictamente en modo **solo lectura**, ocultando cualquier botón o acción de edición del perfil personal del jugador.
- **FR-003**: El encabezado de identidad de la ficha completa MUST mostrar el avatar circular del jugador (o respaldo visual con iniciales si no tiene foto), nombre completo, edad calculada a partir de la fecha de nacimiento, número de documento y datos de contacto (teléfono y/o correo si están registrados).
- **FR-004**: La sección de Información Demográfica MUST mostrar sexo, fecha de nacimiento formateada en español, tipo de sangre (RH), departamento y municipio (con respaldo claro en español para valores no registrados).
- **FR-005**: La sección de Perfil Táctico MUST mostrar la posición principal y todas las posiciones secundarias del jugador en formato de etiquetas tácticas legibles.
- **FR-006**: La sección de Documentación Oficial MUST solicitar enlaces firmados temporales seguros para ambas caras de la cédula colombiana (anverso y reverso), renderizar sus vistas previas y permitir abrir un visor ampliado con zoom al tocar cada documento.
- **FR-007**: El sistema MUST unificar la navegación a la ficha del jugador al tocar un jugador desde los cuatro puntos de entrada: Directorio de Jugadores, pestaña de Plantilla del Equipo, pantalla de gestión de Planilla del Equipo y sección de Plantilla Posicional del Panel Técnico.
- **FR-008**: Las reglas de seguridad del servidor sobre los datos de jugadores y el almacenamiento privado de documentos MUST autorizar la lectura y generación de enlaces firmados a usuarios autenticados con rol `organizer` o `coach` (además del propio titular), manteniendo el bloqueo para cualquier otro rol.
- **FR-009**: Cuando falten datos demográficos o documentos, o falle la carga de imágenes por red/offline, el sistema MUST presentar estados vacíos o de error claros en español con opción de reintento sin bloquear la visualización del resto de la ficha.
- **FR-010**: Todos los títulos, etiquetas, mensajes de estado y accesibilidad visibles al usuario MUST estar en español y centralizados mediante el sistema de localización de la aplicación.

### Key Entities *(include if feature involves data)*

- **Ficha del Jugador (Player Dossier)**: Vista consolidada de solo lectura que combina los datos de inscripción deportiva (nombre, número de documento, dorsal, posición principal, equipo) con el perfil personal del usuario jugador (avatar, contacto, fecha de nacimiento, sexo, tipo de sangre, departamento, municipio, posiciones secundarias y rutas de cédula frontal/posterior).
- **Política de Visibilidad por Rol**: Regla RBAC que determina qué secciones de la ficha son visibles según el rol del observador (`Organizador`, `Entrenador`, propietario vs roles restringidos).

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: El 100% de los usuarios con rol Organizador o Entrenador pueden abrir la ficha completa en modo solo lectura en 1 toque desde cualquiera de los 4 listados de jugadores y visualizar las 4 secciones (Identidad, Demografía, Perfil Táctico y Documentación).
- **SC-002**: El 100% de las cédulas cargadas en almacenamiento privado se visualizan con enlaces firmados temporales y soporte de zoom interactivo para Organizador y Entrenador, manteniendo 0% de acceso a documentos privados para roles no autorizados.
- **SC-003**: El 100% de las fichas de jugadores con datos incompletos o en condición offline se renderizan sin fallos ni desbordamientos visuales en pantallas compactas con texto escalado hasta 130%.
- **SC-004**: El 0% de las consultas de ficha de terceros por parte de Organizador o Entrenador muestran controles de edición sobre los datos personales del jugador.

## Assumptions

- La visualización restringida específica para el rol Aficionado (ocultando documento, contacto y cédula) se detallará y completará en la historia siguiente (`HU 28.2`), aunque esta historia ya establece la política RBAC base para que solo Organizador, Entrenador y titular accedan a la vista completa y a los documentos privados.
- Los jugadores vinculados a una cuenta de usuario (`user_accounts`) pueden tener su perfil personal completo en `user_accounts` (incluyendo `role_profile` con avatar, demografía y rutas en el bucket privado `player-documents`), mientras que jugadores registrados manualmente sin cuenta vinculada mostrarán únicamente los campos disponibles en `players`.
- Todos los textos visibles se centralizan en español en la capa de localización y el código técnico y pruebas automatizadas se escriben en inglés según la Constitución del proyecto.
