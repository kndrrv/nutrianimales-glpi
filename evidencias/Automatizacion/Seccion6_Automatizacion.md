# Sección 6 · Detección de cambios y gestión automática del incidente

El servidor NutriAnimales calcula el SHA-256 de `sshd_config` y envía a n8n tres datos por cada observación: hash, hora en UTC y nombre del host. La línea base se obtiene de una configuración revisada y se guarda en el flujo antes de activarlo. De esta forma, una primera muestra alterada también se puede detectar. El cron propuesto toma una muestra cada minuto.

El webhook valida la clave del emisor. El flujo comprueba host, antigüedad de la muestra y formato del hash. Si el contenido difiere de la línea base, n8n busca en GLPI un Change para ese host y ese SHA-256. Comprueba aprobación, estado y vigencia. Si falta autorización, abre un incidente con la categoría de seguridad, el hash observado y la hora. Solicita la prioridad Mayor y el SLA crítico de resolución, y vuelve a leer el ticket para verificar ambos. Ante una nueva muestra alterada, recupera el incidente abierto para mantener el mismo número de seguimiento. Una consulta fallida a GLPI interrumpe la ejecución.

Cuando el hash vuelve a coincidir, n8n localiza el incidente por host, solicita el cierre y consulta nuevamente el ticket para confirmar el estado Cerrado. El resultado queda disponible para que Persona 4 integre Telegram. Este recorrido aporta la evidencia técnica de los controles A.8.9, A.8.32 y A.5.26.

**Prueba ejecutada del script.** Se usó una copia temporal de la configuración y un receptor HTTP local. El receptor registró las tres muestras. Un cálculo independiente verificó cada SHA-256. La modificación produjo un valor diferente y la reversión recuperó el inicial. La imagen presenta el registro de esta prueba. [Resultado en PNG](Prueba1_Hash.png) · [Registro en texto](Prueba1_Hash.txt).

### Capturas pendientes del entorno del grupo

Guardar PNG de la interfaz con el mismo criterio que en `evidencias/ITIL`. Conservar fecha, hora, número del ticket y campos relevantes. Indicar UTC o la zona de GLPI al comparar tiempos.

| Archivo propuesto | Qué debe verse |
|---|---|
| Prueba2_Cron_Webhook.png | Entrada de cron en el servidor y ejecución de producción de n8n con host, hora y hash de referencia. |
| Prueba3_Desvio.png | Ejecución con hash distinto, búsqueda sin Change aplicable y salida con C1, C2 e ID. |
| Prueba4_Incidente_SLA.png | El mismo ID en GLPI, descripción con hash, prioridad Mayor, apertura, SLA 1hSLA y vencimiento. |
| Prueba5_Change_Aprobado.png | Change correspondiente, aprobador, fecha de aprobación y plan de reversión. Para ensayar la ruta autorizada, mostrar la ejecución con el hash previsto y C1. |
| Prueba6_Cierre.png | Ejecución con línea base recuperada y el historial del mismo incidente cerrado por el usuario de n8n, con hora. |

Para comprobar la reutilización del ticket, enviar dos muestras consecutivas del archivo modificado. Para demostrar el cierre, restaurar la copia original y repetir el envío. Comparar apertura y cierre con el vencimiento de GLPI. Persona 4 puede reutilizar estas capturas y los ID en la tabla del estudio de caso.
