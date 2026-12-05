# nutrianimales-glpi

Proyecto II del curso BCD 9220 Seguridad de Sistemas Digitales (LEAD University).
Implementación de GLPI como herramienta de gestión de servicios de TI (ITSM) y de configuración (CMDB) para NutriAnimales S.A., integrada con N8N y Telegram.

## Requisitos

- Docker Desktop corriendo
- Git
- El stack del Proyecto I levantado (nginx, n8n, postgres y loki), porque GLPI se conecta a su red `nutrianimales-net`

## Instalación

1. Clonar el repositorio:

```
git clone https://github.com/kndrrv/nutrianimales-glpi.git
cd nutrianimales-glpi
```

2. Crear el archivo `.env` a partir del ejemplo y poner contraseñas reales:

```
Copy-Item .env.example .env
```

3. Verificar que el stack del Proyecto I esté corriendo y que exista la red:

```
docker network ls
```

Debe aparecer `nutrianimales-net`.

4. Levantar GLPI:

```
docker compose up -d
docker compose ps
```

La primera vez GLPI instala la base de datos sola y tarda unos minutos.

5. Abrir `http://localhost:8090` y entrar con `glpi` / `glpi`. Después, cambiar las contraseñas de los usuarios por defecto (glpi, tech, normal, post-only) en Administration → Users.

## Puertos

| Servicio | Puerto en el host | Uso |
|---|---|---|
| glpi | 8090 | Interfaz web y API REST |
| glpi-db | no expuesto | Base de datos MariaDB de GLPI |
| nutrianimales-nginx | 8080 / 8443 | Proxy web del Proyecto I |
| nutrianimales-n8n-1 | 5678 | Automatización |
| nutrianimales-loki-1 | 3100 | Logs |
| nutrianimales-postgres | no expuesto | Base de datos del Proyecto I |

GLPI usa el 8090 porque el 8080 ya lo ocupa nginx.

## Configuración de la API REST

1. En Setup → General → API, activar "Enable Rest API" y "Enable login with external token". "Enable login with credentials" queda en No, para que solo se pueda entrar con token.
2. En esa misma página, agregar el cliente API `n8n` (activo, sin restricción de IP) y copiar su App-Token.
3. En Administration → Users, crear el usuario `n8n` con perfil Technician y generar su token de API en "Remote access keys".
4. Poner los dos tokens en `.env` (`GLPI_APP_TOKEN` y `GLPI_USER_TOKEN`).
5. Probar la conexión:

```
$app = "app_token"
$user = "user_token"
curl.exe -H "Content-Type: application/json" -H "App-Token: $app" -H "Authorization: user_token $user" http://localhost:8090/apirest.php/initSession
```

Si devuelve un `session_token`, la API funciona.

## Conexión desde N8N

N8N y GLPI comparten la red `nutrianimales-net`, así que desde N8N la API se llama por el nombre del contenedor:

```
http://glpi/apirest.php
```

No se usa `localhost` porque dentro de un contenedor `localhost` apunta al mismo contenedor y no a GLPI.

## CMDB

En Assets → Computers están registrados:

- `nutrianimales-srv01` (tipo Servidor): el host Docker
- 6 activos de tipo Contenedor Docker: glpi, glpi-db, nutrianimales-n8n-1, nutrianimales-postgres, nutrianimales-nginx y nutrianimales-loki-1

En la pestaña Impact analysis del servidor se ve que todos los contenedores dependen de él, y además estas dependencias entre contenedores:

- glpi-db → glpi
- glpi → nutrianimales-n8n-1
- nutrianimales-postgres → nutrianimales-n8n-1

Esto respalda el control A.5.9 (Inventario de activos) de ISO/IEC 27001.

## Seguridad

- El archivo `.env` está en `.gitignore` y nunca se sube al repositorio.
- `.env.example` contiene solo valores de ejemplo.

## Persona 3 · Automatización de integridad

La rama parte de `persona2-itil`. El monitor se ejecuta en el host que posee el archivo. n8n y GLPI se comunican por la red Docker del Proyecto I. Los SLA, reglas, aprobaciones y usuarios de Persona 2 viven en la base de GLPI. Para el ensayo, usar la instancia del equipo o restaurar sus datos.

### Preparación

1. Con la configuración del servidor revisada, ejecutar `sha256sum /etc/ssh/sshd_config` (en macOS, `shasum -a 256 /etc/ssh/sshd_config`). Registrar el hash y la hora. Conservar una copia protegida para la reversión.
2. En GLPI, abrir la categoría **Seguridad > Cambio de configuracion no autorizada** y el SLA de resolución **1hSLA**. Anotar sus ID desde las URL. Verificar el calendario 24/7. El usuario técnico debe poder consultar cambios y leer, crear, asignar prioridad Mayor y cerrar incidentes en la misma entidad. Revisar la regla de Persona 2 si recalcula la prioridad.
3. En n8n, importar `n8n_workflow.json`. En **Comparar hash**, completar `baseline`, `categoria` y `sla`. El host esperado es `nutrianimales-srv01`. Ajustar la zona en **Comprobar autorización** si el usuario técnico de GLPI usa otra zona.
4. En **Recibir hash**, asignar una credencial Header Auth con nombre de cabecera `X-Monitor-Key`. En **Abrir sesión**, asignar la credencial Custom Auth que se muestra debajo. En los otros nodos HTTP, seleccionar una misma credencial Header Auth con cabecera `App-Token` y el valor de Persona 1. El flujo añade el Session-Token y libera la sesión al completar la ruta. Evitar mostrar las salidas del nodo de sesión en las capturas.

```json
{"headers":{"App-Token":"<GLPI_APP_TOKEN>","Authorization":"user_token <GLPI_USER_TOKEN>"}}
```

5. Activar o publicar el flujo. En el host, crear un archivo privado `$HOME/.nutrianimales-monitor.env` con permisos 600. Asignar la URL de producción y la misma clave de **Recibir hash**. Usar HTTPS cuando el tráfico salga del host.

```bash
export N8N_WEBHOOK_URL='http://127.0.0.1:5678/webhook/nutrianimales/hash-sshd'
export N8N_WEBHOOK_KEY='<clave del monitor>'
export MONITOR_HOST='nutrianimales-srv01'
export SSHD_CONFIG='/etc/ssh/sshd_config'
```

### Ejecución y cron

Desde la raíz del repositorio, cargar el entorno y comprobar que el primer envío devuelve `estado: normal`.

```bash
source "$HOME/.nutrianimales-monitor.env"
bash script/hash_sshd.sh
```

En Linux, ejecutar `crontab -e` con el usuario que puede leer el archivo. Sustituir la ruta absoluta en esta entrada. Se usa un solo emisor por host y un bloqueo para que los envíos programados se procesen en orden. Pausar cron durante el ensayo manual y revisar cualquier error antes de repetir un envío.

```cron
* * * * * /usr/bin/flock -n "$HOME/.nutrianimales-hash.lock" /bin/bash -c 'source "$HOME/.nutrianimales-monitor.env" && /bin/bash /ruta/nutrianimales-glpi/script/hash_sshd.sh' >> "$HOME/nutrianimales-hash.log" 2>&1
```

### Cambios aprobados e integración con Persona 4

Para autorizar una versión distinta de la línea base, el nombre del Change debe ser `Integridad sshd_config - nutrianimales-srv01 - SHA256 <hash previsto>`. La aprobación global debe estar concedida y su estado debe ser Accepted o Planned. Se usa la fecha de apertura y la fecha objetivo de resolución del Change como límites de vigencia. Acordar estos campos con Persona 2 antes de probar. Un Change de reversión se registra y vincula al incidente para la trazabilidad. Al recuperarse la línea base, el monitor cierra el incidente abierto del host.

**Resultado para alertas** entrega a Persona 4 `estado`, `alertas`, `host`, `timestamp`, `hash_sshd` y `ticket`. Un desvío autorizado produce C1. Uno sin aprobación produce C1 y C2 con el ID del incidente. En muestras siguientes, `abierto_existente` conserva el ID. Persona 4 puede deduplicar las notificaciones por host, hash y ticket. C3 requiere su temporizador independiente. El nodo de respuesta debe seguir devolviendo el resultado del monitor después de integrar Telegram.

[Pruebas, capturas y aporte a la sección 6](evidencias/Automatizacion/Seccion6_Automatizacion.md)
