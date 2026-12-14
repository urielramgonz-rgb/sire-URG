# SIRE — Sistema de Registro de Emergencias

**Sistema de gestión, seguimiento y documentación de servicios de emergencia.**

![Flutter](https://img.shields.io/badge/Flutter-Framework-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-Lenguaje-0175C2?logo=dart&logoColor=white)
![Supabase](https://img.shields.io/badge/Supabase-Backend-3ECF8E?logo=supabase&logoColor=white)
![Pruebas](https://img.shields.io/badge/Pruebas-132%20aprobadas-brightgreen)

SIRE es una aplicación desarrollada para atender las necesidades operativas de **Bomberos y Paramédicos de San Miguel de Allende, Guanajuato**, mediante la digitalización del registro de emergencias y la comunicación de información entre Central y el personal operativo en Campo.

## Contenido

- [Problemática y objetivo](#problemática-y-objetivo)
- [Usuarios y responsabilidades](#usuarios-y-responsabilidades)
- [Funcionalidades principales](#funcionalidades-principales)
- [Flujo de funcionamiento](#flujo-de-funcionamiento)
- [Evolución funcional](#evolución-funcional)
- [Arquitectura del sistema](#arquitectura-del-sistema)
- [Tecnologías utilizadas](#tecnologías-utilizadas)
- [Estructura del proyecto](#estructura-del-proyecto)
- [Instalación y ejecución](#instalación-y-ejecución)
- [Seguridad de la información](#seguridad-de-la-información)
- [Pruebas y validación](#pruebas-y-validación)
- [Estado actual y limitaciones](#estado-actual-y-limitaciones)
- [Capturas de pantalla](#capturas-de-pantalla)
- [Descarga de la aplicación](#descarga-de-la-aplicación)
- [Créditos](#créditos)

## Problemática y objetivo

### Problemática

Durante la atención de los servicios de emergencia, la comunicación entre Central y las unidades operativas se realiza principalmente mediante radiofrecuencia. Las condiciones geográficas y las zonas con cobertura limitada pueden ocasionar interferencias, pérdida de información y dificultades para registrar con precisión los acontecimientos de un servicio.

La elaboración de informes al finalizar una emergencia requiere recuperar información registrada por el radio-operador y por el personal operativo, lo que puede provocar retrasos, inconsistencias y omisiones.

### Objetivo

Desarrollar una herramienta digital que permita registrar, consultar, sincronizar y documentar la información generada durante la atención de servicios de emergencia, facilitando la coordinación entre Central y Campo.

SIRE busca descentralizar la captura de información, permitiendo que cada responsable registre los acontecimientos correspondientes a sus funciones y contribuya a la elaboración del informe final.

### Propuesta de valor

- Registrar acontecimientos directamente desde el lugar del servicio.
- Mantener informada a Central cuando exista conexión a Internet.
- Conservar registros pendientes durante pérdidas de conectividad.
- Gestionar tiempos e informes de manera independiente por unidad.
- Establecer responsabilidades y permisos según las funciones del personal.
- Generar informes digitales en formato PDF.

La aplicación busca reducir la pérdida de información, evitar la duplicidad de registros y facilitar la elaboración de informes, sin sustituir los medios de comunicación de emergencia existentes.

## Usuarios y responsabilidades

| Usuario o responsable | Responsabilidades |
| --- | --- |
| Administrador | Crear cuentas de Bombero y Maquinista, actualizar la información del personal y gestionar su estado. |
| Central (radio-operador) | Registrar alertas, seleccionar la guardia del turno, asignar unidades y tripulaciones, consultar el seguimiento y validar informes. |
| Maquinista | Registrar los tiempos de su unidad y colaborar en la elaboración del informe. |
| Jefe de servicio | Registrar tiempos, documentar actividades y dar por terminado el informe de su unidad. |
| Bombero | Consultar los servicios y seguir sus acontecimientos; cuando no está asignado como responsable, participa como observador. |

Los permisos de edición dependen de las responsabilidades y asignaciones de cada usuario. El jefe de servicio y el maquinista pueden ser la misma persona. La cuenta de Central se gestiona por separado para la sala de radios.

## Funcionalidades principales

### Autenticación y administración de personal

- Inicio de sesión conectado mediante usuario y PIN de ocho dígitos.
- Panel administrativo para la creación y gestión de cuentas.
- Activación y desactivación de usuarios.
- Control de acceso según roles y asignaciones.

### Gestión de guardias

- Consulta del personal activo de la corporación.
- Selección del personal correspondiente al turno.
- Asignación de funciones operativas.
- Integración del personal disponible con el registro de nuevos servicios.

### Registro de emergencias

- Clasificación de servicios y captura mediante formularios dinámicos.
- Registro de ubicación y datos del reporte.
- Asignación de unidades y tripulaciones.
- Registro del folio C4, que puede completarse posteriormente.
- Captura de información específica según el tipo de servicio.

### Seguimiento de servicios

- Consulta de servicios activos y registro cronológico de acontecimientos.
- Captura automática de horas mediante botones.
- Seguimiento independiente de cada unidad asignada.
- Actualización de información entre Central y Campo mediante Supabase.
- Registro de observaciones durante el servicio.
- Gestión de cancelaciones.

### Funcionamiento sin conexión

En Android y web, SIRE conserva información local por cuenta cuando se pierde la conectividad durante el seguimiento de un servicio.

- Almacenamiento de borradores e incidentes consultados.
- Cola de operaciones pendientes de sincronización.
- Conservación de las horas originales de los acontecimientos.
- Reintentos de envío al recuperar la conexión.
- Consulta de operaciones pendientes y rechazadas.

El inicio de sesión conectado requiere Internet. Después de reiniciar la aplicación, los pendientes se recuperan al entrar con la misma cuenta. No se deben borrar los datos de la aplicación ni desinstalarla mientras existan envíos pendientes.

La última escritura aceptada por el servidor prevalece; los reintentos de operaciones ya confirmadas son idempotentes y no vuelven a sobrescribir el informe.

### Gestión de informes

- Elaboración de informes independientes por unidad.
- Descripción de las actividades realizadas.
- Registro explícito de si hubo apoyo y, cuando corresponda, de las corporaciones, unidades y personal participantes.
- Captura del resultado y cierre del servicio.
- Comprobación de campos obligatorios y del regreso a Central.
- Finalización por el jefe de servicio.
- Revisión y validación de la versión del informe por Central.
- Bloqueo de modificaciones después de la validación.

### Generación de documentos PDF

| Formato | Descripción |
| --- | --- |
| Reporte completo | Documento digital con la información estructurada del servicio. |
| Sobreimpresión | Formato preparado para imprimir los datos sobre las hojas preimpresas de la corporación. |

Para la sobreimpresión, se deben imprimir las dos primeras páginas a tamaño real sobre la hoja correspondiente.

### Notificaciones de guardia activa

En Android, el personal puede activar la campana del panel y autorizar las notificaciones. Con la guardia activa, SIRE muestra un aviso permanente y puede avisar de nuevas asignaciones como jefe de servicio o maquinista mientras la aplicación permanece en segundo plano.

Esta funcionalidad utiliza la conexión con Supabase, sin Firebase. Requiere conexión a Internet y depende del proceso de la aplicación; no implementa notificaciones con la aplicación cerrada.

## Flujo de funcionamiento

1. Central selecciona la guardia del turno y registra el reporte recibido.
2. Clasifica el servicio y captura su información.
3. Asigna unidades y personal participante.
4. El personal de Campo consulta el servicio.
5. Los responsables de cada unidad registran sus acontecimientos y horarios.
6. La información se sincroniza con Central cuando existe conexión.
7. Campo elabora el informe de cada unidad y registra su regreso a Central.
8. El jefe de servicio da por terminado el informe.
9. Central revisa y valida la versión recibida.
10. Se exporta el PDF cuando se requiere.

En servicios con varias unidades, la finalización y validación de una sola unidad no cierra todo el incidente.

## Evolución funcional

La primera versión se enfocó en las interfaces, formularios y representación del flujo de atención mediante almacenamiento en memoria. La versión actual integra servicios de backend, persistencia, comunicación entre dispositivos y nuevas capacidades de documentación.

| Característica | Versión original | Versión actual |
| --- | --- | --- |
| Almacenamiento | Información en memoria | Supabase y almacenamiento local persistente en Android y web |
| Autenticación | Validación local | Autenticación conectada |
| Comunicación entre dispositivos | Simulación local | Actualización mediante Supabase Realtime |
| Administración de personal | Limitada | Gestión de cuentas y funciones |
| Gestión de guardias | Básica | Selección de personal activo y funciones operativas |
| Seguimiento | Registro local | Seguimiento conectado por unidad |
| Captura sin Internet | Sin persistencia de operaciones | Borradores y cola de sincronización |
| Informes | Visualización de información | Elaboración, revisión y validación |
| Exportación de documentos | No disponible | PDF completo y sobreimpresión |
| Notificaciones | No disponibles | Avisos de asignaciones con guardia activa en Android |
| Pruebas | Funcionalidades iniciales | 132 pruebas automatizadas aprobadas |

### Nueva funcionalidad: sincronización y captura sin conexión

La necesidad identificada fue conservar y compartir la información de los servicios incluso ante interrupciones de conectividad. La solución incorpora un backend centralizado, almacenamiento local y una cola de operaciones pendientes.

**Entradas:** información del servicio, marcas de tiempo e informes de cada unidad.

**Salidas:** borradores conservados, confirmaciones de sincronización, operaciones pendientes o rechazadas e información actualizada para Central.

```mermaid
flowchart TD
    A["Captura de información"] --> B["Almacenamiento local"]
    B --> C{"¿Existe conexión?"}
    C -->|Sí| D["Enviar a Supabase"]
    C -->|No| E["Conservar operación pendiente"]
    E --> F["Recuperar conexión"]
    F --> D
    D --> G{"¿Operación aceptada?"}
    G -->|Sí| H["Confirmar sincronización"]
    G -->|No| I["Conservar para revisión o reintento"]
    H --> J["Actualizar información de Central"]
```

Los beneficios esperados son reducir la pérdida de información, conservar los horarios originales, mejorar la trazabilidad y simplificar la elaboración de informes. La comprobación integral en dispositivos reales sigue pendiente.

## Arquitectura del sistema

SIRE utiliza una arquitectura cliente-servidor:

- **Frontend:** Flutter y Dart, para las interfaces, captura, validaciones, seguimiento y generación de PDF.
- **Backend:** Supabase, para autenticación, almacenamiento remoto, actualizaciones en tiempo real y operaciones administrativas mediante Edge Functions.
- **Base de datos:** PostgreSQL, con tablas, funciones, restricciones y políticas de seguridad para perfiles, incidentes, unidades, marcas de tiempo, informes, observaciones y cancelaciones.
- **Almacenamiento local:** persistencia de borradores y operaciones pendientes mediante SharedPreferences en Android y localStorage en web.

```mermaid
flowchart TD
    A["Central"] --> F["Aplicación Flutter"]
    B["Personal de Campo"] --> F
    C["Administrador"] --> F
    F <--> D["Almacenamiento local"]
    F <--> E["Supabase"]
    E --> G["Supabase Auth"]
    E --> H["PostgreSQL"]
    E --> I["Supabase Realtime"]
    E --> J["Edge Functions"]
    F --> K["Generación de PDF"]
```

## Tecnologías utilizadas

| Tecnología | Uso |
| --- | --- |
| Flutter / Dart | Interfaces y lógica de la aplicación. |
| Supabase / PostgreSQL | Backend y base de datos relacional. |
| Supabase Auth | Autenticación y gestión de sesiones. |
| Supabase Realtime | Actualización de información entre dispositivos. |
| Edge Functions / TypeScript | Operaciones administrativas del servidor. |
| HTTP / WebSocket | Comunicación con los servicios de Supabase. |
| Kotlin / Swift | Integraciones nativas de Android e iOS, respectivamente. |
| SharedPreferences | Persistencia local en Android. |
| localStorage | Persistencia local en navegadores web. |
| Flutter Test | Pruebas automatizadas. |
| Git / GitHub | Control de versiones y distribución. |
| Visual Studio Code | Entorno de desarrollo. |

## Estructura del proyecto

```text
sire-URG/
├── android/                 # Configuración y código nativo de Android
├── ios/                     # Configuración y código nativo de iOS
├── lib/
│   ├── componentes/         # Componentes reutilizables
│   ├── datos/               # Datos, sincronización y PDF
│   ├── modelos/             # Modelos de información
│   ├── pantallas/           # Interfaces de usuario
│   ├── tema/                # Estilos y colores
│   └── main.dart            # Punto de entrada
├── supabase/
│   ├── functions/           # Funciones del backend
│   ├── migrations/          # Migraciones de PostgreSQL
│   └── config.toml          # Configuración de Supabase
├── test/                    # Pruebas automatizadas
├── docs/                    # Página de información y descarga
├── web/                     # Configuración web
├── windows/                 # Configuración para Windows
├── .gitignore
├── pubspec.yaml
├── pubspec.lock
└── README.md
```

## Instalación y ejecución

### Requisitos de desarrollo

- Flutter SDK con Dart compatible con [pubspec.yaml](pubspec.yaml) (Dart `^3.13.4`).
- Git.
- Visual Studio Code con las extensiones de Flutter y Dart, o un editor equivalente.
- Android SDK y herramientas de compilación para Android (Java 17 según la configuración del proyecto).
- Google Chrome para la versión web.
- Un proyecto de Supabase configurado para las funcionalidades conectadas.

### 1. Clonar e instalar dependencias

```bash
git clone https://github.com/urielramgonz-rgb/sire-URG.git
cd sire-URG
flutter pub get
```

### 2. Configurar Supabase

Crear un archivo llamado `sire.supabase.json` en la raíz del proyecto:

```json
{
  "SUPABASE_URL": "URL_DE_TU_PROYECTO",
  "SUPABASE_PUBLISHABLE_KEY": "CLAVE_PUBLICABLE"
}
```

Este archivo está excluido del control de versiones mediante `.gitignore`. Utilizar únicamente una clave publicable en el cliente; nunca una clave privada o de servicio.

Para utilizar un proyecto propio, aplicar en orden las [migraciones](supabase/migrations/), desplegar la función [administrar-personal](supabase/functions/administrar-personal/index.ts) y configurar las cuentas iniciales y los permisos correspondientes. El rol conectado se obtiene de `public.perfiles_sire`. Las cuentas existentes deben tener un nombre configurado antes de asignarlas a la guardia.

La configuración independiente del backend requiere validación adicional.

### 3. Ejecutar en Android

Conectar un dispositivo o iniciar un emulador Android y ejecutar:

```bash
flutter run --dart-define-from-file=sire.supabase.json
```

### 4. Ejecutar en el navegador

```bash
flutter run -d chrome --dart-define-from-file=sire.supabase.json
```

### Modo local de demostración

```bash
flutter run
```

Sin la configuración de Supabase, la aplicación permite explorar el modo local. Este modo no representa todas las funcionalidades del sistema conectado.

### Generar APK de prueba

```bash
flutter build apk --debug --dart-define-from-file=sire.supabase.json
```

Archivo generado:

```text
build/app/outputs/flutter-apk/app-debug.apk
```

Este paquete está destinado a pruebas y demostraciones; no equivale a una publicación firmada para una tienda.

## Seguridad de la información

- Autenticación conectada mediante usuario y PIN.
- Administración del estado de las cuentas.
- Políticas de seguridad a nivel de filas (RLS).
- Restricciones de edición por unidad asignada.
- Validaciones de operaciones desde el backend.
- Bloqueo de modificaciones de informes validados.
- Exclusión de configuración privada mediante `.gitignore`.

Estos mecanismos no sustituyen una auditoría integral de seguridad. Las evidencias públicas deben utilizar datos de prueba sin información personal, credenciales ni datos reales de incidentes.

## Pruebas y validación

### Pruebas automatizadas

Las pruebas incluyen autenticación, modelos, registro de incidentes, formularios, seguimiento, comunicación simulada con Supabase, almacenamiento local, sincronización, informes e interfaces.

```bash
flutter test
```

Resultado registrado el 14 de diciembre de 2026:

```text
00:17 +132: All tests passed!
```

| Indicador | Resultado |
| --- | ---: |
| Pruebas ejecutadas | 132 |
| Pruebas aprobadas | 132 |
| Pruebas fallidas | 0 |
| Porcentaje de aprobación | 100 % |

Para revisar el código:

```bash
flutter analyze
```

El último análisis compartido reportó 0 errores, 1 advertencia por una importación no utilizada y 19 sugerencias de estilo.

### Escenarios de validación de la evolución funcional

| ID | Escenario | Resultado esperado | Prueba automatizada |
| --- | --- | --- | --- |
| CP-01 | Registro sin conexión | Conservar la información y la hora original. | Aprobada |
| CP-02 | Recuperación de conexión | Sincronizar operaciones pendientes. | Aprobada |
| CP-03 | Reinicio del seguimiento | Recuperar borradores y cola de sincronización. | Aprobada |
| CP-04 | Informe incompleto | Impedir su finalización y solicitar datos obligatorios. | Aprobada |
| CP-05 | Bombero no asignado | Mostrar el servicio en modo de consulta. | Aprobada |
| CP-06 | Una unidad finalizada en incidente con varias unidades | Mantener el incidente abierto. | Aprobada |
| CP-07 | Fallo del almacenamiento local | No confirmar ni enviar el cambio que no pudo guardarse. | Aprobada |
| CP-08 | Rechazo de operación por servidor | Conservar el envío para revisión sin bloquear otras unidades. | Aprobada |

Archivos de evidencia:

- [seguimiento_local_test.dart](test/seguimiento_local_test.dart) — CP-01, CP-02, CP-03, CP-07 y CP-08.
- [informe_conectado_test.dart](test/informe_conectado_test.dart) — CP-04.
- [panel_campo_conectado_test.dart](test/panel_campo_conectado_test.dart) — CP-05 y CP-06.
- [acceso_supabase_test.dart](test/acceso_supabase_test.dart), [alta_incidente_conectado_test.dart](test/alta_incidente_conectado_test.dart) y [pantalla_reporte_test.dart](test/pantalla_reporte_test.dart) — pruebas complementarias.

Algunas comprobaciones forman parte de una misma prueba automatizada. Estas pruebas utilizan entornos controlados y simulaciones; no equivalen a pruebas con usuarios reales.

La documentación técnica anterior también registra pruebas transaccionales en Supabase sobre permisos, secuencia de horas, requisitos de cierre, reintentos, última escritura y validación de revisiones, con reversión de los datos de prueba. Aún falta verificar integralmente el flujo entre dos celulares.

## Estado actual y limitaciones

SIRE se encuentra en una etapa de desarrollo funcional y validación.

- El inicio de sesión conectado requiere Internet.
- La persistencia local de la captura está implementada en Android y web; su equivalente nativo en iOS está pendiente.
- Cerrar sesión, desactivar la guardia o cerrar la aplicación desde recientes detiene el servicio de avisos en Android.
- La recepción de avisos con pantalla bloqueada y las restricciones de batería requieren pruebas físicas.
- La sincronización entre dispositivos reales y la evaluación con usuarios siguen pendientes.
- La aplicación complementa los medios de comunicación de la corporación; no debe utilizarse como único medio para gestionar emergencias.

### Mejoras futuras

- Ampliar las pruebas físicas y con usuarios reales.
- Completar la persistencia local de iOS.
- Mejorar los mecanismos de notificación.
- Optimizar la interfaz a partir de la retroalimentación del personal.
- Atender las observaciones del análisis estático.
- Fortalecer la seguridad y la protección de la información.

## Capturas de pantalla

Capturas de la versión actual de SIRE en Android. Todas las personas, direcciones, teléfonos y registros mostrados corresponden a **datos ficticios de demostración**.

### Acceso y paneles

Inicio de sesión y consulta de servicios desde Central y Campo.

<table>
  <tr>
    <th align="center">Inicio de sesión</th>
    <th align="center">Panel de Central</th>
    <th align="center">Panel de Campo</th>
  </tr>
  <tr>
    <td align="center"><a href="docs/capturas/01_inicio_sesion.webp"><img src="docs/capturas/01_inicio_sesion.webp" alt="Inicio de sesión" width="225"></a></td>
    <td align="center"><a href="docs/capturas/02_panel_central.webp"><img src="docs/capturas/02_panel_central.webp" alt="Panel de Central" width="225"></a></td>
    <td align="center"><a href="docs/capturas/12_panel_campo.webp"><img src="docs/capturas/12_panel_campo.webp" alt="Panel de Campo" width="225"></a></td>
  </tr>
</table>

### Registro de una emergencia

Clasificación del servicio, formulario dinámico y ubicación.

<table>
  <tr>
    <th align="center">Tipo de emergencia</th>
    <th align="center">Detalles de la emergencia</th>
    <th align="center">Ubicación</th>
  </tr>
  <tr>
    <td align="center"><a href="docs/capturas/03_tipo_emergencia.webp"><img src="docs/capturas/03_tipo_emergencia.webp" alt="Tipo de emergencia" width="225"></a></td>
    <td align="center"><a href="docs/capturas/04_detalles_emergencia.webp"><img src="docs/capturas/04_detalles_emergencia.webp" alt="Detalles de la emergencia" width="225"></a></td>
    <td align="center"><a href="docs/capturas/05_ubicacion.webp"><img src="docs/capturas/05_ubicacion.webp" alt="Ubicación" width="225"></a></td>
  </tr>
</table>

### Datos del reportante y asignación

Captura del reportante, selección de unidades y asignación de responsables.

<table>
  <tr>
    <th align="center">Datos del reportante</th>
    <th align="center">Selección de unidades</th>
    <th align="center">Tripulación</th>
  </tr>
  <tr>
    <td align="center"><a href="docs/capturas/06_reportante.webp"><img src="docs/capturas/06_reportante.webp" alt="Datos del reportante" width="225"></a></td>
    <td align="center"><a href="docs/capturas/07_unidades.webp"><img src="docs/capturas/07_unidades.webp" alt="Selección de unidades" width="225"></a></td>
    <td align="center"><a href="docs/capturas/08_tripulacion.webp"><img src="docs/capturas/08_tripulacion.webp" alt="Tripulación" width="225"></a></td>
  </tr>
</table>

### Confirmación y seguimiento

Revisión del reporte y consulta de los tiempos de la unidad desde Central.

<table>
  <tr>
    <th align="center">Resumen de la alerta</th>
    <th align="center">Confirmación del reporte</th>
    <th align="center">Seguimiento desde Central</th>
  </tr>
  <tr>
    <td align="center"><a href="docs/capturas/09_resumen_alerta.webp"><img src="docs/capturas/09_resumen_alerta.webp" alt="Resumen de la alerta" width="225"></a></td>
    <td align="center"><a href="docs/capturas/10_confirmacion.webp"><img src="docs/capturas/10_confirmacion.webp" alt="Confirmación del reporte" width="225"></a></td>
    <td align="center"><a href="docs/capturas/11_seguimiento_central.webp"><img src="docs/capturas/11_seguimiento_central.webp" alt="Seguimiento desde Central" width="225"></a></td>
  </tr>
</table>

Las imágenes documentan la interfaz y el flujo mostrado; no sustituyen las pruebas físicas de sincronización ni la validación con usuarios.

Las capturas de la versión anterior se conservan en el [historial del README](https://github.com/urielramgonz-rgb/sire-URG/blob/d6a389b/README.md).

## Descarga de la aplicación

**SIRE v1.0.0 — Android**

- [Página pública de presentación y descarga](https://urielramgonz-rgb.github.io/sire-URG/)
- [Descargar SIRE.apk (52.7 MB)](https://github.com/urielramgonz-rgb/sire-URG/releases/download/v1.0.0/SIRE.apk)
- [Consultar notas del lanzamiento y versiones](https://github.com/urielramgonz-rgb/sire-URG/releases/tag/v1.0.0)

La aplicación se distribuye mediante GitHub Pages y GitHub Releases. La página pública y la descarga de la APK se comprobaron el 14 de diciembre de 2026.

Esta versión académica está destinada a demostración y evaluación funcional. Se compiló en modo release con la configuración de firma de depuración del proyecto. La comprobación de instalación de esta APK y la validación integral en dispositivos físicos siguen pendientes.

## Créditos

**Autor: Uriel Ramírez González.**

Proyecto académico de diseño y desarrollo de aplicaciones móviles.

| Concepto | Información |
| --- | --- |
| Institución | Universidad Tecnológica del Norte de Guanajuato |
| Área académica | Tecnologías de la Información y Comunicación |
| Asignatura | Desarrollo de Aplicaciones Móviles |
| Docente | Anastacio Rodríguez García |
| Proyecto | SIRE — Sistema de Registro de Emergencias |
| Beneficiario | Bomberos y Paramédicos de San Miguel de Allende, Guanajuato |

### Agradecimientos

A Bomberos y Paramédicos de San Miguel de Allende por orientar la identificación de necesidades operativas que dieron origen al proyecto.

