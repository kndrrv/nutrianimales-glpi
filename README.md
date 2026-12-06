# NutriAnimales – Proyecto II: GLPI, n8n y Telegram

Proyecto II del curso BCD 9220 – Seguridad de Sistemas Digitales, LEAD University, Grupo 4.

Implementación de GLPI para la gestión de servicios de TI (ITSM), configuración (CMDB) y monitoreo de integridad de `sshd_config`, integrado con el Proyecto I de NutriAnimales. El flujo crea y cierra incidentes, verifica cambios aprobados y envía las alertas C1, C2 y C3 a Telegram.

Esta guía permite reconstruir el laboratorio en otro equipo. Incluye la instalación limpia, la restauración del respaldo actualizado del equipo (recomendada para continuar el proyecto) o la instalación limpia, la configuración de credenciales y las soluciones a los errores encontrados durante la integración. Los comandos principales están escritos para **Windows PowerShell**; la sección del script Bash incluye las instrucciones de macOS/Linux.

## 1. Requisitos y repositorios

- Docker Desktop iniciado, con contenedores Linux y Docker Compose v2.
- Git, PowerShell y, opcionalmente, Visual Studio Code.
- Acceso a ambos repositorios.
- Una cuenta de Telegram y un bot con permiso de enviar mensajes al chat de alertas.
- Bash (macOS/Linux o WSL/Git Bash, según las herramientas que requiera el script) para probar el monitor sobre un archivo de laboratorio.

| Repositorio | Función |
|---|---|
| [Proyecto I – nutrianimales](https://github.com/GuissellB/nutrianimales) | PostgreSQL, n8n, nginx y observabilidad |
| [Proyecto II – nutrianimales-glpi](https://github.com/kndrrv/nutrianimales-glpi) | GLPI, MariaDB, monitor de integridad y workflow de alertas |

Son dos repositorios independientes. Deben mantenerse en carpetas distintas; no se debe copiar un repositorio encima del otro. El Proyecto II utiliza la red Docker del Proyecto I.

## 2. Preparar el Proyecto I

Desde una carpeta de trabajo, por ejemplo `C:\Universidad\Seguridad de Informacion`:

```powershell
git clone https://github.com/GuissellB/nutrianimales.git
cd nutrianimales
```

Si ya existe la carpeta, utilizarla y revisar `git status` en lugar de volver a clonar. Seguir el README del Proyecto I para preparar sus archivos de entorno, contraseñas y servicios. No reutilizar contraseñas de ejemplo en un entorno compartido.

```powershell
docker version
docker compose version
docker compose up -d
```

Si el repositorio requiere archivos Compose adicionales para PostgreSQL u otros servicios, ejecutar los comandos de su README. No asumir que el archivo Compose principal inicia todos los componentes.

Para el stack de observabilidad, en el laboratorio Windows se necesitó definir `HOME` antes de levantar el archivo adicional:

```powershell
$env:HOME = $env:USERPROFILE
docker compose -f docker-compose.observability.yml up -d
```

Comprobar que los servicios estén en ejecución:

```powershell
docker ps
docker network ls
docker network inspect nutrianimales-net
```

La red `nutrianimales-net` debe existir y n8n debe estar conectado a ella. Si no aparece, completar primero el despliegue del Proyecto I. En el entorno integrado se observaron los contenedores `nutrianimales-postgres`, `nutrianimales-n8n-1`, `nutrianimales-nginx`, `nutrianimales-loki-1`, `nutrianimales-logstash-1` y `nutrianimales-filebeat-1`.

Abrir n8n en <http://localhost:5678>. Si se utiliza una instancia dedicada, comprobar su puerto real; Persona 3 utilizó `5679` en macOS. No iniciar dos instancias en el mismo puerto.

## 3. Preparar el Proyecto II

Regresar a la carpeta que contiene el Proyecto I:

```powershell
cd ..
git clone https://github.com/kndrrv/nutrianimales-glpi.git
cd nutrianimales-glpi
```

Si el repositorio ya está clonado, actualizarlo con `git pull --ff-only` después de comprobar que no existan cambios locales pendientes (`git status`). La guía utiliza la versión integrada de la entrega.

La estructura esperada es:

```text
nutrianimales-glpi/
├── evidencias/
│   ├── Automatizacion/
│   ├── Estudio de Caso/
│   ├── ITIL/
│   ├── cmdb_activos.png
│   └── cmdb_impacto.png
├── script/
│   └── hash_sshd.sh
├── .env.example
├── .gitignore
├── docker-compose.yml
├── n8n_workflow.json
└── README.md
```

Los archivos `.env`, `monitor.env`, `glpi_persona4.sql.gz` y demás respaldos de base de datos son locales y no forman parte de la entrega pública. Solicitar el respaldo actualizado por un medio privado y colocarlo en la raíz del Proyecto II antes de seguir el apartado 5.

### 3.1. Configurar el entorno

```powershell
Copy-Item .env.example .env
notepad .env
```

No ejecutar `Copy-Item` sobre un `.env` existente si contiene credenciales válidas. Revisar que se utilicen las variables esperadas por Compose:

```dotenv
GLPI_DB_NAME=glpi
GLPI_DB_USER=glpi
GLPI_DB_PASSWORD=REEMPLAZAR_CON_CLAVE_DB
GLPI_DB_ROOT_PASSWORD=REEMPLAZAR_CON_CLAVE_ROOT
GLPI_API_URL=http://glpi/apirest.php
GLPI_APP_TOKEN=
GLPI_USER_TOKEN=
```

Generar contraseñas distintas y seguras; no utilizar literalmente los marcadores. Los tokens se completan después de configurar GLPI. Cambiar `.env` no actualiza automáticamente las contraseñas de una base MariaDB que ya fue inicializada.

### 3.2. Levantar GLPI y MariaDB

```powershell
docker compose up -d
docker compose ps
docker logs --tail 80 glpi-db
docker logs --tail 80 glpi
```

El Compose del proyecto utiliza `mariadb:10.11` y `glpi/glpi:10.0` (en la prueba se obtuvo GLPI 10.0.28). MariaDB debe quedar saludable y GLPI debe terminar su instalación. La primera inicialización puede tardar varios minutos.

Abrir <http://localhost:8090>. En una instalación nueva, si se mantienen las cuentas iniciales, entrar con `glpi` / `glpi` y cambiar inmediatamente las contraseñas de las cuentas predeterminadas. En una base restaurada, utilizar las credenciales entregadas por el equipo mediante un medio privado.

| Servicio | Puerto del host | Dirección desde Docker |
|---|---|---|
| GLPI | 8090 | `http://glpi` |
| MariaDB de GLPI | No publicado | `glpi-db:3306` |
| n8n Proyecto I | 5678 | `nutrianimales-n8n-1:5678` |
| Nginx | 8080 / 8443 | Según Compose del Proyecto I |
| Loki | 3100 | Según Compose del Proyecto I |
| PostgreSQL | No publicado | Según Compose del Proyecto I |

GLPI utiliza 8090 porque 8080 ya está ocupado por nginx. GLPI usa MariaDB; no se debe configurar contra PostgreSQL del Proyecto I.

## 4. Solucionar problemas de inicio de GLPI

Durante la integración, `localhost:8090` devolvía `ERR_EMPTY_RESPONSE`. Los logs mostraron que GLPI no podía conectarse a MariaDB (`Access denied for user 'glpi'`). La causa fue la diferencia entre la contraseña del usuario existente en el volumen y la configurada en `.env`.

Primero comprobar:

```powershell
docker compose ps
docker logs --tail 100 glpi
docker logs --tail 100 glpi-db
```

Si el error es de autenticación, entrar a MariaDB con la contraseña root **vigente de la base**, no necesariamente la recién escrita en `.env`:

```powershell
docker exec -it glpi-db mariadb -u root -p
```

Dentro de MariaDB, revisar las cuentas y actualizar únicamente el usuario de aplicación si corresponde:

```sql
SELECT User, Host FROM mysql.user WHERE User = 'glpi';
ALTER USER 'glpi'@'%' IDENTIFIED BY 'CLAVE_DB_REAL_DEL_ENV';
EXIT;
```

Sustituir el marcador por la contraseña real de `GLPI_DB_PASSWORD`. Si el host o usuario es diferente, adaptar la sentencia a la cuenta correcta. No modificar otras cuentas ni publicar capturas con contraseñas. Si no se conoce la contraseña root vigente, solicitarla al responsable del laboratorio; no borrar el volumen para intentar recuperarla.

```powershell
docker compose up -d --force-recreate glpi
docker logs --tail 80 glpi
```

Volver a abrir <http://localhost:8090>. Si el error es de puerto, revisar `docker ps` y el mapeo 8090:80. Si es de red, comprobar que `glpi` y `glpi-db` pertenezcan a `nutrianimales-net`.

**No utilizar `docker compose down -v` como solución general:** elimina los volúmenes y puede destruir la base de datos del laboratorio.

## 5. Elegir instalación limpia o restauración de GLPI

Una instalación limpia **no contiene automáticamente** la CMDB, usuarios, niveles de servicio, reglas, cambios ni problemas creados por otros integrantes. Hay dos alternativas:

- **A. Instalación limpia:** completar la configuración manual del apartado 6.
- **B. Continuación del trabajo del equipo (recomendada):** solicitar `glpi_persona4.sql.gz`, el respaldo actualizado generado al finalizar las pruebas de Persona 4. Este sustituye al respaldo anterior para nuevas restauraciones. Se espera que incluya la configuración ITIL y los registros de GLPI existentes, incluidos los incidentes #2 y #3, sus cambios de remediación, el Problem #1 y sus relaciones e historial. Verificar estos registros después de importar; no recrearlos si ya existen. La CMDB debe comprobarse por separado: el respaldo anterior no contenía sus activos y aún no se ha confirmado que estén en la nueva copia. Conservar el respaldo anterior como copia histórica privada, sin importarlo encima del nuevo.

### 5.1. Respaldar la base local antes de importar

Estos comandos suponen la configuración de base `glpi` del Compose. Si se cambió el nombre, adaptar los comandos. Se utiliza el contenedor para generar el SQL y `docker cp` para copiarlo, evitando problemas de codificación de la redirección de PowerShell.

```powershell
docker exec glpi-db sh -c 'mariadb-dump -u root -p"$MARIADB_ROOT_PASSWORD" --single-transaction glpi > /tmp/glpi_antes.sql'
if ($LASTEXITCODE -ne 0) { throw 'No se pudo crear el respaldo' }
docker cp glpi-db:/tmp/glpi_antes.sql .\glpi_antes.sql
```

Este comando requiere que la contraseña root almacenada en el entorno del contenedor coincida con la contraseña vigente de MariaDB. Comprobar que el archivo existe y no está vacío. Guardarlo en un lugar privado. Para una recuperación completa, respaldar también el volumen `glpi_data` (incluye configuración, claves y archivos), según el procedimiento acordado por el equipo.

### 5.2. Restaurar un respaldo SQL comprimido

El archivo de referencia para continuar el trabajo es **`glpi_persona4.sql.gz`**. Solicitarlo al responsable por un medio privado y colocarlo junto a `docker-compose.yml`. No utilizar el respaldo anterior de Persona 3 para continuar desde el estado más reciente. Debe corresponder a una versión compatible de GLPI. La restauración sobrescribe datos; realizarla solo en el laboratorio autorizado, después del respaldo previo. Desactivar temporalmente el workflow de n8n y cualquier monitor cron que escriba en GLPI durante la restauración.

```powershell
$backup = '.\glpi_persona4.sql.gz'
if (-not (Test-Path $backup)) { throw 'No se encontró el respaldo autorizado' }
docker compose stop glpi
docker cp $backup glpi-db:/tmp/glpi_restore.sql.gz
if ($LASTEXITCODE -ne 0) { throw 'No se pudo copiar el respaldo' }
docker exec glpi-db sh -c 'gzip -t /tmp/glpi_restore.sql.gz && gzip -dc /tmp/glpi_restore.sql.gz > /tmp/glpi_restore.sql'
if ($LASTEXITCODE -ne 0) { throw 'No se pudo descomprimir el respaldo' }
docker exec glpi-db sh -c 'mariadb -u root -p"$MARIADB_ROOT_PASSWORD" glpi < /tmp/glpi_restore.sql'
if ($LASTEXITCODE -ne 0) { throw 'Falló la importación; revisar antes de continuar' }
docker compose start glpi
docker logs --tail 80 glpi
```

Si el respaldo no incluye sentencias `DROP TABLE`/`CREATE TABLE` compatibles con la instancia actual, solicitar al responsable un procedimiento de restauración adecuado; no forzar una importación que arroje errores. No importar una base de origen desconocido.

Comprobar la base desde MariaDB (consultas de solo lectura):

```powershell
docker exec -it glpi-db mariadb -u root -p glpi
```

```sql
SELECT id, name FROM glpi_users;
SELECT id, name FROM glpi_slas;
SELECT id, completename FROM glpi_itilcategories;
SELECT id, name FROM glpi_computers;
SELECT id, name, status, priority, slas_id_ttr, date, time_to_resolve, closedate FROM glpi_tickets;
SELECT id, name, status, global_validation FROM glpi_changes;
SELECT id, name, status FROM glpi_problems;
EXIT;
```

Comprobar también el acceso por la interfaz. No asumir que las cuentas, contraseñas o tokens son los mismos de la instalación limpia. Un respaldo SQL por sí solo no incluye archivos de configuración, adjuntos físicos ni las credenciales de n8n.

Verificar en GLPI que los tickets #2 y #3 estén cerrados, que el primero haya vencido el SLA y que el segundo se haya cerrado dentro de una hora. Revisar los Changes y sus aprobaciones, el Problem #1 y sus vínculos. Si faltan los activos de la CMDB, incorporarlos según el apartado 6.3 antes de generar otro respaldo integrado. No repetir las pruebas ni borrar los registros existentes únicamente para instalar el sistema.

Al terminar, retirar las copias temporales del contenedor cuando ya no se necesiten, conservando el respaldo privado externo. Continuar con la sección 7 para validar o regenerar los tokens y luego importar el JSON de n8n.

### 5.3. Generar un nuevo respaldo después de integrar cambios

Cuando otro integrante termine su trabajo, detener temporalmente los monitores que escriben en GLPI y generar una copia actualizada. Los siguientes comandos evitan que una compresión exitosa oculte un fallo de `mariadb-dump`:

```powershell
$backup = '.\glpi_integrado_' + (Get-Date -Format 'yyyyMMdd_HHmmss') + '.sql.gz'
docker exec glpi-db sh -c 'set -e; mariadb-dump -u root -p"$MARIADB_ROOT_PASSWORD" --single-transaction --routines --triggers --events "$MARIADB_DATABASE" > /tmp/glpi_export.sql; test -s /tmp/glpi_export.sql; gzip -c /tmp/glpi_export.sql > /tmp/glpi_export.sql.gz; gzip -t /tmp/glpi_export.sql.gz'
if ($LASTEXITCODE -ne 0) { throw 'Falló la generación del respaldo' }
docker cp glpi-db:/tmp/glpi_export.sql.gz $backup
if ($LASTEXITCODE -ne 0) { throw 'Falló la copia del respaldo' }
Get-Item $backup
Get-FileHash $backup -Algorithm SHA256
docker exec glpi-db rm -f /tmp/glpi_export.sql /tmp/glpi_export.sql.gz
```

Compartir el archivo y su SHA-256 por un canal privado autorizado. La comprobación de gzip y del hash no sustituye una prueba de restauración en una instancia separada. Conservar la versión anterior hasta verificar la nueva. Entregar también el `n8n_workflow.json` vigente, ya que el respaldo de MariaDB no contiene los workflows, credenciales ni historial de deduplicación de n8n. Si se necesita recuperar claves de cifrado y adjuntos de GLPI, acordar adicionalmente un respaldo seguro del volumen `glpi_data`; no publicar sus claves en GitHub.

## 6. Configuración ITIL y CMDB

Si se restauró una base, verificar estas configuraciones antes de crearlas nuevamente.

### 6.1. Calendario, SLA y categoría

1. `Setup → Dropdowns → Calendars`: calendario 24/7 con cobertura de los siete días, durante las 24 horas.
2. `Setup → Service levels`: crear el nivel crítico y dentro de él un SLA de tipo Time to resolve (TTR), de 1 hora, calendario 24/7. El SLA interno del laboratorio se llama `1hSLA`.
3. Completar los SLA restantes del proyecto: alto 4 horas, medio 8 horas y bajo 24 horas.
4. `Setup → Dropdowns → Assistance → ITIL categories`: crear `Seguridad > Cambio de configuracion no autorizada`, y `Auditoria > No conformidad` cuando corresponda. Habilitar la visibilidad necesaria para incidentes, cambios y problemas.
5. `Administration → Rules → Business rules for tickets`: configurar la regla que asigna SLA crítico, urgencia Very high e impacto High para la categoría de cambio no autorizado. El workflow también solicita explícitamente el SLA y la prioridad y comprueba el resultado.
6. Verificar con un ticket de laboratorio que la prioridad final sea Very high (5) y que el vencimiento sea una hora después de la apertura.

**Anotar los ID reales** del SLA y la categoría. Se pueden ver en la URL de sus registros o mediante las consultas del apartado 5. En el workflow probado por Persona 4, categoría = `2`, SLA = `1`; Persona 2 reportó categoría `3` en otra instancia. No copiar los ID sin verificarlos.

### 6.2. Usuarios

- Administrador: configura GLPI y solicita cambios.
- `n8n`: cuenta técnica con perfil Technician y autorización en Root entity. Debe poder consultar, crear y actualizar tickets, leer cambios y sus estados de aprobación. Verificar también acceso a las categorías y SLA usados por el flujo.
- `aprobador.ti`: cuenta distinta de quien solicita el cambio. Debe poder consultar cambios y aprobarlos (`Changes → Approvals → Validate`).

En la prueba de Persona 4, el aprobador inició con perfil Self-Service y no podía ver Changes. Se cambió al perfil Supervisor disponible en su cuenta, con el cual se pudo aprobar desde la línea de tiempo del Change. Para una instalación definitiva, preferir un perfil específico con permisos mínimos; no asignar Super-Admin al aprobador solo para resolver este problema.

### 6.3. CMDB

En `Assets → Computers`, verificar o registrar los siete activos de las evidencias del equipo:

| Activo | Tipo |
|---|---|
| nutrianimales-srv01 | Servidor |
| glpi | Contenedor Docker |
| glpi-db | Contenedor Docker |
| nutrianimales-n8n-1 | Contenedor Docker |
| nutrianimales-postgres | Contenedor Docker |
| nutrianimales-nginx | Contenedor Docker |
| nutrianimales-loki-1 | Contenedor Docker |

Marcar los activos correspondientes como En producción. En `Impact analysis` del servidor, reproducir las relaciones de impacto del servidor hacia los seis contenedores, además de `glpi-db → glpi`, `glpi → nutrianimales-n8n-1` y `nutrianimales-postgres → nutrianimales-n8n-1`. Revisar si la instalación incluye otros servicios que deban inventariarse. Esto respalda ISO/IEC 27001 A.5.9.

Evidencias: [Inventario](evidencias/cmdb_activos.png) y [Relaciones de impacto](evidencias/cmdb_impacto.png). Las imágenes por sí solas no cargan los activos en una nueva instancia.

## 7. Configurar y comprobar la API REST de GLPI

1. `Setup → General → API`: activar Enable REST API y Enable login with external token. Mantener desactivado Enable login with credentials para la API.
2. Crear o revisar el cliente API `n8n`, activo. En el laboratorio Docker se utilizó sin restricción de IP; restringirlo en entornos reales según la red autorizada. Copiar su **App-Token**.
3. `Administration → Users → n8n → Remote access keys`: generar el token de API del usuario técnico (**User-Token**).
4. Guardar los dos tokens en el `.env` privado. GLPI y n8n no comparten automáticamente estos valores: las credenciales deben configurarse también en n8n.

### 7.1. Problema de tokens después de restaurar una base

En la restauración de Persona 4, las credenciales originales dejaron de funcionar. Se regeneraron **ambos tokens en la instancia local** y se actualizó n8n. Un respaldo SQL no incluye necesariamente la clave de cifrado de GLPI ni su configuración del volumen; esta diferencia es una posible causa, no una conclusión demostrada para todos los casos.

Ante `ERROR_WRONG_APP_TOKEN_PARAMETER` o errores del token de usuario, confirmar primero que el cliente API esté activo, que el usuario tenga permisos y que los tokens sean los vigentes. Regenerarlos en la instancia local si corresponde. No copiar la clave de cifrado de otra instancia sin un procedimiento autorizado de restauración completa.

### 7.2. Probar desde PowerShell

Desde la carpeta del Proyecto II, cargar los tokens del `.env` sin escribirlos en la terminal:

```powershell
function Get-LocalEnvValue($name) {
    $line = Get-Content .env | Where-Object { $_ -match "^$name=" } | Select-Object -First 1
    if (-not $line) { throw "Falta $name en .env" }
    return ($line -split '=', 2)[1].Trim().Trim('"').Trim("'")
}
$app = Get-LocalEnvValue 'GLPI_APP_TOKEN'
$user = Get-LocalEnvValue 'GLPI_USER_TOKEN'
$api = 'http://localhost:8090/apirest.php'
$session = Invoke-RestMethod -Method Get -Uri "$api/initSession" -Headers @{
    'App-Token' = $app
    'Authorization' = "user_token $user"
}
if (-not $session.session_token) { throw 'GLPI no devolvió token de sesión' }
'API GLPI: sesión iniciada correctamente'
Invoke-RestMethod -Method Get -Uri "$api/killSession" -Headers @{
    'App-Token' = $app
    'Session-Token' = $session.session_token
} | Out-Null
Remove-Variable app,user,session
```

No mostrar el token de sesión en evidencias. Si esta prueba falla, resolverla antes de importar el workflow.

## 8. Importar el workflow final en n8n

Abrir <http://localhost:5678> (o el puerto dedicado). Importar `n8n_workflow.json` mediante **Import from File**. La versión integrada contiene 39 nodos, dos disparadores y el envío compartido a Telegram. Si solo se observa la rama de integridad y no existe `Monitor periódico C3`, se importó una versión anterior.

Mantener el workflow sin publicar mientras se configuran las credenciales. Evitar activar al mismo tiempo dos workflows con la misma ruta de webhook.

### 8.1. Configurar los valores de la instancia

En el nodo `Comparar hash`, verificar:

```javascript
const baseline = '863f8e1953894d149ee381c2604ebeb8cb90fb712a57fda7c0f39167a8779556';
const categoria = 2;
const sla = 1;
const host = 'nutrianimales-srv01';
const api = 'http://glpi/apirest.php';
```

Estos son los valores de laboratorio, no una línea base universal. Para un nuevo archivo, calcular su SHA-256 en el estado autorizado y actualizar `baseline`. Ajustar los ID al resultado del apartado 6 y conservar el mismo host en el script. En `Comprobar autorización` y `Evaluar incidentes C3` se interpretan las fechas de GLPI en UTC; verificar que la API del usuario técnico realmente devuelve fechas UTC. La presentación de alertas utiliza `America/Costa_Rica` (UTC-6).

Configurar la zona horaria del workflow en `America/Costa_Rica` si está disponible en Settings; esto no sustituye la comprobación de la zona horaria de la API GLPI.

### 8.2. Crear las credenciales (no basta con importar el JSON)

En n8n, crear cuatro credenciales independientes. Los valores y nombres de credenciales de otra instancia no se transfieren automáticamente con la exportación.

| Credencial sugerida | Tipo | Configuración |
|---|---|---|
| Monitor SSH | Header Auth | Name: `X-Monitor-Key`; Value: clave privada del monitor |
| GLPI – Custom Auth | Custom Auth | App-Token y Authorization (ver JSON abajo) |
| GLPI – Header Auth | Header Auth | Name: `App-Token`; Value: App-Token vigente |
| NutriAnimales – Telegram | Telegram API | Token privado del bot |

Para Custom Auth, introducir un JSON con esta estructura y sustituir los marcadores:

```json
{
  "headers": {
    "App-Token": "APP_TOKEN_REAL",
    "Authorization": "user_token USER_TOKEN_REAL"
  }
}
```

El prefijo `user_token` y el espacio siguiente son obligatorios. No utilizar el User-Token en la credencial de App-Token ni el App-Token en el webhook del monitor.

Asignar las credenciales a todos los nodos:

| Nodos | Credencial |
|---|---|
| Recibir hash | Monitor SSH |
| Abrir sesión, Abrir sesión c3 | GLPI – Custom Auth |
| Buscar incidentes, Buscar cambios, Leer aprobación, Crear incidente, Verificar ticket, Revisar incidente existente, Cerrar incidente, Verificar cierre, Liberar sesión | GLPI – Header Auth |
| Buscar incidentes c3, Liberar sesión C3 | GLPI – Header Auth |
| Send a text message | NutriAnimales – Telegram |

Los nodos HTTP posteriores a `Abrir sesión` utilizan el Header `Session-Token` en modo Expression:

```javascript
{{ $('Abrir sesión').first().json.body.session_token }}
```

La rama C3 utiliza su propia sesión:

```javascript
{{ $('Abrir sesión c3').first().json.body.session_token }}
```

Respetar el nombre exacto de cada nodo, incluidas mayúsculas. En ambas aperturas de sesión debe estar habilitado **Include Response Headers and Status**, para que el token esté disponible en `body.session_token`.

Desde n8n se llama a `http://glpi/apirest.php`, no a `localhost:8090`. Desde PowerShell se utiliza el puerto publicado 8090. Verificar que GLPI y n8n compartan `nutrianimales-net`.

### 8.3. Configurar Telegram

Se puede reutilizar el bot del Proyecto I o crear otro con BotFather. Agregar el bot al grupo autorizado y comprobar que tenga permiso para enviar mensajes. Obtener el Chat ID del nodo Telegram de un workflow anterior o mediante la API `getUpdates` tras enviar un mensaje al grupo (no publicar la URL con el token). Si existe un webhook del bot, no desactivarlo sin coordinar con el responsable; utilizar una credencial o chat de prueba si es necesario.

En `Send a text message`:

- Resource: Message; Operation: Send Message.
- Credential: seleccionar la credencial Telegram API local.
- Chat ID: ID del grupo propio; sustituir el valor importado.
- Text en Expression: `{{ $json.mensaje }}`.
- Opcional: desactivar Append n8n Attribution y evitar Markdown si altera los nombres de archivo con guiones bajos.

Probar el bot mediante un mensaje de prueba antes de ejecutar alertas. No incluir secretos ni información de un grupo ajeno.

## 9. Estructura y comportamiento del workflow

```mermaid
flowchart TD
    W[Recibir hash] --> H[Comparar hash]
    H --> G[Consultar GLPI y verificar Change]
    G --> R[Crear, seguir o cerrar incidente]
    R --> A[Resultado para alertas]
    A --> L[Liberar sesión]
    L --> M[Responder al monitor]
    A --> C[Preparar alertas C1 y C2]
    S[Monitor periódico C3] --> I[Abrir sesión c3]
    I --> Q[Buscar incidentes c3]
    Q --> E[Evaluar incidentes C3]
    E --> K[Liberar sesión C3]
    K --> P[Preparar alertas C3]
    C --> D[Remove Duplicates]
    P --> D
    D --> T[Send a text message]
```

| Alerta | Condición | Datos y acción |
|---|---|---|
| C1 | SHA-256 distinto de la línea base | Servidor, archivo, fecha CR, hash y estado |
| C2 | Hash distinto sin Change aprobado y vigente | Incidente GLPI, prioridad Very high, SLA 1 hora; atención inmediata |
| C3 | Incidente de prioridad 5, tipo 1, estado 1–4, abierto por más de una hora | Ticket, fecha de apertura CR, minutos abiertos y escalamiento |

El flujo compara la muestra y consulta GLPI. Para autorizar un hash diferente, requiere un Change con título exacto, estado Accepted, aprobación Granted y ventana vigente. Si no existe, crea un incidente o reutiliza el incidente abierto del host. Al recibir la línea base, cierra el incidente automáticamente y verifica el estado Closed.

La rama C3 utiliza `Schedule Trigger` cada minuto. Sus URL son fijas:

| Nodo | URL |
|---|---|
| Abrir sesión c3 | `http://glpi/apirest.php/initSession` |
| Buscar incidentes c3 | `http://glpi/apirest.php/Ticket` |
| Liberar sesión C3 | `http://glpi/apirest.php/killSession` |

Si se duplican nodos de la rama principal, **eliminar las expresiones que referencian `Comparar hash`** y cambiar el Session-Token al de C3. De otro modo, el disparador periódico falla con un error de nodo no ejecutado. El evaluador devuelve un objeto incluso si no hay alertas, para permitir liberar la sesión; `Preparar alertas C3` devuelve cero elementos cuando no hay mensajes.

Ambas ramas convergen en `Remove Duplicates` y luego en un único nodo Telegram. No se necesita Merge. El filtro está configurado como `Remove Items Processed in Previous Executions`, clave `{{ $json.clave_alerta }}`, scope Node, historial 10000. C1 y C2 utilizan tipo, host, hash y ticket (o `sin-ticket`); C3 utiliza `C3-<id del ticket>`. Se comprobó el filtrado de C3 en el laboratorio; verificar también C1/C2 y el comportamiento de persistencia tras publicar.

## 10. Preparar el monitor y probar en Windows

Crear un archivo local `monitor.env` en la raíz del Proyecto II. Para esta prueba PowerShell se lee como texto, no se ejecuta como script.

```dotenv
N8N_WEBHOOK_URL=http://localhost:5678/webhook/nutrianimales/hash-sshd
N8N_WEBHOOK_KEY=REEMPLAZAR_CON_CLAVE_MONITOR
MONITOR_HOST=nutrianimales-srv01
SSHD_CONFIG=/etc/ssh/sshd_config
```

La clave debe coincidir exactamente con la credencial `Monitor SSH` de n8n: el nombre de la cabecera es `X-Monitor-Key` y su valor es el de `N8N_WEBHOOK_KEY` en `monitor.env`. Para reutilizar una clave existente, solicitarla al responsable por un canal privado; no incluirla en el README ni en Git. Para una instalación nueva, generar una clave aleatoria con PowerShell:

```powershell
$bytes = New-Object byte[] 32
$rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
$rng.GetBytes($bytes)
$rng.Dispose()
$key = -join ($bytes | ForEach-Object { $_.ToString("x2") })
```

Guardar `$key` como `N8N_WEBHOOK_KEY` en el archivo local y utilizar el mismo valor en la credencial Header Auth de n8n. No mostrarlo en capturas ni publicarlo. Para pruebas Bash de modificación, sustituir `SSHD_CONFIG` por la ruta de una **copia de laboratorio**, no el archivo real del sistema.

### 10.1. Prueba manual con hash simulado

En n8n, iniciar la ejecución de prueba desde **Recibir hash**. Usar la URL de prueba `webhook-test`, que normalmente solo queda disponible durante la ejecución de prueba. Volver a ejecutar el disparador antes de cada POST. No elegir el Schedule Trigger de C3 para estas pruebas.

En PowerShell, ubicado en `nutrianimales-glpi`, ejecutar el siguiente bloque. Cambiar únicamente `$hash` para los escenarios posteriores.

```powershell
$key = ((Get-Content monitor.env | Select-String '^N8N_WEBHOOK_KEY=').Line -split '=',2)[1].Trim().Trim('"').Trim("'")
if (-not $key) { throw 'Falta la clave del monitor' }
$hash = '863f8e1953894d149ee381c2604ebeb8cb90fb712a57fda7c0f39167a8779556'
$body = @{
    hash_sshd = $hash
    timestamp = (Get-Date).ToUniversalTime().ToString('o')
    host = 'nutrianimales-srv01'
} | ConvertTo-Json -Compress
$body | curl.exe -i -sS -X POST `
    -H "X-Monitor-Key: $key" `
    -H 'Content-Type: application/json' `
    --data-binary '@-' `
    'http://localhost:5678/webhook-test/nutrianimales/hash-sshd'
```

Adaptar el hash base, host y puerto si se cambiaron. La muestra debe contener 64 caracteres hexadecimales en minúscula, el host esperado y una fecha válida dentro de dos minutos de la hora de n8n. Sincronizar el reloj del equipo si se rechaza la muestra.

| Prueba | Valor de `$hash` antes de construir `$body` | Resultado esperado |
|---|---|---|
| Línea base | Hash autorizado configurado | `normal` si no hay incidente abierto; sin alertas |
| Cambio no autorizado | `('a' * 64)` | `creado`, C1 y C2, ticket nuevo |
| Repetir cambio | `('a' * 64)` | `abierto_existente`, mismo ticket; filtro evita repetir notificación |
| Recuperación | Hash original | `cerrado`, ticket Closed, sin C1/C2 |
| Segundo incidente | `('b' * 64)` | Nuevo ticket para comprobar cierre dentro del SLA |

Los hashes de `a` y `b` son **simulados**, no demuestran una modificación real del archivo. Con la rama Telegram añadida, comprobar que la respuesta HTTP siga siendo el JSON de `Responder al monitor`; si devuelve otro formato por `responseMode: lastNode`, ajustar el webhook a una respuesta explícita mediante Respond to Webhook conectado a esa rama y volver a probar antes de publicar.

### 10.2. Prueba C3

1. Dejar abierto un ticket generado por el monitor con prioridad Very high y SLA 1 hora.
2. Ejecutar manualmente `Monitor periódico C3` antes del vencimiento: `Evaluar incidentes C3` debe devolver `total_alertas: 0`.
3. Al superar una hora, repetir: se debe obtener una alerta y un mensaje C3 en Telegram. No se requiere PowerShell para esta rama.
4. Ejecutar nuevamente para comprobar que el filtro de duplicados bloquea el aviso repetido. Si la historia no persiste en modo manual, probar con el workflow publicado de forma controlada.
5. Conservar evidencia de la fecha límite en rojo de GLPI, resultado de evaluación y mensaje recibido.

No cerrar el ticket manualmente; utilizar el procedimiento de remediación del apartado 11. Si no hay incidentes que cumplan las condiciones, es normal que Telegram no tenga Output. Para el laboratorio se dejaron transcurrir más de 60 minutos. Si se usa un umbral temporal reducido para una demostración, restaurarlo al valor original y declarar que la prueba fue acelerada.

## 11. Estudio de caso y remediación en GLPI

El proyecto requiere un ciclo de cinco pasos, capturas con hora y una tabla de tiempos. Trabajar sobre un archivo de laboratorio y con autorización del equipo.

1. **Línea base:** comprobar el hash inicial y documentar inventario y relaciones CMDB.
2. **Cambio no autorizado:** modificar `PermitRootLogin` a `yes` solamente en la copia de laboratorio, sin un Change aprobado para esa modificación. Calcular y enviar su hash; como prueba complementaria puede utilizarse el hash simulado de PowerShell.
3. **Detección:** verificar C1 y C2, creación automática del ticket, prioridad Very high y SLA 1hSLA. Tomar las capturas de Telegram, n8n y GLPI.
4. **Remediación:** crear un Change, registrar el análisis, los planes de despliegue y reversión, solicitar aprobación, vincular el incidente, restaurar la copia original y ejecutar nuevamente el monitor.
5. **Cierre:** verificar cierre automático en GLPI e historial del usuario técnico `n8n`; registrar un Problem con causa raíz y vincularlo al incidente. Comprobar la alerta C3 en una prueba separada de vencimiento.

### 11.1. Crear y aprobar el Change

En `Assistance → Changes → Add`, usar el título exacto para la versión del archivo que se desea autorizar:

```text
Integridad sshd_config - nutrianimales-srv01 - SHA256 <hash previsto>
```

Para la remediación, describir la recuperación de la línea base y asociar el incidente real (el ID cambia entre instalaciones). Completar descripción, análisis de impacto, plan de despliegue (aprobación, respaldo, restauración, cálculo del hash, envío a n8n y verificación), plan de reversión y checklist. Solicitar aprobación a `aprobador.ti` y guardar.

Iniciar sesión como aprobador, seleccionar el perfil que permite ver Changes, abrir el registro y pulsar **Approve** en la solicitud dentro de la línea de tiempo del Change. Comprobar Granted en Approvals. Volver como administrador y establecer el estado Accepted, con una ventana de autorización vigente. No alterar fechas pasadas para aparentar cumplimiento del SLA; usar fechas reales y coherentes con la zona de la API.

En la pestaña Tickets del Change seleccionar el incidente existente y pulsar Add. La asociación se debe visualizar en la lista. Tras ejecutar la intervención, documentar el resultado y marcar Applied o Closed según el proceso acordado.

Para verificar un **cambio autorizado distinto de la línea base**, debe existir un solo Change candidato con el título exacto del hash diferente, Accepted, Granted y fechas vigentes. Enviar ese hash: se espera `autorizado`, C1 y sin C2 ni incidente nuevo. El flujo rechaza varios cambios Accepted con el mismo título candidato; evitar duplicar autorizaciones. La restauración de la línea base usa la rama de cierre y no consulta Change; su aprobación se conserva como evidencia del proceso ITIL.

### 11.2. Registrar el Problem

En `Assistance → Problems → Add`, registrar la descripción, causa raíz, síntomas, impacto y solución. Para la prueba simulada, aclarar que se envió un hash de prueba y que no se alteró el SSH real. La causa del escenario es una modificación fuera del proceso de autorización; no atribuir ataques reales no demostrados.

Asociar el incidente desde Tickets del Problem o seleccionando el ticket en la lista y usando `Actions → Link to a problem`. Opcionalmente vincular el Problem con el Change desde la pestaña Problems del Change, seleccionando el registro existente antes de Add. Agregar la solución desde el desplegable Answer cuando corresponda.

### 11.3. Confirmar el SLA

Dentro del ticket, revisar Service levels → TTR y el nombre `1hSLA`. Confirmar apertura, vencimiento, hora de cierre e historial. No asignar el SLA manualmente para aparentar que lo hizo n8n.

En el laboratorio de Persona 4 se obtuvieron estos resultados (UTC, precisión de minuto):

| Ticket | Apertura | Vencimiento | Cierre/última actualización observada | Tiempo aprox. | Resultado |
|---|---|---|---|---:|---|
| #2 | 05/12/2026 21:34 | 05/12/2026 22:34 | 05/12/2026 23:53 | 139 min | SLA vencido, C3 |
| #3 | 06/12/2026 00:28 | 06/12/2026 01:28 | 06/12/2026 00:42 | 14 min | SLA cumplido |

El historial permite comprobar la hora efectiva del cierre y diferenciarla de una actualización posterior. En otra instancia los ID y horarios serán diferentes. No reutilizar estos tiempos como si fueran resultados de una nueva prueba.

## 12. Ejecutar el script Bash y cron

Persona 3 documentó la ejecución del script en macOS, incluyendo cambio sobre una copia, reversión, cambio autorizado y cron cada minuto. El archivo del repositorio es `script/hash_sshd.sh`. Revisarlo antes de ejecutar y comprobar que dispone de las herramientas requeridas por esa versión (`bash`, `curl` y el comando de SHA-256 utilizado por el script).

Para obtener una copia de prueba en un entorno macOS/Linux autorizado, sin tocar la configuración SSH real:

```bash
mkdir -p "$HOME/.nutrianimales-glpi"
chmod 700 "$HOME/.nutrianimales-glpi"
cp script/hash_sshd.sh "$HOME/.nutrianimales-glpi/hash_sshd.sh"
chmod 700 "$HOME/.nutrianimales-glpi/hash_sshd.sh"
cp /etc/ssh/sshd_config "$HOME/.nutrianimales-glpi/sshd_config.base"
cp "$HOME/.nutrianimales-glpi/sshd_config.base" "$HOME/.nutrianimales-glpi/sshd_config.lab"
```

Si no se dispone del archivo SSH, solicitar la copia autorizada del equipo o crear una configuración exclusivamente ficticia para pruebas y recalcular la línea base. En Windows, WSL o Git Bash pueden tener diferencias de rutas y disponibilidad de comandos; comprobar el script y la conectividad antes de usarlo.

Crear `$HOME/.nutrianimales-glpi/monitor.env` con el siguiente formato Bash (distinto del archivo de lectura PowerShell):

```bash
export N8N_WEBHOOK_URL='http://localhost:5678/webhook/nutrianimales/hash-sshd'
export N8N_WEBHOOK_KEY='REEMPLAZAR_CON_CLAVE_MONITOR'
export MONITOR_HOST='nutrianimales-srv01'
export SSHD_CONFIG="$HOME/.nutrianimales-glpi/sshd_config.lab"
```

```bash
chmod 600 "$HOME/.nutrianimales-glpi/monitor.env"
source "$HOME/.nutrianimales-glpi/monitor.env"
```

Calcular el SHA-256 de `sshd_config.base` con `shasum -a 256` (macOS) o `sha256sum` (Linux) y utilizarlo como `baseline` en n8n. Publicar el workflow solo cuando las credenciales, pruebas y filtro estén comprobados; en ese caso usar `/webhook/`, no `/webhook-test/`. Ajustar el puerto (5679 si se usa la instancia dedicada) y la dirección accesible desde el entorno Bash.

```bash
bash "$HOME/.nutrianimales-glpi/hash_sshd.sh"
```

Editar únicamente `sshd_config.lab` para simular `PermitRootLogin yes`, volver a ejecutar el script y conservar la evidencia. Después de obtener la aprobación para remediar, restaurar la copia:

```bash
cp "$HOME/.nutrianimales-glpi/sshd_config.base" "$HOME/.nutrianimales-glpi/sshd_config.lab"
bash "$HOME/.nutrianimales-glpi/hash_sshd.sh"
```

No cambiar el archivo real `/etc/ssh/sshd_config`, reiniciar SSH ni habilitar acceso root para esta demostración.

En macOS/Linux, si se desea automatizar el monitor, editar `crontab -e` e introducir la entrada verificada por Persona 3:

```cron
* * * * * /bin/bash -c 'source "$HOME/.nutrianimales-glpi/monitor.env" && exec "$HOME/.nutrianimales-glpi/hash_sshd.sh"' >> "$HOME/.nutrianimales-glpi/cron.log" 2>&1
```

```bash
crontab -l
tail -n 4 "$HOME/.nutrianimales-glpi/cron.log"
```

Comprobar dos ejecuciones consecutivas, la hora UTC, estado normal y el hash esperado. Para finalizar una sesión de laboratorio, retirar únicamente la entrada cron del proyecto o desactivar su workflow según corresponda; no eliminar las demás tareas cron del equipo. No dejar logs con credenciales.

## 13. Solución rápida de errores

| Síntoma | Qué revisar |
|---|---|
| `network nutrianimales-net declared as external, but could not be found` | Levantar primero el Proyecto I y comprobar la red. |
| `ERR_EMPTY_RESPONSE` en GLPI | Estado de contenedores, logs, puerto 8090 y credenciales de MariaDB. Ver apartado 4. |
| `Access denied for user 'glpi'` | Contraseña efectiva del usuario MariaDB y `.env`; no borrar volúmenes. |
| Después de restaurar faltan activos o usuarios | Verificar el contenido del respaldo, no asumir que incluye el trabajo de todos. |
| `ERROR_WRONG_APP_TOKEN_PARAMETER` | Revisar cliente API, App-Token vigente y Header Auth de todos los nodos HTTP. |
| Token de usuario inválido | Revisar `Authorization: user_token ...`, cuenta técnica, permisos y regeneración local. |
| `403` en Recibir hash | El webhook debe usar `X-Monitor-Key`, no App-Token; comprobar coincidencia con monitor.env. |
| `404` en webhook-test | Volver a ejecutar Recibir hash y usar URL de prueba y puerto correctos. |
| n8n no puede conectar a GLPI | Usar `http://glpi/apirest.php` y comprobar la red compartida. |
| `Comparar hash` no ejecutado en C3 | Cambiar URL de los HTTP C3 a Fixed y utilizar su propia sesión. |
| Session-Token indefinido | Comprobar respuesta completa de initSession y el nombre exacto del nodo referenciado. |
| El ticket no tiene 1hSLA | Revisar ID de SLA, categoría, calendario 24/7, regla de tickets y permisos del usuario técnico. |
| Aprobador solo ve tickets | Self-Service es limitado; seleccionar un perfil con interfaz estándar y permiso de aprobar Changes. |
| C3 no envía notificaciones | Revisar tickets recuperados, fecha UTC, tipo, prioridad, estado y tiempo abierto. Cero alertas es normal antes del umbral. |
| Telegram no envía | Revisar bot, credencial local, Chat ID, permisos del grupo y campo mensaje. |
| Telegram repite alertas | Revisar `clave_alerta`, conexión a Remove Duplicates y persistencia de su historial. |
| Workflow importado no tiene C3 | Verificar que el archivo JSON corresponda a la entrega integrada, que contiene dos disparadores. |

## 14. Exportar, conservar y compartir el proyecto

Después de comprobar las pruebas, guardar el workflow y exportarlo mediante Download/Export desde n8n. Reemplazar `n8n_workflow.json` por la versión integrada, no por una versión anterior. Verificar que el archivo contenga C1/C2, C3, Remove Duplicates y Telegram. La exportación de desarrollo está inactiva (`active: false`); en cada instancia decidir cuándo publicar.

Para entregar el estado actual, compartir en privado `glpi_persona4.sql.gz` (o el respaldo integrado más reciente), además de las credenciales necesarias por un canal seguro. El JSON y el README sí se integran al repositorio. El respaldo SQL no reemplaza al JSON de n8n.

Antes de enviar cambios, revisar `.gitignore`. Debe excluir por lo menos los archivos locales sensibles:

```gitignore
.env
.env.*
!.env.example
monitor.env
glpicrypt.key
*.sql
*.sql.gz
*.log
```

Si el equipo mantiene SQL de esquema intencionalmente versionado, adaptar esos patrones a los nombres de respaldo en lugar de excluir todo SQL. Los archivos ya rastreados por Git no se dejan de rastrear automáticamente al agregar `.gitignore`; revisar `git ls-files` y coordinar la eliminación del índice de archivos sensibles sin borrar las copias locales. Si se publicó un secreto, rotarlo y coordinar la limpieza del historial. No publicar tokens, contraseñas, dumps ni claves de GLPI. Revisar capturas, documentos y JSON para no exponer secretos; el Chat ID importado también debe sustituirse por el propio antes de usarlo.

Antes de compartir una actualización, revisar los cambios y agregar únicamente los archivos correspondientes a la entrega. No utilizar `git add .` mientras existan respaldos o archivos de entorno locales.

```powershell
git status --short
git diff -- README.md .gitignore n8n_workflow.json
git add README.md .gitignore n8n_workflow.json
git diff --cached --stat
git status --short
```

Compartir los cambios según el procedimiento de revisión del equipo.

## 15. Checklist final de recreación

- [ ] Proyecto I levantado y red `nutrianimales-net` disponible.
- [ ] GLPI y MariaDB operativos; acceso web en 8090.
- [ ] Respaldo `glpi_persona4.sql.gz` (o sucesor integrado) restaurado, o configuración ITIL creada desde cero.
- [ ] Registros de incidentes, cambios, problemas y relaciones verificados tras restaurar; CMDB comprobada por separado.
- [ ] ID de categoría y SLA comprobados; calendario 24/7.
- [ ] Cuenta técnica y aprobador separados, permisos comprobados.
- [ ] API REST probada con tokens locales y sesión liberada.
- [ ] Workflow final importado con credenciales locales en todos los nodos.
- [ ] Bot y Chat ID verificados; clave del monitor configurada.
- [ ] Pruebas de línea base, cambio no autorizado, ticket existente y cierre correctas.
- [ ] Change autorizado comprobado; no genera C2 ni otro ticket.
- [ ] C1/C2 recibidas en Telegram; C3 recibida al superar una hora.
- [ ] Control de duplicados comprobado y respuesta HTTP del monitor validada.
- [ ] Problem con causa raíz vinculado al incidente.
- [ ] Prueba de cierre dentro del SLA y prueba de vencimiento documentadas.
- [ ] Script Bash probado sobre copia; cron comprobado si se requiere.
- [ ] Workflow final exportado y guardado.
- [ ] Archivos sensibles excluidos del repositorio.
