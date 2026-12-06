# Sección 6 · Automatización de integridad

El script Bash calcula el SHA-256 de `sshd_config` y envía la muestra al webhook autenticado de n8n. El flujo compara el valor con la línea base del host `nutrianimales-srv01` y consulta GLPI mediante la cuenta técnica `n8n`. Para los ensayos se utilizó una copia del archivo de la Mac, lo que permitió modificarla y restaurarla sin intervenir el servicio SSH.

## Desvío sin cambio aprobado y cierre

El 5 de diciembre de 2026 a las 06:22 UTC, n8n creó el incidente **1** por un hash distinto de la línea base. GLPI registró prioridad `Very high` (5) y el SLA de resolución `1hSLA`, con vencimiento a las 07:22 UTC. Un segundo envío del mismo hash devolvió `abierto_existente`, las señales C1 y C2 y el mismo número de ticket.

El Change **1** quedó vinculado al incidente. Tras la aprobación de la reversión, se restauró la copia de referencia. A las 07:14:36 UTC, el script envió el hash recuperado y el flujo devolvió `cerrado` para el ticket **1**. El historial de GLPI atribuye el cierre a `n8n` a las 07:14. Con la precisión al minuto del historial, el incidente permaneció abierto aproximadamente **52 minutos** y cerró **8 minutos antes del vencimiento**. El cambio de reversión quedó registrado como `Applied`.

## Desvío autorizado

El Change **2** identificó el SHA-256 de la configuración candidata. Con estado `Accepted`, aprobación `Granted` y ventana de 07:31:12 a 09:30:00 UTC, el flujo aceptó la muestra de las 07:44:24 UTC. Devolvió `autorizado`, C1 y `ticket: null`. Al restaurar la copia a las 07:47:06 UTC, el resultado fue `normal`, sin alertas ni ticket.

## Ejecución programada

Cron envió dos muestras al webhook de producción a las **08:08:00 y 08:09:00 UTC**. Las dos devolvieron `normal`, el hash de referencia y `ticket: null`. Esta prueba verificó el envío automático con frecuencia de un minuto. Las señales C1 y C2 descritas en esta sección corresponden a la salida de n8n; las capturas de entrega en Telegram y la prueba de C3 corresponden a la integración de Persona 4.

## Evidencias

| Prueba | Captura |
|---|---|
| Línea base de la Mac | [Prueba1_LineaBase_Mac.png](Prueba1_LineaBase_Mac.png) |
| Respuesta del webhook con la línea base | [Prueba2_LineaBase_Webhook.png](Prueba2_LineaBase_Webhook.png) |
| Detección del desvío | [Prueba3_Desvio.png](Prueba3_Desvio.png) |
| Evidencia complementaria del desvío | [Prueba3.1_Desvio.png](Prueba3.1_Desvio.png) |
| Incidente 1, hash detectado y vencimiento del SLA 1hSLA | [Prueba4_Incidente_Prioridad.png](Prueba4_Incidente_Prioridad.png) |
| Aprobación del cambio de reversión, primera captura | [Prueba5.1_Change_Aprobado.png](Prueba5.1_Change_Aprobado.png) |
| Aprobación del cambio de reversión, segunda captura | [Prueba5.2_Change_Aprobado.png](Prueba5.2_Change_Aprobado.png) |
| Cambio de reversión aplicado | [Prueba5.3_Change_Aplicado.png](Prueba5.3_Change_Aplicado.png) |
| Historial del cierre automático | [Prueba6_Cierre.png](Prueba6_Cierre.png) |
| Aprobación del Change 2 | [Prueba7_Change2_Aprobado.png](Prueba7_Change2_Aprobado.png) |
| Respuesta del flujo ante el cambio autorizado | [Prueba8_Cambio_Autorizado.png](Prueba8_Cambio_Autorizado.png) |
| Dos ejecuciones consecutivas de cron en producción | [Prueba9_Cron_Produccion.png](Prueba9_Cron_Produccion.png) |
