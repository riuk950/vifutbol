# Feature Specification: Perfil Completo del Organizador: Datos de Cédula Colombiana, Escaneo Dual y Fotos por Ambos Lados

**Feature Branch**: `069-organizer-full-profile-id`  
**Created**: 2026-11-30  
**Status**: Draft  
**Input**: User description: "/speckit-specify de Notion HU 29.1 en curso — [Épica 29] HU 29.1: Perfil Completo del Organizador: Datos de Cédula Colombiana, Escaneo Dual y Fotos por Ambos Lados (Notion: 4288442e-3f49-81b3-b4de-c86cc55421c2)"

## Clarifications

### Session 2026-11-30

- Q: ¿Debe exigirse una edad mínima de 18 años para completar el perfil de Organizador, igual que en los roles de Entrenador y Árbitro? → A: Sí, exigir mínimo 18 años cumplidos (`>= 18 años`), consistente con Entrenador y Árbitro.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Formulario dedicado de perfil completo del Organizador con cédula colombiana y datos de organización (Priority: P1)

Como organizador autenticado en ViFutbol cuyo perfil aún está incompleto, quiero acceder desde la pestaña de Perfil a un formulario dedicado que reúna mis datos personales de cédula colombiana, ubicación en Colombia, captura de ambos lados del documento y los datos propios de mi organización, para acreditar oficialmente mi identidad en la plataforma.

**Why this priority**: Sin un formulario unificado que capture tanto los datos legales de identidad como los institucionales del organizador, no es posible validar quién administra los campeonatos.

**Independent Test**: Iniciar sesión con rol Organizador y perfil incompleto, pulsar "Completar perfil" en la pestaña Perfil y verificar la navegación a la pantalla dedicada del organizador mostrando todos los campos de cédula colombiana, departamento y municipio, captura frontal/posterior y campos de nombre de organización y ciudad base, con validación en español cuando falten datos obligatorios.

**Acceptance Scenarios**:

1. **Given** un usuario autenticado con rol Organizador y perfil incompleto, **When** presiona "Completar perfil" en la pestaña Perfil, **Then** navega a la pantalla dedicada de datos personales del organizador mostrando los campos de identidad (documento, primer nombre, segundo nombre opcional, primer apellido, segundo apellido opcional, sexo, fecha de nacimiento, tipo de sangre RH, teléfono), ubicación (departamento y municipio de Colombia), captura frontal/posterior de la cédula y datos propios del organizador (nombre de la organización y ciudad base).
2. **Given** que el organizador omite al menos un campo obligatorio personal, de ubicación o de organización, **When** presiona "Guardar perfil", **Then** el sistema detiene el envío y muestra mensajes de validación específicos en español señalando exactamente qué campos faltan.

---

### User Story 2 - Escaneo dual de cédula colombiana, captura de ambas caras y persistencia atómica (Priority: P1)

Como organizador diligenciando mi perfil, quiero escanear mi cédula colombiana (tanto por código posterior como por zona de lectura mecánica frontal), capturar y previsualizar las fotografías del frente y el reverso, y guardar todo atómicamente en la nube para que mi perfil pase a estado completo sin fricción ni duplicidad de registros.

**Why this priority**: El escaneo dual acelera el registro sin errores de digitación, y la captura obligatoria de ambas caras junto con la persistencia atómica garantizan respaldo documental verificable.

**Independent Test**: En el formulario del organizador, simular un escaneo dual exitoso, capturar o seleccionar fotos frontal y posterior de la cédula, verificar la validación cuando falte cualquiera de las dos caras y guardar con conectividad activa comprobando la carga en almacenamiento privado, actualización atómica del perfil y transición del estado en Perfil a "Perfil completo".

**Acceptance Scenarios**:

1. **Given** un organizador en el formulario de datos personales, **When** realiza el escaneo dual de su cédula colombiana, **Then** el sistema autocompleta documento, nombres, apellidos, fecha de nacimiento, sexo y tipo de sangre RH, manteniendo editable cualquier campo antes de guardar.
2. **Given** que el organizador ha diligenciado todos los campos pero omite la foto frontal o la foto posterior de la cédula, **When** presiona "Guardar perfil", **Then** el sistema bloquea el envío e informa en español qué fotografía del documento falta por capturar.
3. **Given** que el organizador completó todos los campos obligatorios, datos de organización y ambas fotos con conexión a internet, **When** presiona "Guardar perfil", **Then** las fotografías se cargan de forma privada y restringida al propietario, la cuenta y el perfil de organizador se actualizan atómicamente y la pestaña Perfil pasa a mostrar estado "Perfil completo".

---

### User Story 3 - Pantalla resumen de perfil del Organizador, edición y resiliencia móvil (Priority: P2)

Como organizador con perfil completo, quiero consultar mis datos personales, de organización y las vistas previas de ambas caras de mi cédula desde una pantalla resumen con opción de edición, y recibir mensajes claros en español ante permisos denegados o fallos de red sin perder la información ingresada.

**Why this priority**: Permite al organizador auditar y actualizar sus credenciales acreditadas, cumpliendo además los criterios de resiliencia ante conectividad intermitente, doble pulsación y permisos móviles.

**Independent Test**: Abrir la pantalla resumen con un organizador que tiene perfil completo, verificar la carga de vistas previas firmadas con zoom y el botón "Editar" hacia el formulario precargado; adicionalmente probar denegación de permisos de cámara/galería, pulsaciones rápidas repetidas al guardar, pérdida de red y diseño compacto `320×640` al `130%` de escala de texto.

**Acceptance Scenarios**:

1. **Given** un organizador con perfil completo, **When** accede a su resumen desde la pestaña Perfil, **Then** visualiza su encabezado de identidad, datos demográficos, nombre de organización, ciudad base, vistas previas de frente y reverso de su cédula con opción de zoom y un botón "Editar" que reabre el formulario precargado.
2. **Given** que el organizador niega el permiso de cámara o galería, **When** intenta capturar o seleccionar una fotografía del documento, **Then** el sistema muestra una guía clara en español sin cerrar ni bloquear la pantalla.
3. **Given** una pérdida de conexión o doble pulsación rápida sobre "Guardar perfil", **When** intenta guardar, **Then** el sistema aplica bloqueo de envío único evitando peticiones duplicadas y conserva todos los datos escritos junto con un mensaje recuperable en español si falla la red.

---

### Edge Cases

- ¿Qué ocurre cuando el organizador ingresa una fecha de nacimiento que corresponde a menor de 18 años (`< 18 años`)? El formulario impide el guardado y muestra un mensaje claro en español indicando que el organizador debe ser mayor de edad (`>= 18 años`).
- ¿Qué ocurre cuando el organizador deja vacíos el segundo nombre o el segundo apellido? El formulario lo permite sin errores, ya que ambos son campos opcionales.
- ¿Qué ocurre si el escaneo de la cédula no logra leer todos los campos o la imagen está borrosa? El usuario puede reintentar el escaneo o completar/corregir manualmente los campos sin perder fotografías ya adjuntadas.
- ¿Qué ocurre si el organizador niega el permiso de cámara o galería de forma permanente? La pantalla muestra un mensaje orientativo en español indicando cómo habilitar el permiso o usar la fuente alternativa sin perder el progreso del formulario.
- ¿Qué ocurre si el usuario pulsa repetidamente "Guardar perfil" mientras se suben las fotos? Un bloqueo de vuelo único deshabilita envíos concurrentes hasta recibir respuesta o fallo.
- ¿Qué ocurre si falla la conexión al guardar o cargar vistas previas en la pantalla resumen? El formulario conserva todos los datos diligenciados y permite reintentar; la pantalla resumen ofrece opción de reintento ante error al cargar miniaturas.
- ¿Qué ocurre en pantallas móviles compactas (`320×640`) o con escala de fuente al `130%`? Tanto el formulario como la pantalla resumen se desplazan verticalmente con todos sus controles accesibles sin desbordamientos.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: El sistema MUST ofrecer una pantalla de formulario dedicada para completar y editar el perfil del usuario con rol Organizador, accesible desde la pestaña Perfil cuando el perfil está incompleto o al pulsar editar desde el resumen.
- **FR-002**: El formulario del organizador MUST solicitar todos los campos de identidad colombiana obligatorios (número de documento, primer nombre, primer apellido, sexo, fecha de nacimiento con edad mínima de `18 años` cumplidos, tipo de sangre RH y teléfono), campos opcionales (segundo nombre y segundo apellido), ubicación en Colombia (departamento y municipio) y datos institucionales obligatorios del organizador (nombre de la organización y ciudad base).
- **FR-003**: El formulario MUST integrar el escaneo dual de cédula colombiana (código posterior y lectura frontal) para autocompletar documento, nombres, apellidos, fecha de nacimiento, sexo y tipo de sangre, permitiendo revisión y ajuste manual.
- **FR-004**: El formulario MUST exigir y previsualizar las fotografías de ambos lados de la cédula colombiana (frente y reverso) antes de permitir el guardado del perfil del organizador.
- **FR-005**: Al guardar, el sistema MUST subir ambas fotografías a almacenamiento privado accesible únicamente por su propietario y persistir atómicamente los datos personales, de ubicación, referencias documentales y datos de organización.
- **FR-006**: El estado de completitud del perfil para el rol Organizador MUST evaluarse como verdadero únicamente cuando todos los campos obligatorios personales (incluyendo edad mínima de `18 años` calculada a partir de su fecha de nacimiento), de ubicación, nombre de organización, ciudad base y ambas fotografías del documento estén registrados con valores válidos.
- **FR-007**: Cuando el perfil del organizador está completo, el sistema MUST proporcionar una pantalla resumen dedicada que muestre identidad, datos demográficos, nombre de organización, ciudad base, vistas previas firmadas con zoom de ambos lados de la cédula y acción "Editar" hacia el formulario precargado.
- **FR-008**: El flujo de guardado MUST garantizar protección contra doble envío (`single-flight`) durante subida de imágenes y persistencia, conservando íntegramente el estado del formulario ante fallos de conectividad.
- **FR-009**: El flujo de captura documental MUST gestionar rechazos de permisos de cámara o galería mediante mensajes claros y recuperables en español.
- **FR-010**: Todos los textos visibles, etiquetas, validaciones, mensajes de error y acciones MUST mostrarse en español y renderizarse sin desbordamientos visuales desde `320×640` hasta `130%` de escala tipográfica.

### Key Entities

- **Perfil Completo del Organizador**: Conjunto de atributos de identidad colombiana, ubicación territorial, datos institucionales (nombre de organización y ciudad base) y referencias privadas a ambas caras de la cédula vinculados a la cuenta del organizador.
- **Resultado de Escaneo de Cédula**: Estructura de datos personales extraída automáticamente del escaneo dual del documento para prellenar el formulario.
- **Estado de Completitud del Perfil**: Indicador derivado que determina si el organizador completó todos los requisitos documentales y de perfil para mostrar la pantalla resumen y habilitar posteriores validaciones administrativas.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: El 100% de los organizadores con algún dato obligatorio o fotografía de cédula faltante reciben mensajes claros de validación en español y no pueden marcar su perfil como completo hasta adjuntar todo lo requerido.
- **SC-002**: Un organizador puede escanear su cédula colombiana, capturar frente y reverso, ingresar nombre de organización y ciudad base y completar su perfil en menos de 3 minutos.
- **SC-003**: El 100% de los guardados exitosos actualizan inmediatamente el estado de la pestaña Perfil a "Perfil completo" y habilitan la pantalla resumen con vistas previas de ambos lados de la cédula y edición precargada.
- **SC-004**: Se registran `0` envíos duplicados ante pulsaciones rápidas en guardar y `0` pérdida de datos ingresados ante fallos de red recuperables.
- **SC-005**: El 100% de la interfaz de formulario y resumen se muestra en español sin desbordamientos visuales en pantallas desde `320×640` con escala de texto al `130%`.

## Assumptions

- El flujo de captura de cédula colombiana (escaneo dual, catálogo de departamentos/municipios de Colombia y subida de imágenes) sigue exactamente las reglas de paridad ya validadas en los flujos de Jugador y Entrenador.
- La restricción que bloquea la creación de campeonatos o noticias hasta tener este perfil completo corresponde a la HU 29.2; el alcance de HU 29.1 cubre íntegramente el formulario, persistencia atómica, criterio de completitud y pantalla resumen/edición del Organizador.
