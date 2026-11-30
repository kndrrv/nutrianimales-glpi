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