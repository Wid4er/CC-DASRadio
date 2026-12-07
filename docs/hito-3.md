# Hito 3 — Infraestructura en Azure

Se ha elegido **Azure for Students**. El autor ha confirmado 100 USD de crédito. El 6 de diciembre de 2026 se verificaron la sesion, permisos de administracion, políticas regionales, cuotas y catálogo de VM; se registraron los proveedores `Microsoft.Compute`, `Microsoft.Network` y `Microsoft.Storage`. No se atribuye al crédito una duracion ilimitada.

El [código y procedimiento reproducible](../infra/terraform/README.md) definen el aprovisionamiento y el experimento Reconciler. La [evidencia de preparación](evidencias/hito-3/preparacion.md) recoge el examen previo; la [evidencia de ejecución](evidencias/hito-3/ejecucion.md) distingue los resultados reales de los pasos pendientes.

## Correspondencia con el enunciado

| Requisito | Implementacion |
|---|---|
| Terraform modular | Directorio raiz y módulos `network`, `compute`, `persistence`; bootstrap separado para el estado. |
| Red y seguridad | VNet, subred de aplicación y privada, tablas de rutas y NSG; SSH desde una sola IPv4 `/32`. |
| Cómputo para contenedores | VM Ubuntu 24.04 x64, Docker y Compose mediante cloud-init sin secretos. |
| Persistencia | Disco de datos de 32 GiB; montaje por UUID y conexión con PostgreSQL mediante `infra/compose.azure.yaml`. |
| Estado remoto con bloqueo | Azure Blob Storage, autenticación Entra, contenedor privado y versionado; bloqueo nativo del backend `azurerm`. |
| Credenciales | Configuración real, estados y planes excluidos de Git. Clave privada SSH y token del bot custodiados en GitHub Secrets; Terraform no recibe secretos de aplicación. |
| Reconciler | Cambiar la etiqueta `reconciler` en el portal; guardar plan, reconciliación y segundo plan sin cambios. |
| Apagado | Guardar `destroy` y verificar recursos restantes, incluyendo la limpieza final del backend por separado. |

## Correspondencia con el Seminario 3

Se ha revisado el material docente **CC_Seminario3_Terraform.pdf**, de Claudia Villalonga Palliser, aportado por el autor. La demo utiliza el proveedor Docker; el seminario presenta Azure como otro proveedor compatible (pagina 5). Se adaptan los conceptos a la aplicación y al proveedor elegidos:

| Seminario | Aplicación al proyecto |
|---|---|
| Paginas 7 y 9: módulos, proveedores y recursos HCL | AzureRM fijado mediante restricciones y locks; módulos de red, cómputo y persistencia. |
| Pagina 10: grafo de dependencias | Referencias entre subred, NIC, VM y conexión del disco; el backend se crea antes de migrar el estado. |
| Paginas 11-16: escribir, planificar y aplicar | `init`, `fmt`, `validate`, plan guardado, revisión y `apply`; destrucción documentada. |
| Pagina 17: inspección del estado | `show` y `state list`; los estados reales se custodian en Blob Storage y no se publican. |
| Paginas 18-20: red, persistencia y cómputo | VNet/NSG/rutas, disco persistente y VM preparada para contenedores. Compose mantiene la separacion de los servicios del Hito 2. |

El ejemplo de la pagina 19 utiliza PostgreSQL 16 y `/var/lib/postgresql/data`. CC-DASRadio conserva su imagen PostgreSQL 18 y su destino `/var/lib/postgresql`; el override de Azure cambia el origen del almacenamiento, no la versión de la base de datos. El ejemplo Adminer de la pagina 20 ilustra dependencias y no se incorpora como servicio adicional.

## Dimensionamiento y limites

La suscripción permite `spaincentral`, `germanywestcentral`, `belgiumcentral`, `denmarkeast` y `switzerlandnorth`; West Europe esta bloqueada. Para anticipar el requisito de región UE del Hito 4 se descarta Suiza y se elige **Spain Central**. Se comprobo una cuota regional de 6 vCPU y una cuota Basv2 de 10 vCPU, ambas sin uso en la consulta.

La candidata es `Standard_B2als_v2`, con 2 vCPU y 4 GB. El catálogo restringe la zona 3; la configuración no solicita una zona. La disponibilidad de capacidad se confirma definitivamente al crear la VM. Las B1/B2 de primera generación aparecen bloqueadas para esta suscripción en España.

Se reutiliza la arquitectura actual: **una VM**, PostgreSQL y servicios en redes Docker separadas. La subred privada de Azure queda creada y sin cargas, reservada para una futura separacion; no se presenta PostgreSQL como desplegado en ella. La base de datos no pública su puerto, y la API/web conservan loopback. La evaluacion web usa un tunel SSH. El despliegue continuo desde GHCR corresponde al Hito 4.

## Presupuesto orientativo

Tarifas públicas en USD consultadas el 2026-12-06 para Spain Central, sin asumir descuentos o cantidades gratuitas:

| Recurso | Tarifa |
|---|---:|
| VM B2als v2 Linux | 0,0489 USD/h |
| IP pública IPv4 Standard | 0,005 USD/h |
| Disco HDD Standard S4, 32 GiB | 1,536 USD/mes por disco |
| Dos discos S4: sistema y PostgreSQL | 3,072 USD/mes |

Con una aproximacion de 730 horas/mes: **0,0581 USD/h**, **0,58 USD por 10 horas** o **42,42 USD por 730 horas**, más Blob Storage, operaciones, diagnosticos y transferencia. Son estimaciones, no consumos medidos ni un tope automatico. Los discos y la IP pueden seguir consumiendo crédito aunque se detenga la VM; el laboratorio termina con `terraform destroy`. El backend retenido se revisa y elimina aparte cuando se cierre el trabajo.

Fuente: [Azure Retail Prices API](https://learn.microsoft.com/rest/api/cost-management/retail-prices/azure-retail-prices), filtrando región, SKU, consumo Linux y excluyendo Spot/Low Priority.

## Estado de las evidencias

El [experimento del 7 de diciembre con las cuatro capturas manuales](evidencias/hito-3/capturas/README.md) enlaza cada pantalla del portal con las trazas de Terraform de esa misma sesión. Las capturas se han recibido y verificado. La [tarea #23](https://github.com/Wid4er/CC-DASRadio/issues/23), el [milestone del Hito 3](https://github.com/Wid4er/CC-DASRadio/milestone/3) y el [Project por hitos](https://github.com/users/Wid4er/projects/1/views/2) registran la PR, la CI y el estado de cierre de la entrega.

La prueba funcional de la radio en Azure y la transferencia del catálogo musical personal se han aparcado por decisión del autor. Este laboratorio acredita el host preparado para ejecutar contenedores y el experimento de infraestructura.

- [x] Bootstrap creado y ambos estados migrados a Blob Storage.
- [x] `apply` real y cloud-init completado: Docker, Compose y disco montado.
- [x] Captura del cambio manual de etiqueta en el portal, recibida y contrastada con Azure en la sesión del 7 de diciembre.
- [x] `plan -detailed-exitcode` con discrepancia exacta y código 2; deriva por CLI el 6 de diciembre y desde Azure Portal el 7 de diciembre.
- [x] Reconciliación mediante `apply` y plan posterior con código 0.
- [x] `destroy` de la carga y del backend; ambos grupos ausentes y ningún recurso de laboratorio restante.
- [x] Cuatro capturas del portal: estado inicial, cambio manual, etiqueta restaurada y grupos ausentes tras la destrucción.

La escucha audible del Hito 2 fue realizada según confirmacion del autor el 2026-12-06. Esa confirmacion se registra como prueba manual; no se atribuye a las pruebas automatizadas de infraestructura.
