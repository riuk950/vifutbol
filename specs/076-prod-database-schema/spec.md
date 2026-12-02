# Feature Specification: Entorno de Base de Datos y Almacenamiento de Producción Aislado (`vifutbolprod`)

**Feature Branch**: `076-prod-database-schema`  
**Created**: 2026-12-01  
**Status**: Draft  
**Input**: User description: `"/speckit-specify de Notion HU 31,1 en curso"` — Notion **[Épica 31] HU 31.1: Base de Datos de Producción en Supabase Oracle con Esquema vifutbolprod basado en DEV** (`4298442e-3f49-8131-a134-e5a49386300a`)

## Clarifications

### Session 2026-12-01

- Q: Dado que `vifutboldev` y `vifutbolprod` compartirán la misma capa base de autenticación, ¿cómo debe decidir el sistema en qué entorno crear la cuenta de usuario cuando se registra una persona nueva? → A: Opción A — Enviar el identificador de entorno (`vifutbolprod` o `vifutboldev`) al registrar al usuario para que el alta automática cree la cuenta exclusivamente en el entorno correspondiente (usando `vifutboldev` como respaldo únicamente cuando no llegue etiqueta).
- Q: ¿Cómo debe aislarse el almacenamiento de archivos multimedia y documentos sensibles (avatares, documentos de identidad, certificaciones arbitrales y escudos de equipos) entre desarrollo y producción? → A: Opción A — Contenedores independientes exclusivos para producción (avatares, documentos privados y escudos separados de desarrollo), dejando intactos los contenedores actuales de `vifutboldev`.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Aprovisionamiento limpio y paridad estructural del entorno de producción (`vifutbolprod`) (Priority: P1)

Como arquitecto y operador de ViFutbol, quiero crear y aprovisionar un entorno de datos de producción independiente denominado `vifutbolprod` tomando como base exacta la estructura validada de desarrollo (`vifutboldev`), de modo que cada entidad deportiva, regla de integridad referencial, automatización de negocio y control de acceso quede replicado de forma reproducible y sin ningún registro de prueba.

**Why this priority**: Sin un entorno de producción estructuralmente idéntico a desarrollo y libre de datos de prueba, el lanzamiento productivo no puede garantizar integridad ni consistencia de la plataforma.

**Independent Test**: Se puede verificar de forma independiente ejecutando los artefactos versionados de aprovisionamiento sobre el entorno `vifutbolprod`, comprobando la presencia equivalente de todas las entidades, relaciones, automatizaciones y reglas de seguridad respecto a `vifutboldev`, verificando `0` registros iniciales y confirmando que una segunda ejecución es idempotente y sin errores.

**Acceptance Scenarios**:

1. **Given** las definiciones estructurales validadas del entorno `vifutboldev`, **When** se aprovisiona el entorno `vifutbolprod`, **Then** `vifutbolprod` replica al 100% las entidades, restricciones de unicidad e integridad referencial, automatizaciones (completado de perfil por rol, eliminación de cuenta en cascada, asignación arbitral y gestión de favoritos) y reglas de acceso por fila y rol equivalentes a `vifutboldev`.
2. **Given** el entorno `vifutbolprod` recién aprovisionado, **When** se inspeccionan todas sus colecciones de negocio, **Then** no existe ningún registro de prueba ni datos provenientes de `vifutboldev` (`0` filas operativas y `0` cuentas heredadas).
3. **Given** que el aprovisionamiento de `vifutbolprod` ya se ejecutó una vez, **When** un operador vuelve a ejecutar los artefactos de aprovisionamiento, **Then** el proceso finaliza sin fallos, sin duplicados y sin destruir información productiva existente.

---

### User Story 2 - Exposición segura y aislamiento operativo del cliente de producción (Priority: P1)

Como operador y usuario de ViFutbol en producción, quiero que el entorno `vifutbolprod` esté expuesto de forma segura bajo privilegios mínimos y que la variante productiva de la aplicación móvil se conecte exclusivamente con `vifutbolprod`, para garantizar que ninguna operación en producción lea ni modifique datos de desarrollo (`vifutboldev`) ni viceversa.

**Why this priority**: La coexistencia segura entre desarrollo y producción y la eliminación de referencias fijas a desarrollo son indispensables para evitar contaminación cruzada de datos o fallos silenciosos al publicar la aplicación.

**Independent Test**: Se verifica comprobando que la capa de exposición atiende peticiones contra `vifutbolprod` sin afectar `vifutboldev`, que el acceso no autorizado queda bloqueado en el 100% de las colecciones por reglas de propiedad/rol, y que la configuración productiva de la aplicación opera exclusivamente sobre `vifutbolprod` sin ninguna referencia fija a `vifutboldev`.

**Acceptance Scenarios**:

1. **Given** que `vifutbolprod` coexiste en la misma infraestructura que `vifutboldev`, **When** se habilita la exposición externa de `vifutbolprod`, **Then** las consultas autenticadas y públicas autorizadas hacia `vifutbolprod` responden correctamente aplicando el 100% de las reglas de seguridad por fila mientras `vifutboldev` mantiene su operación normal.
2. **Given** que se revisan los permisos globales del entorno `vifutbolprod`, **When** un usuario anónimo, autenticado o con rol específico (`Organizador`, `Entrenador`, `Árbitro`, `Jugador` o `Aficionado`) intenta consultar o mutar registros, **Then** únicamente puede ejecutar las acciones permitidas por su identidad y rol bajo el principio de mínimo privilegio.
3. **Given** la variante de producción de la aplicación móvil configurada con sus parámetros de entorno productivos, **When** ejecuta lecturas, escrituras y procesos remotos, **Then** el 100% del tráfico se dirige a `vifutbolprod` y no existe ninguna ruta, contrato ni operación fija apuntando a `vifutboldev`.

---

### User Story 3 - Aislamiento de registro de usuarios y completado de perfil en producción (Priority: P1)

Como usuario nuevo que se registra en la versión de producción de ViFutbol, quiero que el alta automática de mi cuenta, el completado de mi perfil según mi rol y cualquier eliminación futura de cuenta ocurran exclusivamente dentro de `vifutbolprod`, para que mi información personal y deportiva permanezca aislada de las cuentas y pruebas de desarrollo.

**Why this priority**: Los flujos de identidad y perfil son el punto de entrada crítico para todos los roles; un enrutamiento erróneo escribiría cuentas reales en desarrollo o corrompería registros entre entornos.

**Independent Test**: Se puede comprobar registrando una cuenta de prueba en la variante productiva, completando su perfil en uno de los roles del sistema y ejecutando posteriormente su eliminación controlada, validando en cada paso que los registros nacen, se actualizan y se eliminan exclusivamente en `vifutbolprod` sin alterar `vifutboldev`.

**Acceptance Scenarios**:

1. **Given** un nuevo usuario que completa el registro en la variante de producción etiquetando su entorno como `vifutbolprod`, **When** se activa la automatización de alta de cuenta de usuario, **Then** el perfil de cuenta se crea exclusivamente dentro de `vifutbolprod` y `vifutboldev` no recibe ningún registro ni notificación cruzada.
2. **Given** un usuario autenticado en producción que completa su perfil según su rol (`Organizador`, `Entrenador`, `Árbitro`, `Jugador` o `Aficionado`), **When** confirma sus datos, **Then** la cuenta y sus registros satélite se actualizan únicamente en `vifutbolprod`.
3. **Given** un usuario autenticado en producción que solicita eliminar su cuenta, **When** se ejecuta la eliminación en cascada, **Then** se depuran sus asociaciones y datos personales dentro de `vifutbolprod` sin afectar registros de `vifutboldev`.

---

### User Story 4 - Almacenamiento aislado de archivos multimedia y documentos sensibles de producción (Priority: P2)

Como usuario de ViFutbol que sube avatares, escudos de equipos, certificados arbitrales o documentos de identidad privados en producción, quiero que esos archivos se almacenen aislados de los archivos de desarrollo y protegidos por reglas estrictas de propietario y rol, para resguardar la privacidad de los documentos reales y evitar mezclas visuales entre entornos.

**Why this priority**: Protege documentos de identidad y activos visuales productivos desde el primer día, aunque depende estructuralmente de que el entorno base y la identidad de usuario estén operativos (`P1`).

**Independent Test**: Se verifica cargando y consultando archivos de prueba en las cuatro categorías (avatares, documentos de identidad privados, certificaciones arbitrales y escudos de equipos) desde la variante productiva, confirmando que se almacenan en ubicaciones aisladas respecto a desarrollo y que usuarios no autorizados reciben rechazo de acceso.

**Acceptance Scenarios**:

1. **Given** las cuatro categorías de archivos soportadas (avatares de perfil, documentos de identidad privados, certificados arbitrales y escudos de equipos), **When** se aprovisiona el almacenamiento de producción, **Then** los activos de producción se alojan en contenedores independientes exclusivos para producción, completamente separados de los contenedores de `vifutboldev` (los cuales permanecen intactos).
2. **Given** un documento de identidad privado o certificado arbitral cargado en producción, **When** un usuario sin privilegios de propietario ni de rol autorizado intenta descargarlo o listarlo, **Then** el acceso es denegado de forma estricta y nunca se expone el archivo ni rutas internas sensibles.

---

### Edge Cases

- ¿Qué ocurre si el proceso de aprovisionamiento se ejecuta por error dos veces sobre `vifutbolprod` cuando ya existen usuarios, torneos o archivos reales en producción? Debe mantenerse idempotente, respetar los datos existentes y finalizar sin errores destructivos.
- ¿Cómo responde el sistema si dos usuarios con el mismo correo o sesiones simultáneas operan en `vifutboldev` y `vifutbolprod` cuando comparten el servicio base de autenticación? Ningún registro ni cambio de estado en un entorno debe propagarse o sobrescribir cuentas del otro entorno.
- ¿Qué sucede si un módulo remoto o de sincronización de datos conserva una referencia fija al identificador `vifutboldev` al compilar en modo producción? La verificación debe detectar y eliminar cualquier referencia fija previa al lanzamiento para garantizar enrutamiento dinámico al entorno configurado.
- ¿Cómo se comporta el almacenamiento local sin conexión del dispositivo si en el mismo equipo se probó desarrollo y luego se instala o ejecuta producción? Las cachés locales sin conexión y colas de sincronización deben mantener aislamiento para no mezclar datos ni reintentar operaciones de desarrollo sobre producción.
- ¿Qué ocurre cuando falla la conectividad, hay latencia elevada o se rechaza una operación remota durante el alta de perfil o carga documental en producción? El cliente móvil debe preservar la interfaz responsiva, mostrar mensajes claros en español al usuario sin filtrar detalles técnicos ni credenciales en registros o pantalla, y evitar operaciones duplicadas ante pulsaciones repetidas.
- ¿Qué sucede si los artefactos de aprovisionamiento o plantillas de configuración incluyen secretos reales? Todo artefacto versionado debe emplear marcadores o variables externas de entorno sin contener nunca llaves privadas ni contraseñas reales.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: El entorno de producción `vifutbolprod` MUST replicar de manera completa y equivalente la estructura validada de entidades de negocio, atributos, restricciones de unicidad, relaciones referenciales, índices y automatizaciones operativas vigente en `vifutboldev`.
- **FR-002**: Al concluir el aprovisionamiento inicial, `vifutbolprod` MUST iniciar completamente limpio, con `0` registros operativos, `0` cuentas de prueba y `0` semillas provenientes de `vifutboldev`.
- **FR-003**: Los artefactos versionados para crear y actualizar `vifutbolprod` MUST ser idempotentes (aptos para re-ejecutarse sin fallos ni duplicados) y MUST NO contener credenciales, contraseñas ni llaves secretas reales en el repositorio.
- **FR-004**: El entorno `vifutbolprod` MUST quedar registrado y expuesto para consumo productivo junto con `vifutboldev` sin interrumpir ni degradar el funcionamiento del entorno de desarrollo.
- **FR-005**: Todas las entidades de `vifutbolprod` MUST operar bajo privilegios mínimos (revocación de permisos abiertos al público general y concesión controlada únicamente a sesiones autorizadas según su ámbito) y tener habilitado el control de acceso estricto por fila en el 100% de las colecciones.
- **FR-006**: Cada registro de usuario nuevo en la aplicación MUST enviar explícitamente su identificador de entorno objetivo (`vifutbolprod` o `vifutboldev`), y la regla automática compartida de alta de cuenta MUST enrutar la creación exclusivamente hacia `vifutbolprod` cuando reciba la etiqueta de producción y exclusivamente hacia `vifutboldev` cuando reciba la etiqueta de desarrollo (manteniendo `vifutboldev` solo como respaldo ante ausencia de etiqueta por compatibilidad previa), garantizando `0` escrituras cruzadas entre entornos tanto en el alta como en el completado de perfil por rol.
- **FR-007**: La eliminación en cascada de cuentas de usuario y las automatizaciones de dominio (asignación arbitral, consulta de fichas y favoritos unificados) MUST ejecutarse de forma aislada dentro de `vifutbolprod`, depurando únicamente los archivos personales alojados en los contenedores de producción sin afectar datos ni archivos de `vifutboldev` y manteniendo la segregación de los cinco roles (`Organizador`, `Entrenador`, `Árbitro`, `Jugador`, `Aficionado`).
- **FR-008**: Las cuatro categorías de almacenamiento multimedia y documental (avatares, documentos de identidad privados, certificados arbitrales y escudos de equipos) MUST operar en contenedores independientes exclusivos para producción, dejando intactos los contenedores vigentes de `vifutboldev` y aplicando reglas de acceso por propietario y rol autorizado especialmente restrictivas para documentos privados.
- **FR-009**: Todos los adaptadores y configuraciones de la variante productiva de la aplicación MUST resolver dinámicamente el entorno configurado (`vifutbolprod`) sin ninguna referencia fija (*hardcoded*) a `vifutboldev` ni en consultas, ni en procesos remotos, ni en rutas de almacenamiento.
- **FR-010**: La configuración productiva de ejemplo y de despliegue debe definir claramente los parámetros de entorno requeridos para producción separados de los parámetros de desarrollo, manteniendo las llaves reales fuera del control de versiones.
- **FR-011**: El almacenamiento local offline y la sincronización en cola del cliente productivo MUST aislar su espacio de datos respecto al entorno de desarrollo para prevenir mezcla o reenvío de registros entre entornos.
- **FR-012**: Antes de dar por habilitado el entorno `vifutbolprod`, deben ejecutarse comprobaciones de conectividad, control de acceso por rol y flujos completos de registro, inicio de sesión, completado de perfil, lectura/escritura y carga documental en producción, limpiando posteriormente todo dato sintético de prueba para dejar `vifutbolprod` listo para uso real.
- **FR-013**: Cualquier error mostrado al usuario final ante denegaciones de permisos, expiración de sesión o fallos de conectividad al operar contra producción MUST presentarse en español claro sin exponer identificadores internos de infraestructura ni credenciales en pantalla ni en registros (*logs*).
- **FR-014**: Los flujos productivos validados en el cliente móvil MUST preservar la capacidad de operación ante interrupciones, desconexiones temporales y pulsaciones repetidas sin generar registros duplicados ni bloqueos de interfaz.

### Key Entities

- **Entorno de Datos de Producción (`vifutbolprod`)**: Espacio lógico independiente que aloja todas las entidades deportivas, cuentas de usuario, registros satélite por rol, favoritos, noticias y actas oficiales en estado limpio y aislado de `vifutboldev`.
- **Paquete de Aprovisionamiento Reproducible**: Conjunto versionado e idempotente de definiciones estructurales, reglas de acceso y procedimientos de verificación que permite crear o restaurar `vifutbolprod` desde cero sin depender de pasos manuales no documentados ni exponer secretos.
- **Matriz de Permisos y Acceso por Rol y Fila**: Conjunto de reglas que gobiernan qué operaciones puede realizar un visitante no autenticado o cada rol autenticado (`Organizador`, `Entrenador`, `Árbitro`, `Jugador`, `Aficionado`) sobre los datos y archivos de `vifutbolprod`.
- **Almacenamiento Aislado de Activos de Producción**: Contenedores independientes exclusivos para producción que almacenan avatares, documentos de identidad privados, certificados arbitrales y escudos de equipos separados de desarrollo, gobernados por propiedad de usuario y permisos de rol.
- **Perfil de Configuración de Entorno**: Conjunto de parámetros externos que determinan hacia qué entorno (`vifutboldev` o `vifutbolprod`), almacenamiento y espacio local se conecta cada compilación de la aplicación.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: El 100% de las entidades, relaciones, automatizaciones de negocio y reglas de acceso existentes en `vifutboldev` queda replicado en `vifutbolprod` y supera una segunda ejecución idempotente de aprovisionamiento con `0` errores y `0` duplicados.
- **SC-002**: El entorno `vifutbolprod` recién aprovisionado y tras las pruebas de verificación previas al lanzamiento registra exactamente `0` cuentas de prueba y `0` registros heredados de `vifutboldev`.
- **SC-003**: El 100% de las entidades y categorías documentales de `vifutbolprod` tiene activo el control de acceso por fila y propietario/rol, rechazando el 100% de los intentos de lectura o escritura no autorizados durante las pruebas de verificación.
- **SC-004**: El 100% de las operaciones realizadas desde la configuración productiva (registro, inicio de sesión, completado de perfil, lectura/escritura operativa y carga de archivos) se dirige exclusivamente a `vifutbolprod` con `0` lecturas, `0` escrituras y `0` referencias fijas hacia `vifutboldev`.
- **SC-005**: Las 4 categorías de almacenamiento multimedia y documental de producción operan de forma aislada respecto a desarrollo, sin colisión de archivos ni exposición pública de documentos privados de identidad.
- **SC-006**: El 100% de los artefactos versionados en el repositorio tras completar la implementación supera las validaciones de calidad sin errores, sin advertencias y con `0` credenciales o secretos expuestos.

## Assumptions

- Los entornos `vifutboldev` y `vifutbolprod` coexisten dentro de una misma instancia administrada de servidor remoto compartiendo la capa base de autenticación y el servicio de archivos, pero separados lógicamente por entorno.
- Las 25 definiciones incrementales actualmente versionadas para `vifutboldev` constituyen la línea base exacta y autorizada para construir `vifutbolprod`.
- Quedan fuera del alcance de esta historia la integración de verificación de correo con proveedor externo (HU 31.2), el inicio de sesión federado con proveedor externo (HU 31.3) y el flujo automatizado de compilación y despliegue continuo para producción (HU 31.4), aunque `vifutbolprod` debe quedar listo para soportarlos sin rediseño.
- Cualquier cuenta o dato sintético creado durante las pruebas de humo finales en producción será depurado antes de cerrar la entrega para preservar el estado limpio de producción.
