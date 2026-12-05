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

## Automatización de integridad

El script `script/hash_sshd.sh` calcula el SHA-256 de `sshd_config` y envía el hash, el host y la hora UTC al webhook de n8n. El flujo exportado se encuentra en `n8n_workflow.json`.

### Configuración

1. En GLPI, configurar el calendario 24/7, el SLA de resolución `1hSLA` y la categoría `Seguridad > Cambio de configuracion no autorizada`. La regla de tickets asigna el SLA, urgencia `Very high` e impacto `High`. El flujo verifica la prioridad `Very high` (5) del incidente y su fecha de vencimiento.
2. Importar el JSON en n8n. En `Comparar hash`, revisar la línea base, el host y los ID de la instancia. En el laboratorio se usaron `nutrianimales-srv01`, categoría `2` y SLA `1`. En `Comprobar autorización`, la zona debe corresponder a las fechas que devuelve GLPI. En la prueba se usó UTC.
3. En `Recibir hash`, configurar Header Auth con la cabecera `X-Monitor-Key`. En `Abrir sesión`, configurar Custom Auth con las cabeceras `App-Token` y `Authorization`; esta última lleva `user_token` seguido de un espacio y el token del usuario técnico. En los demás nodos HTTP de GLPI, seleccionar la credencial Header Auth de `App-Token`. El flujo incorpora el `Session-Token`.
4. Conectar n8n a `nutrianimales-net` para acceder a `http://glpi/apirest.php`. Publicar el flujo. En la Mac del laboratorio, la instancia dedicada de n8n se expuso en el puerto `5679` y recibió los envíos en `http://localhost:5679/webhook/nutrianimales/hash-sshd`.

### Ejecución con cron en macOS

Instalar una copia de `script/hash_sshd.sh` en `$HOME/.nutrianimales-glpi/hash_sshd.sh` con permisos `700`. En la misma carpeta, crear `monitor.env` con permisos `600` y exportar `N8N_WEBHOOK_URL`, `N8N_WEBHOOK_KEY`, `MONITOR_HOST` y `SSHD_CONFIG`. En producción se monitoreó `/etc/ssh/sshd_config`; los ensayos de modificación y reversión se realizaron sobre una copia de laboratorio.

Entrada verificada con `crontab -l`:

```cron
* * * * * /bin/bash -c 'source "$HOME/.nutrianimales-glpi/monitor.env" && exec "$HOME/.nutrianimales-glpi/hash_sshd.sh"' >> "$HOME/.nutrianimales-glpi/cron.log" 2>&1
```

### Integración con las alertas

Para autorizar un hash distinto se registra un Change con el título `Integridad sshd_config - nutrianimales-srv01 - SHA256 <hash previsto>`, estado `Accepted`, aprobación `Granted` y una ventana vigente entre la apertura y la fecha objetivo de resolución. Un desvío autorizado genera C1. Un desvío sin aprobación genera C1 y C2 y se asocia al incidente de GLPI. Al restaurarse la línea base, n8n cierra el incidente abierto del host.

El nodo `Resultado para alertas` entrega `estado`, `alertas`, `host`, `timestamp`, `hash_sshd` y `ticket` para la integración con Telegram de Persona 4. C3 corresponde al seguimiento de incidentes críticos abiertos durante más de una hora.

[Sección 6. Automatización y evidencias](evidencias/Automatizacion/Seccion6_Automatizacion.md)
