# Feature Specification: Visualización Restringida de Ficha del Jugador para Aficionado

**Feature Branch**: `067-fan-restricted-player-dossier`  
**Created**: 2026-11-27  
**Status**: Draft  
**Input**: User description: "/speckit-specify de Notion HU 28.2 en curso — [Épica 28] HU 28.2: Visualización Restringida de Ficha del Jugador para Aficionado (Avatar, Nombre, Edad, Demografía y Perfil Táctico) (Notion: 4258442e-3f49-81f8-ac08-c9d49ebfdca9)"

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Consulta de ficha pública del jugador para Aficionado (autenticado o visitante) (Priority: P1)

Como usuario con rol Aficionado (con sesión iniciada o en modo visitante/invitado), quiero abrir la ficha de cualquier jugador del campeonato y visualizar únicamente su avatar circular, nombre completo, edad calculada, información demográfica y perfil táctico, manteniendo ocultos sus datos sensibles y controles de edición.

**Why this priority**: Garantiza el principio de privacidad de datos personales y documentación de identidad desde el primer contacto del público general con los perfiles deportivos de los jugadores.

**Independent Test**: Abrir la ficha de un jugador con perfil completo (incluyendo documento de identidad, teléfono, correo y fotografías de cédula) bajo rol Aficionado autenticado y bajo sesión visitante sin autenticar; confirmar que solo se muestran avatar, nombre completo, edad, demografía y perfil táctico, sin número de documento, contacto, sección de documentación ni botón de edición.

**Acceptance Scenarios**:

1. **Given** un usuario autenticado con rol Aficionado, **When** abre la ficha de un jugador que tiene datos personales completos, **Then** visualiza únicamente el avatar circular (o respaldo limpio si no hay foto), nombre completo, edad calculada, sección de Información Demográfica (sexo, fecha de nacimiento, tipo de sangre, departamento y municipio) y sección de Perfil Táctico (posición principal y posiciones secundarias).
2. **Given** un usuario navegando en modo visitante sin sesión iniciada, **When** abre la ficha de un jugador, **Then** recibe exactamente la misma vista pública restringida que el Aficionado autenticado.
3. **Given** cualquier Aficionado (autenticado o visitante) consultando la ficha de un jugador, **When** inspecciona toda la pantalla de detalle, **Then** no visualiza número de documento de identidad, teléfono, correo electrónico, sección de Documentación, fotos de cédula ni controles de edición o administración.

---

### User Story 2 - Prevención de exposición y descarga de documentos privados (Priority: P1)

Como responsable de la privacidad de los jugadores, quiero garantizar que cuando un Aficionado o visitante abra la ficha de un jugador que posee fotos de documento cargadas en almacenamiento privado, el sistema jamás solicite, resuelva ni exponga enlaces de acceso temporal a dichos documentos y enmascare los campos sensibles de extremo a extremo.

**Why this priority**: Evitar fugas silenciosas de información o solicitudes innecesarias de medios privados es un requisito crítico de seguridad y cumplimiento de privacidad.

**Independent Test**: Abrir la ficha de un jugador que tiene rutas de documento frontal y posterior asignadas usando rol Aficionado y modo visitante; comprobar que el conteo de solicitudes de enlaces temporales para documentos privados es cero y que la sección documental ni siquiera se construye en pantalla.

**Acceptance Scenarios**:

1. **Given** un jugador con fotografías frontal y posterior de su documento de identidad almacenadas de forma privada, **When** un Aficionado autenticado o visitante abre su ficha, **Then** el sistema realiza cero solicitudes para obtener enlaces firmados o temporales de esos archivos y no muestra miniaturas ni visores documentales.
2. **Given** una respuesta de consulta de perfil del jugador para un observador con rol Aficionado o visitante, **When** se entregan los datos del jugador al cliente, **Then** los campos sensibles (número de documento, teléfono, correo y rutas documentales) permanecen excluidos o enmascarados de extremo a extremo.

---

### User Story 3 - Navegación consistente desde listados públicos (Priority: P2)

Como usuario Aficionado o visitante, quiero tocar cualquier tarjeta o fila de jugador desde el Directorio de Jugadores o desde la Plantilla del Equipo para llegar directamente en un toque a su ficha pública filtrada por rol, con todos los textos en español y lectura cómoda en pantallas móviles compactas.

**Why this priority**: Unifica la experiencia de descubrimiento deportivo del aficionado en todos los listados públicos sin duplicar vistas ni exponer rutas administrativas.

**Independent Test**: Desde el Directorio de Jugadores y desde la pestaña Plantilla del Equipo como Aficionado o visitante, tocar un jugador y verificar la navegación en un paso hacia su ficha pública en español sin desbordamientos a 320×640 y escala de texto del 130%.

**Acceptance Scenarios**:

1. **Given** un Aficionado o visitante en el Directorio de Jugadores, **When** toca un jugador de la lista, **Then** navega directamente a la ficha pública restringida mostrando solo avatar, nombre, edad, demografía y perfil táctico.
2. **Given** un Aficionado o visitante en la Plantilla del Equipo, **When** toca la tarjeta de un jugador en cualquier bloque táctico, **Then** navega directamente a la misma ficha pública restringida con textos 100% en español y sin desbordamientos visuales en pantallas compactas o con tipografía ampliada.

---

### Edge Cases

- ¿Qué ocurre cuando el usuario navega en modo visitante/invitado sin sesión autenticada? El contexto de visibilidad asume por defecto el nivel restringido de Aficionado y oculta toda información sensible y documental.
- ¿Qué ocurre cuando faltan campos públicos opcionales del jugador (sin foto de avatar, sin fecha de nacimiento/edad, sin posiciones secundarias o sin departamento/municipio)? Se muestran valores de respaldo claros en español (por ejemplo, "No registrado" e iniciales del jugador en el avatar) sin errores visuales ni espacios rotos.
- ¿Qué ocurre cuando un usuario cambia de rol Organizador o Entrenador a rol Aficionado durante la sesión? Las aperturas posteriores de fichas de jugadores dejan de mostrar número de documento, contacto y documentación oficial de inmediato y no emiten peticiones de enlaces firmados.
- ¿Qué ocurre en dispositivos compactos (320×640) o con accesibilidad de texto ampliado al 130%? Todas las tarjetas públicas (encabezado, demografía y perfil táctico) se ajustan verticalmente sin desbordamientos ni recortes de texto.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: El sistema MUST permitir que usuarios autenticados con rol Aficionado y usuarios en modo visitante/invitado consulten la ficha pública de un jugador en modo estricto de solo lectura.
- **FR-002**: Para observadores con rol Aficionado o en modo visitante, la ficha MUST mostrar exclusivamente: avatar circular (o respaldo con iniciales), nombre completo, edad calculada, sección de Información Demográfica (sexo, fecha de nacimiento, tipo de sangre, departamento y municipio) y sección de Perfil Táctico (posición principal y posiciones secundarias).
- **FR-003**: Para observadores con rol Aficionado o en modo visitante, el sistema MUST ocultar completamente número de documento de identidad, teléfono, correo electrónico, sección de Documentación oficial, fotografías de cédula (frontal y posterior) y cualquier botón de edición o administración.
- **FR-004**: El sistema MUST abstenerse de emitir solicitudes para generar o recuperar enlaces de acceso temporal a documentos privados de identidad cuando el rol efectivo del observador sea Aficionado o visitante.
- **FR-005**: Al seleccionar un jugador desde el Directorio de Jugadores o desde la Plantilla del Equipo, el sistema MUST abrir la ficha pública restringida correspondiente en un solo paso de navegación.
- **FR-006**: Cuando el jugador no tenga registrados campos públicos opcionales (foto de avatar, fecha de nacimiento, datos demográficos o posiciones secundarias), el sistema MUST mostrar estados de respaldo claros en español sin fallos de renderizado.
- **FR-007**: El sistema MUST presentar el 100% de encabezados, etiquetas, chips tácticos y mensajes de respaldo de la vista pública en español.
- **FR-008**: La ficha pública MUST adaptarse sin desbordamiento ni recorte de texto en pantallas móviles compactas (desde 320 px de ancho) y con escalas de texto de accesibilidad ampliadas hasta el 130%.

### Key Entities

- **Ficha Pública del Jugador**: Proyección de solo lectura que agrupa identidad pública (avatar, nombre completo, edad calculada), datos demográficos permitidos (sexo, fecha de nacimiento, tipo de sangre, departamento, municipio) y perfil táctico (posición principal y posiciones secundarias), excluyendo explícitamente identificador de documento, contacto privado y referencias documentales.
- **Contexto de Visibilidad del Observador**: Estado efectivo del rol del usuario que consulta la ficha (Aficionado autenticado o visitante sin sesión), el cual determina la supresión total de datos sensibles y de solicitudes de documentos privados.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: El 100% de las fichas abiertas por usuarios Aficionados o visitantes muestran avatar, nombre completo, edad, demografía y perfil táctico con 0% de exposición de número de documento, teléfono, correo, fotos de cédula o acciones de edición.
- **SC-002**: Se registran 0 solicitudes de acceso temporal a documentos privados de identidad cuando un Aficionado o visitante abre la ficha de cualquier jugador, incluso si el jugador tiene documentos cargados.
- **SC-003**: Los usuarios Aficionados o visitantes acceden a la ficha pública de un jugador en 1 toque desde el Directorio de Jugadores y desde la Plantilla del Equipo.
- **SC-004**: El 100% de los textos visibles de la ficha pública están en español y superan la verificación visual sin desbordamientos en resoluciones desde 320×640 con escala de fuente al 130%.

## Assumptions

- Las sesiones en modo visitante/invitado sin usuario autenticado heredan exactamente las mismas reglas de visibilidad restringida que el rol Aficionado autenticado.
- El tipo de sangre (RH) forma parte de la tarjeta pública de Información Demográfica permitida según la regla 1 de HU 28.2, mientras que número de documento, teléfono, correo y fotos de cédula quedan estrictamente prohibidos.
- La protección de acceso para otros roles no privilegiados (como Árbitro u otro Jugador viendo a un compañero o rival) sigue aplicando las mismas restricciones base de privacidad definidas previamente; esta especificación centra su alcance en garantizar de extremo a extremo la experiencia del Aficionado y visitante según HU 28.2.
