# SIRE

Sistema de Registro de Emergencias.

## Ejecutar con Supabase

En la raíz de esta copia, ejecuta:

```powershell
flutter run --dart-define-from-file=sire.supabase.json
```

El archivo local `sire.supabase.json` contiene `SUPABASE_URL` y
`SUPABASE_PUBLISHABLE_KEY`. El inicio de sesión conectado pide usuario y PIN de
ocho dígitos. El rol se obtiene de `public.perfiles_sire` y la lista de
incidentes respeta los permisos de Supabase.

El panel Administrador permite crear cuentas de Bombero y Maquinista y
gestionar su estado mediante la función `administrar-personal`. La cuenta de
Central se gestiona aparte para la sala de radios.

El jefe de servicio y el maquinista asignados pueden editar el informe de su
unidad y registrar los tiempos. El jefe da por terminado el informe. Se puede
asignar a la misma persona a ambos cargos. Los bomberos activos pueden consultar
los incidentes y seguir sus etapas automáticamente.

Central puede consultar el personal activo, seleccionar la guardia del turno,
registrar una alerta con sus tripulaciones y capturar posteriormente el folio
C4. Requiere la migración `20261211000100_nombres_y_guardia.sql` y la versión
actualizada de la función `administrar-personal`. Administración debe completar
el nombre de las cuentas existentes antes de asignarlas.

El seguimiento y el formulario de Campo están conectados a Supabase. Jefe y
maquinista asignados registran tiempos y editan; el jefe termina el informe y
Central valida la versión revisada. La validación bloquea nuevas modificaciones.

La migración `20261213000100_captura_y_sincronizacion.sql` agrega revisión,
reintentos idempotentes y comprobaciones de los campos obligatorios: actividades,
cierre, resultado y respuesta explícita sobre apoyos (con corporación, unidad y
personal si los hubo), además del regreso a Central.

Android y web conservan por cuenta los borradores, los incidentes consultados y
una cola de envíos. Las marcas mantienen la hora original. La última escritura
recibida por el servidor prevalece; reintentar una operación confirmada no vuelve
a sobrescribir el informe. Los rechazos permanecen visibles en Sincronización.
El inicio de sesión requiere conexión; después de reiniciar se recupera la cola
al entrar con la misma cuenta. No desinstalar ni borrar datos con envíos pendientes.
La persistencia nativa de esta captura todavía no está implementada para iOS.

Verificación de captura: 130 pruebas generales y dos adicionales del formulario
pasaron. Las pruebas transaccionales en Supabase verificaron permisos, secuencia
de horas, requisitos, reintentos, última escritura y validación de una revisión;
los datos de prueba se revirtieron. Falta comprobar este flujo entre dos celulares.


<img width="497" height="1138" alt="image" src="https://github.com/user-attachments/assets/85fe97b5-8e67-40af-923d-bea2b70dcfe1" />

<img width="497" height="1138" alt="image" src="https://github.com/user-attachments/assets/038b4b91-f8d7-40c3-a8b1-5de7a54216d4" />

<img width="497" height="1138" alt="image" src="https://github.com/user-attachments/assets/754377e0-7de9-422a-bb64-4392fb3c94a1" />

<img width="497" height="1138" alt="image" src="https://github.com/user-attachments/assets/2b80376b-bb4d-4a1b-8aae-d8371723f51e" />

<img width="497" height="1138" alt="image" src="https://github.com/user-attachments/assets/544e05db-24e4-4a52-b4a1-9b0165ca0efc" />

<img width="497" height="1138" alt="image" src="https://github.com/user-attachments/assets/ae4acdae-0cf7-4273-9009-1e8e428e57f5" />

<img width="497" height="1138" alt="image" src="https://github.com/user-attachments/assets/7f5aadde-7ed8-43b6-9371-2d9a14e55bf6" />

<img width="497" height="1138" alt="image" src="https://github.com/user-attachments/assets/fb8963f6-bd45-4ecc-9342-06672b0caf6c" />

<img width="497" height="1138" alt="image" src="https://github.com/user-attachments/assets/f6b72f37-c0c3-409c-b58c-3c1ad531db59" />

<img width="497" height="1138" alt="image" src="https://github.com/user-attachments/assets/02c2aefb-6c6b-4abc-a400-1511084d54e2" />

<img width="497" height="1138" alt="image" src="https://github.com/user-attachments/assets/e4e9174c-e8b5-4113-b7ee-670e7358f46c" />

<img width="497" height="1138" alt="image" src="https://github.com/user-attachments/assets/ccb4728c-33d1-4fb4-94f8-e588d26cbba0" />

<img width="497" height="1138" alt="image" src="https://github.com/user-attachments/assets/3bfc0362-c961-4189-9e4d-6ef2cf4c95f8" />

<img width="497" height="1138" alt="image" src="https://github.com/user-attachments/assets/fcd0a4ec-af32-498f-a433-b70692090aea" />

## Guardia activa en Android

Campo puede activar la campana del panel y autorizar las notificaciones.
Con la guardia activa, SIRE muestra un aviso permanente y notifica nuevas
asignaciones como jefe de servicio o maquinista recibidas mientras la aplicación
está en segundo plano. Utiliza la conexión existente con Supabase, sin Firebase.

Esta implementación depende del proceso de SIRE y de la conexión a internet.
Cerrar sesión, desactivar la guardia o cerrar la aplicación desde recientes
termina el servicio. No implementa notificaciones con la aplicación cerrada.
La recepción con pantalla bloqueada y el comportamiento del ahorro de batería
requieren validación en un dispositivo físico.

Para generar un APK de prueba conectado al proyecto configurado:

```powershell
flutter build apk --debug --dart-define-from-file=sire.supabase.json
```

El resultado se genera en `build/app/outputs/flutter-apk/app-debug.apk`.
Este paquete es para pruebas; no es una publicación firmada para tienda.
