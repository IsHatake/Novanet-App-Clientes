# Propiedad corporativa y ubicación registrada

## Flujo solicitado

El cliente crea su propia cuenta y agrega el equipo desde Novanet en su teléfono.
El servidor prepara el alta para una cuenta técnica propietaria de Novanet y,
después de comprobar la activación, concede acceso al cliente automáticamente.
El cliente no inicia sesión en la cuenta corporativa y sus credenciales nunca
se distribuyen en la app. No se sustituye ese flujo por entrega manual.

La cuenta técnica prevista es `sistemasprestadito.tuya@gmail.com`. Se crea una
sola vez por Novanet, independientemente del registro de los clientes.

## Estado actual al 10 de diciembre de 2026

El alta corporativa está implementada en el código de Flutter, Android y la API,
y publicada en la API. El APK actualizado ya está instalado y arrancó correctamente;
la activación de un equipo real mediante el nuevo flujo sigue pendiente.
El detalle y las limitaciones están en
[Alta corporativa](novalock-alta-corporativa.md).

Se comprobó en Cloud la emisión del token corporativo y la delegación como
miembro común. En el teléfono, la cuenta personal autorizada accedió al hogar
vacío de validación con rol 0 y estado aceptado 2. No se agregó ni restableció
ningún equipo durante esta prueba. La cuenta técnica está registrada y verificada.

La protección tras un restablecimiento depende de la vinculación fuerte del
producto/firmware. Esta integración no habilita por software esa capacidad en
equipos que no la soportan. Los equipos existentes no se migran automáticamente.

## Ubicación en ORION

La vista añade consulta explícita de coordenadas registradas en Tuya, restringida
al permiso administrativo existente. No se solicita GPS al teléfono. Como alternativa, se consulta únicamente el
servicio LBS de Tuya para la IP que Tuya informa del equipo cuando figura en línea;
no se envía la IP a otro proveedor ni se muestra en la lista pública.

Solo se almacenan latitud y longitud válidas, fecha UTC de consulta y origen
TuyaCloud o TuyaIP. La estimación IP se etiqueta como aproximada y no identifica
un domicilio. No se consulta una posición nueva por IP para equipos fuera de línea. Si después Tuya omite coordenadas se conserva el último registro
válido. La fecha de consulta no se presenta como fecha de detección física.
Tuya no informa en esta consulta la precisión ni la fecha de medición. Las
coordenadas podrían ser del alta o de la instalación, no la posición actual.
El punto cero/desconocido y coordenadas fuera de rango se descartan.

El mapa es un enlace a OpenStreetMap que solo se abre por acción del operador.
No hay mapa incrustado ni transmisión automática de las coordenadas a terceros.

La consulta de diagnóstico encontró campos de coordenadas en la alarma, pero
sus valores no son válidos como ubicación; la cámara tampoco aporta coordenadas
válidas. La consulta LBS fue rechazada con 28841101 para ambos equipos: falta
habilitar ese servicio en el proyecto. No se activó ni compró ningún servicio
LBS. El panel informa de esta limitación y no inventa posiciones.

## Archivos y validación

- ORION: región `novalock camaras` del controlador, la vista y su JavaScript.
- Migración idempotente: `Database/Scripts/NovalockPropiedadUbicacion.sql`.
- API preparada: GET de estado de cuenta técnica, sin credenciales ni correo
  en la respuesta pública; pendiente de publicación de esta ampliación.
- La actualización publicada exige alta corporativa sin alternativa de
  propiedad personal. Se protege la administración
  y el restablecimiento de los equipos recibidos mediante acceso delegado.

Las pruebas de ORION cubren permisos/CSRF, coordenadas inválidas, consulta de
ubicación explícita, enlace seguro al mapa y restricciones para usuarios de
consulta. La modalidad de vinculación fuerte del fabricante no se altera.

## Historial de comprobaciones (superado por el estado actual)

### Comprobación Cloud del alta corporativa (9 de diciembre de 2026)

La petición documentada POST `/v1.0/device/paring/token` con UID corporativo,
`paring_type=EZ` y zona America/Tegucigalpa devolvió 1109 (parámetros inválidos).
La cuenta no tenía hogar predeterminado. Se intentó crear un hogar vacío
`Novanet - validacion alta corporativa` mediante `/v1.0/home/create-home`.
La respuesta indicó success pero no incluyó result; la consulta posterior
`/v1.0/users/{uid}/homes` siguió devolviendo una lista vacía. No se repitió
la creación ni se transmitió ningún token al teléfono. No se activó, migró
ni desvinculó ningún equipo. Hace falta resolver el alta de hogar/token
y validar la delegación de uso desde servidor antes de sustituir el alta actual.

### Avance del 10 de diciembre de 2026

Se preparó desde el SDK real el hogar corporativo vacío `Novanet validacion`,
ID `155010321`, con la sesión corporativa verificada. La operación está
protegida por una opción explícita de instrumentación y comprueba UID/correo;
no activa, migra o comparte equipos. Una primera prueba del SDK rechazó
el nombre largo con OVER_LENGTH; el nombre corto fue aceptado. Esto explica
un problema de la prueba previa de creación, pero no demuestra la causa del
1109 del token Cloud.

La consulta Cloud de identidad ahora devuelve 28841002: el plan de desarrollo
Cloud ha vencido según la tabla oficial de errores. Es necesario recuperar
el acceso Cloud antes de comprobar hogar/token/delegación desde el servidor.
La consola del proyecto está abierta en Brave; la automatización de sus
controles falló con `coordinate input geometry is unavailable`, por lo que
no se realizó renovación, compra ni cambio de servicios.

El alta personal de producción conserva su comportamiento anterior. El hogar
de validación no debe reutilizarse como hogar común de todos los clientes;
el diseño requiere aislamiento por cliente y autorización de servidor.
La prueba de instrumentación compiló y completó OK (2 tests, uno omitido
por su opción explícita). La única mutación confirmada fue el hogar vacío.

### Cloud recuperado y token corporativo validado

Tras la gestión de la extensión por el usuario se verificó de nuevo la
identidad corporativa por Cloud. La cuenta publica los hogares Principal
(155007769) y Novanet validacion (155010321), ambos con rol OWNER.
POST `/v1.0/device/paring/token` con UID corporativo, home_id 155010321,
paring_type EZ y zona America/Tegucigalpa devolvió success y token temporal.
El token no se imprimió, guardó ni envió al teléfono. No se activó ningún equipo.
Esta prueba supera el bloqueo anterior de emisión; no demuestra todavía
compatibilidad del token con el alta QR de cámaras ni delegación automática.
La app publicada sigue usando el alta personal. Restan autenticación de cliente
en servidor, aislamiento por hogar y delegación comprobada sin propietario/admin.
