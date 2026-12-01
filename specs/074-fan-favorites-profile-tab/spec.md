# Feature Specification: Sistema de Favoritos para Aficionado (Perfil con Avatar y Sugerencias + Pestaña Favoritos en Menú Inferior)

**Feature Branch**: `074-fan-favorites-profile-tab`  
**Created**: 2026-12-01  
**Status**: Draft  
**Input**: User description: "/speckit-specify de Notion HU 30.1 en curso — [Épica 30] HU 30.1: Sistema de Favoritos para Aficionado (Perfil con Avatar y Sugerencias + Tab Favoritos en Menú Inferior) (Notion: 4298442e-3f49-81ec-bc72-c79f0cd68d69)"

## Clarifications

### Session 2026-12-01

- Q: ¿Qué requisitos deben cumplirse para considerar el perfil del Aficionado como "Perfil completo" al guardarlo desde la pestaña Perfil? → A: Solo foto de avatar válida (seleccionar competencias o jugadores sugeridos es opcional; no se exige teléfono ni ciudad).
- Q: ¿En qué posición del menú de navegación inferior debe aparecer la pestaña "Favoritos" para el Aficionado autenticado? → A: Partidos · Favoritos · Noticias · Perfil (segunda posición junto a Partidos, manteniendo Perfil al extremo derecho).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Acceso exclusivo y gestión en la pestaña "Favoritos" del menú inferior (Priority: P1)

Como aficionado autenticado en ViFutbol, quiero contar con una pestaña exclusiva **"Favoritos"** en el menú de navegación inferior tan pronto inicio sesión —sin requisitos de documento de identidad ni datos previos— para acceder desde un único lugar a todas las competencias y jugadores que sigo y gestionar fácilmente mi lista.

**Why this priority**: Es la entrada principal del sistema de seguimiento personalizado del Aficionado y delimita desde el nivel más alto quién puede ver y utilizar Favoritos.

**Independent Test**: Iniciar sesión con rol Aficionado (no visitante) y comprobar que aparece el destino "Favoritos" en el menú inferior; abrir "Favoritos" con una lista poblada (verificando categorías de Competencias y Jugadores con avatar circular, navegación al detalle y acción de dejar de seguir) y en estado vacío; y comprobar que Aficionado Visitante, Organizador, Entrenador, Árbitro y Jugador nunca ven el destino "Favoritos".

**Acceptance Scenarios**:

1. **Given** un usuario autenticado con rol activo Aficionado (no visitante), **When** accede a la pantalla principal de la aplicación, **Then** visualiza la pestaña "Favoritos" en la segunda posición del menú de navegación inferior (`Partidos · Favoritos · Noticias · Perfil`) y puede entrar en ella sin completar datos ni documentos adicionales.
2. **Given** un usuario navegando con estado Visitante o con rol Organizador, Entrenador, Árbitro o Jugador, **When** observa el menú de navegación inferior, **Then** no visualiza la pestaña "Favoritos" en ningún caso.
3. **Given** un Aficionado autenticado que sigue al menos una competencia y un jugador, **When** selecciona la pestaña "Favoritos", **Then** visualiza dos agrupaciones claras: **Competencias** (nombre, formato/estado, acceso directo al detalle y botón para dejar de seguir) y **Jugadores** (avatar circular o inicial de respaldo, nombre, posición, acceso directo a su ficha pública permitida al Aficionado y botón para dejar de seguir).
4. **Given** un Aficionado autenticado que aún no sigue ninguna competencia ni jugador, **When** abre la pestaña "Favoritos", **Then** visualiza un mensaje claro en español invitándolo a seguir competencias o jugadores junto con accesos directos para explorar los directorios correspondientes.

---

### User Story 2 - Completar perfil del Aficionado con foto de avatar y sugerencias de seguimiento (Priority: P1)

Como aficionado autenticado en ViFutbol, quiero completar o editar mi perfil desde mi pestaña Perfil subiendo una foto de avatar desde cámara o galería y eligiendo opcionalmente de una lista sugerida las competencias y jugadores que deseo seguir, para personalizar mi cuenta y poblar mi sección de Favoritos al instante.

**Why this priority**: Permite al Aficionado construir su identidad visual en la plataforma y realizar un onboarding personalizado inmediato sin fricción ni datos sensibles obligatorios.

**Independent Test**: Abrir el flujo de "Completar mi perfil" como Aficionado autenticado, seleccionar o capturar una imagen válida de avatar, marcar una o más competencias y/o jugadores sugeridos, presionar guardar y verificar que el avatar se muestra en Perfil (actualizando el estado del perfil) y los elementos elegidos aparecen de inmediato en la pestaña "Favoritos".

**Acceptance Scenarios**:

1. **Given** un Aficionado autenticado en la pestaña Perfil, **When** accede al flujo de completar o actualizar su perfil, **Then** puede capturar o elegir una foto de avatar desde cámara o galería con vista previa circular en formatos válidos (JPG, PNG o WebP de hasta 5 MB) y revisar una lista sugerida de competencias y jugadores disponibles para seguir.
2. **Given** un Aficionado que selecciona una foto de avatar válida y marca competencias y/o jugadores de las sugerencias, **When** confirma el guardado del perfil (protegido contra pulsaciones repetidas), **Then** la foto de avatar queda guardada y visible en la pestaña Perfil, el estado de completitud del perfil se actualiza y las competencias y jugadores seleccionados quedan guardados de inmediato en "Favoritos".
3. **Given** un Aficionado en el formulario de perfil que elige únicamente una foto de avatar (sin seleccionar sugerencias o sin elementos disponibles en la plataforma), **When** guarda el perfil, **Then** el guardado concluye con éxito sin obligar a seleccionar sugerencias previas.
4. **Given** un Aficionado en el formulario de perfil que rechaza o cancela el permiso de cámara/galería o intenta salir con cambios sin guardar, **When** cancela la captura o pulsa volver, **Then** recibe un aviso claro en español (con confirmación antes de descartar cambios sin guardar) sin perder las selecciones previas ni bloquear el resto de la pantalla.

---

### User Story 3 - Seguir y dejar de seguir competencias y jugadores desde toda la plataforma con persistencia sincronizada (Priority: P1)

Como aficionado autenticado en ViFutbol, quiero poder seguir o dejar de seguir competencias y jugadores tanto desde sus directorios y vistas de detalle como desde la pestaña "Favoritos", manteniendo la información sincronizada entre mi dispositivo y mi cuenta sin duplicados.

**Why this priority**: Asegura coherencia de estado en todos los puntos de contacto del usuario y garantiza disponibilidad offline-first en estadios o canchas con señal intermitente.

**Independent Test**: Como Aficionado autenticado, seguir una competencia desde su directorio o vista de detalle y un jugador desde su directorio o ficha; verificar actualización inmediata en pantalla y en "Favoritos"; cerrar y reabrir sin conexión comprobando la conservación del listado; dejar de seguir desde "Favoritos" verificando desaparición inmediata y sincronización; y confirmar que visitantes u otros roles no pueden persistir favoritos.

**Acceptance Scenarios**:

1. **Given** un Aficionado autenticado consultando un directorio o vista de detalle de una competencia o jugador, **When** pulsa la acción de seguir o dejar de seguir, **Then** el estado visual cambia de inmediato en toda la aplicación, no genera duplicados si ya existía y queda persistido localmente y sincronizado con su cuenta remota cuando hay conexión.
2. **Given** un Aficionado autenticado en la pestaña "Favoritos", **When** toca la tarjeta de una competencia o de un jugador, **Then** navega directamente a su detalle de competencia o a la ficha pública del jugador respetando la ocultación de datos sensibles propia del rol Aficionado.
3. **Given** un usuario en modo Aficionado Visitante o con un rol distinto a Aficionado (Organizador, Entrenador, Árbitro, Jugador), **When** consulta competencias o jugadores, **Then** no dispone de acciones activas para persistir favoritos (`0` cambios persistidos; al Visitante que intente seguir se le invita a iniciar sesión en español).

---

### Edge Cases

- ¿Qué ocurre si el Aficionado consulta "Favoritos" sin conexión a internet? Visualiza el listado completo previamente guardado en el dispositivo (competencias, nombres y avatares disponibles en caché).
- ¿Qué ocurre si el Aficionado intenta seguir/dejar de seguir sin conexión, o si presiona varias veces seguidas el botón de favorito o guardar perfil? Las pulsaciones repetidas no crean operaciones duplicadas; las acciones de seguimiento sin red se conservan en el dispositivo y se sincronizan al recuperar conectividad, mientras la subida de una nueva foto de avatar sin conexión informa claramente en español que requiere internet conservando la selección del formulario.
- ¿Qué ocurre si el usuario selecciona un archivo de imagen corrupto, formato no permitido o superior a `5 MB`? Se rechaza antes de enviarlo mostrando un mensaje comprensible en español sin perder el estado del formulario.
- ¿Qué ocurre si la plataforma aún no tiene competencias o jugadores registrados al abrir "Completar perfil"? La sección de sugerencias muestra un mensaje informativo amigable y permite guardar el avatar sin bloqueos.
- ¿Qué ocurre cuando el Aficionado elimina el último elemento de su lista en "Favoritos"? La vista transiciona de forma inmediata al estado vacío con accesos directos de exploración.
- ¿Qué ocurre si una competencia o jugador seguido deja de estar disponible o es eliminado en la plataforma, o si el Aficionado decide eliminar su cuenta? Los listados omiten o manejan de forma segura referencias ausentes sin fallos visuales, y al eliminar la cuenta del Aficionado se eliminan en cascada todos sus favoritos y su perfil.
- ¿Qué ocurre en pantallas móviles compactas (`320×640`) o con escala de fuente al `130%`? Las 4 pestañas del menú inferior para el Aficionado autenticado, las tarjetas de "Favoritos" y el formulario de perfil se renderizan sin desbordamientos, solapamientos ni etiquetas inaccesibles.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: El sistema MUST habilitar la funcionalidad completa de Favoritos (pestaña "Favoritos" ubicada en segunda posición del menú inferior: `Partidos · Favoritos · Noticias · Perfil`, y controles de seguir/dejar de seguir competencias y jugadores) exclusivamente para el usuario con rol activo **Aficionado** autenticado.
- **FR-002**: El sistema MUST requerir únicamente una sesión iniciada activa como **Aficionado** (no visitante) para acceder a "Favoritos" y gestionar seguimientos, sin exigir documento de identidad ni datos personales adicionales previos.
- **FR-003**: El sistema MUST ocultar la pestaña "Favoritos" y deshabilitar cualquier mutación de favoritos para usuarios **Aficionado Visitante** y para los roles **Organizador**, **Entrenador**, **Árbitro** y **Jugador** (invitando al Visitante en español a iniciar sesión si intenta seguir una competencia o jugador, con `0` cambios persistidos).
- **FR-004**: El sistema MUST ofrecer al Aficionado autenticado un flujo accesible desde su Perfil para capturar o seleccionar una foto de avatar desde cámara o galería (formatos JPG, PNG o WebP hasta `5 MB`) con vista previa circular, persistiéndola en su cuenta y mostrándola en la pestaña Perfil; guardar una foto de avatar válida MUST ser el único requisito obligatorio para marcar el perfil del Aficionado como completo ("Perfil completo"), sin exigir teléfono, ciudad ni documentos de identidad.
- **FR-005**: El flujo de completar o editar perfil del Aficionado MUST presentar una lista sugerida de competencias y jugadores disponibles para marcar múltiples seguimientos opcionales durante el guardado del perfil.
- **FR-006**: La pestaña "Favoritos" MUST mostrar los elementos seguidos agrupados claramente por categoría (**Competencias** con nombre, formato/estado, acceso directo al detalle y opción de dejar de seguir; y **Jugadores** con avatar circular o respaldo de iniciales, nombre, posición, acceso directo a su ficha pública y opción de dejar de seguir).
- **FR-007**: Cuando el Aficionado no siga ninguna competencia ni jugador, la pestaña "Favoritos" MUST mostrar un estado vacío claro en español con invitaciones y accesos directos para explorar competencias y jugadores.
- **FR-008**: El sistema MUST permitir seguir y dejar de seguir competencias y jugadores desde el flujo de perfil del Aficionado, los directorios/detalles de competencias, los directorios/fichas de jugadores y la pestaña "Favoritos", manteniendo sincronizado el estado visible entre vistas y evitando duplicados (operación idempotente por usuario y objetivo).
- **FR-009**: El sistema MUST persistir los favoritos del Aficionado con enfoque offline-first en almacenamiento local y sincronización con la cuenta remota del usuario bajo aislamiento estricto por usuario autenticado y limpieza en cascada ante eliminación de cuenta.
- **FR-010**: Todos los flujos de perfil y favoritos MUST manejar estados de carga, contenido, vacío, error con recuperación y confirmación de éxito; evitar envíos duplicados por pulsaciones repetidas; conservar cambios al pasar a segundo plano o recrear pantalla; advertir ante salidas con cambios sin guardar; y responder ante permisos de cámara/galería denegados o revocados.
- **FR-011**: Al navegar desde la pestaña "Favoritos" hacia la ficha de un jugador seguido, el sistema MUST aplicar estrictamente las restricciones de visibilidad pública del rol Aficionado, impidiendo la exposición de datos personales sensibles o documentos de identidad.
- **FR-012**: Todos los textos visibles, mensajes de error, confirmaciones, descripciones de accesibilidad y estados vacíos MUST presentarse en español, no depender exclusivamente del color ni de gestos y renderizarse sin desbordamientos visuales en pantallas desde `320×640` hasta `130%` de escala tipográfica.

### Key Entities *(include if feature involves data)*

- **Favorito del Aficionado**: Relación de seguimiento entre un Aficionado autenticado y una entidad deportiva pública (Competencia o Jugador), compuesta por tipo de objetivo, identificador único del objetivo y fecha de seguimiento, única por combinación de usuario, tipo e identificador.
- **Perfil del Aficionado**: Datos de personalización del Aficionado autenticado, incluyendo imagen de avatar, estado de completitud del perfil y vínculo con su cuenta de usuario.
- **Sugerencias de Seguimiento**: Selección curada o disponible de competencias y jugadores activos presentados al Aficionado durante la configuración de su perfil para iniciar su lista de favoritos.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: El `100%` de los usuarios con rol Aficionado autenticado ven y abren la pestaña "Favoritos" en el menú inferior inmediatamente tras iniciar sesión sin bloqueos adicionales, mientras el `100%` de visitantes y de usuarios en otros cuatro roles nunca visualizan la pestaña ni pueden persistir favoritos (`0` escrituras no autorizadas).
- **SC-002**: Un Aficionado autenticado completa su perfil con foto de avatar y selección opcional de competencias y/o jugadores sugeridos en menos de `2` minutos, visualizando el avatar actualizado en Perfil y los elementos seguidos en "Favoritos" de forma inmediata.
- **SC-003**: El `100%` de las acciones de seguir o dejar de seguir desde directorios, vistas de detalle, perfil del Aficionado y pestaña "Favoritos" reflejan el cambio visible en menos de `1` segundo, producen `0` duplicados y se conservan íntegramente tras cerrar y reabrir la aplicación con o sin conexión.
- **SC-004**: El `100%` de los accesos a fichas de jugadores seguidos desde "Favoritos" mantienen `0` exposiciones de documentos o datos personales sensibles restringidos al rol Aficionado.
- **SC-005**: La barra de navegación inferior con cuatro destinos para Aficionado autenticado, la vista de "Favoritos" (con datos y vacía) y el formulario de perfil se renderizan en español con `0` desbordamientos ni recortes en resoluciones desde `320×640` a `130%` de escala de fuente.

## Assumptions

- La selección de competencias y jugadores en la lista de sugerencias al completar perfil es opcional (`0` o más seleccionados) para permitir completar el perfil con solo la foto de avatar o cuando aún no haya competencias/jugadores registrados.
- La carga y guardado de una foto de avatar válida (JPG, PNG o WebP hasta `5 MB`) completa el perfil del Aficionado sin exigir teléfono, ciudad ni documentos adicionales, y permite su actualización posterior desde Perfil.
- Los seguimientos de equipos previos existentes en la plataforma (si los hubiera) permanecen compatibles y sin alteración; el alcance funcional de esta especificación cubre favoritos de **competencias** y **jugadores**.
- La subida inicial o actualización de la foto de avatar requiere conectividad de red; si el usuario está sin conexión, se conserva la vista previa/selección local y se informa claramente en español para reintentar al recuperar conexión.
