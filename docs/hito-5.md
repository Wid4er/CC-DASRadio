# Hito 5 — Observabilidad, pruebas de carga y entrega final

## Salud y registros

| Servicio | Comprobación | Respuesta de fallo |
| --- | --- | --- |
| `radio-service` | `GET /health` prueba una consulta `SELECT 1` a PostgreSQL. | HTTP 503 si la base de datos no responde. |
| `web-service` | `GET /health` consulta la salud de la API. Caddy publica esta comprobación junto con la web. | HTTP 503 si la API o PostgreSQL no están listos. |
| `discord-service` | `GET /health` en `127.0.0.1:8081` dentro del contenedor comprueba la conexión al Gateway y consulta la salud de la API. | HTTP 503 si falla alguna de las dependencias. |
| `postgres` | `pg_isready` desde Compose. | Contenedor `unhealthy` mientras PostgreSQL no acepte conexiones. |

Los tres servicios emiten JSON por línea con fecha UTC, nivel, servicio y evento. Las peticiones HTTP incluyen método, ruta normalizada, código y duración. Los identificadores de sesión, las cadenas de consulta, las cabeceras y los datos del catálogo quedan fuera de estos registros. Rotación de Docker de tres archivos de 10 MiB por servicio. El proxy conserva sus registros de operación y omite el campo de detalle de la petición. Consultar `docker compose logs --no-log-prefix radio-service web-service discord-service` en el host, con el perfil Discord activo si se usa el bot. En Azure se puede ejecutar la misma consulta de solo lectura por **Run command**. La [CI](../.github/workflows/ci.yml) comprueba que los logs de web y API durante el arranque admiten análisis JSON.

## Reproducir el despliegue de evaluación

1. Reutilizar la [guía de Terraform y CD](hito-4.md#preparación-del-entorno) con VM y estado propios en `spaincentral`. Configurar `public_dns_label` al aprovisionar. El modo privado usa el valor vacío. Con etiqueta pública, el NSG habilita TCP 80/443 para Caddy y conserva el acceso SSH restringido. API y PostgreSQL se mantienen internos.
2. Configurar `H5_PUBLIC_DNS_LABEL` en las variables del repositorio con el mismo valor de Terraform y completar los entornos y credenciales OIDC descritos en el Hito 4. Usar `public_web_url` de Terraform para verificar la URL. Habilitar `H4_CD_ENABLED` cuando la auditoría pueda acceder al estado.
3. La CI publica los digests y CD despliega el commit validado. Caddy resuelve los certificados en el dominio de Azure y valida HTTPS antes de confirmar el despliegue. El modo público usa el volumen de datos `/srv/dasradio/data/postgres-public` con el catálogo de tonos. El modo privado usa `/srv/dasradio/data/postgres`. Elegir el modo al aprovisionar la VM. El bot es un perfil opcional de la aplicación.
4. Verificar `https://<dominio>/health` desde una red externa, abrir la web y comprobar una sesión de escucha con los tonos. Para una evaluación temporal, guardar evidencias, desactivar `H4_CD_ENABLED` y aplicar la [retirada del entorno](hito-4.md#evidencia-de-ejecución-y-residencia) cuando termine la última ejecución. Reservar la URL durante la ventana de corrección aprovisionando de nuevo con la misma etiqueta, sujeta a disponibilidad.

## Reproducir las pruebas de carga

El script [radio-public.js](../performance/radio-public.js) utiliza [k6](https://grafana.com/docs/k6/latest/set-up/install-k6/). Cada usuario virtual carga la página, abre una sesión, consulta el estado de la emisión, solicita rangos de audio, renueva la sesión y la cierra. Ejecutar contra la instancia propia de demostración. La fase de estrés prueba una concurrencia superior al límite actual de 200 sesiones simultáneas por emisora.

```bash
BASE_URL=https://<dominio> PHASE=smoke k6 run performance/radio-public.js

for phase in baseline load stress recovery; do
  BASE_URL=https://<dominio> PHASE="$phase" k6 run performance/radio-public.js
  sleep 10
done
```

Las fases usan, respectivamente, 5, 40, 220 y 5 usuarios virtuales. Cada ejecución genera un JSON con peticiones por segundo, percentiles p95 y p99, tasa HTTP 5xx, errores de red y comprobaciones funcionales. Los criterios de la práctica usan la evidencia observada. El guion compara la salud de las fases ordinarias y registra la sobrecarga aunque haya respuestas 5xx en estrés. Durante cada fase, [collect-resources.sh](../performance/collect-resources.sh) recoge CPU y memoria mediante `docker stats` en la VM. Alinear los muestreos con las horas de inicio y final de cada ejecución.

Para verificar la recuperación ante pérdida de dependencia, detener PostgreSQL en el laboratorio de evaluación, observar `/health` y restaurarlo. Registrar el tiempo hasta recuperar la respuesta HTTP 200 y comprobar una sesión nueva. El reloj de la emisora vive en un único proceso y las sesiones web se conservan en memoria. Las mediciones corresponden a una VM y una emisora y sirven para dimensionar esa configuración. [Diseño de reproducción compartida](reproduccion-compartida.md#límites-actuales)
