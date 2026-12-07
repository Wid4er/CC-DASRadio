# Capturas manuales del laboratorio

Las cuatro capturas fueron tomadas manualmente por el autor en Azure Portal durante la ejecución del laboratorio del 7 de diciembre de 2026. Las operaciones de Terraform y las consultas de contraste se realizaron con asistencia de Codex. Las salidas reales de comandos se conservan por separado y se enlazan a continuación.

| Archivo | Pantalla y contenido |
|---|---|
| `01-vm-creada.png` | Azure Portal → Máquinas virtuales → `dasradio-h3-vm` → Información general. Deben verse nombre, región y estado en ejecución. |
| `02-cambio-manual.png` | En esa misma VM → Etiquetas. Cambiar únicamente `reconciler` de `desired` a `manual-change`, guardar y capturar el valor guardado. |
| `03-etiqueta-restaurada.png` | Después de aplicar la reconciliación con Terraform, actualizar la misma pantalla de Etiquetas y capturar `reconciler = desired`. |
| `04-recursos-eliminados.png` | Después de destruir la carga y el backend, Azure Portal → Grupos de recursos. Filtrar la lista por `dasradio-h3` y capturar que no hay resultados. |

## Sesión de capturas del 7 de diciembre de 2026

El laboratorio se recreó temporalmente para estas capturas: backend y VM en Spain Central, plan inicial sin cambios y etiqueta `reconciler = desired`. Las capturas 01 y 02 se recibieron y verificaron, y la consulta a Azure confirmó el cambio manual. Terraform detectó una única actualización de etiqueta, la corrigió y el plan posterior devolvió código 0. La captura 03 confirma la etiqueta restaurada y se recibió antes de iniciar la destrucción de esta sesión. La carga y el backend están eliminados: estados vacíos, ambos grupos ausentes e inventario del laboratorio vacío. La captura 04 muestra la lista filtrada sin resultados y completa las cuatro imágenes. La comprobación de destrucción del 6 de diciembre corresponde a la sesión anterior.

## Estado deseado

El [apply del backend](trazas/03-bootstrap-apply.txt) creó cuatro recursos y el [apply de la carga](trazas/07-workload-apply.txt) creó 17. El [plan inicial posterior](trazas/08-baseline-plan.txt) terminó sin cambios, con código 0 y la etiqueta declarada `desired`. La captura muestra el nombre de la VM, su estado en ejecución, Spain Central y la suscripción Azure for Students.

![Estado inicial de dasradio-h3-vm en Azure Portal](01-vm-creada.png)

## Inducción manual de deriva

El autor cambió únicamente la etiqueta `reconciler` de `desired` a `manual-change` desde **Tags / Etiquetas** en Azure Portal y guardó el cambio. La captura muestra el valor guardado, sin cambios pendientes de aplicar. El [registro de inducción](trazas/09-portal-induction.json) identifica la procedencia manual; no se modificó la configuración Terraform.

![Etiqueta reconciler con el cambio manual guardado](02-cambio-manual.png)

## Observación con Terraform

El [plan de observación](trazas/10-drift-plan.txt) devolvió código 2. Su [resumen](trazas/10-drift-plan-summary.json) identifica una sola actualización de `module.compute.azurerm_linux_virtual_machine.radio`: `reconciler = "manual-change" -> "desired"`, sin reemplazo de VM ni otros cambios.

## Reconciliación

El [apply corrector](trazas/11-reconcile-apply.txt) terminó con `0 added, 1 changed, 0 destroyed`. El [plan posterior](trazas/12-reconciled-plan.txt) devolvió código 0 y la [consulta a Azure](trazas/12-reconciled-tag.json) confirmó `desired`. El autor actualizó la pantalla de etiquetas y capturó el valor restaurado.

![Etiqueta reconciler restaurada a desired tras aplicar Terraform](03-etiqueta-restaurada.png)

## Verificación de destrucción

Se retiraron la carga y el backend de esta sesión; las trazas y la recuperación de una interrupción durante la destrucción se detallan más abajo. La [verificación final](trazas/20-final-verification.json) acredita ambos estados vacíos, ambos grupos ausentes e inventario del laboratorio vacío. Una [nueva consulta al recibir la captura 04](trazas/21-capture-final-verification.json) confirmó la ausencia de ambos grupos y de recursos del laboratorio.

La captura muestra **Resource groups**, suscripción **Azure for Students**, filtro de nombre `dasradio-h3`, todas las regiones y ningún resultado.

![Grupos de recursos filtrados por dasradio-h3 sin resultados tras la destrucción](04-recursos-eliminados.png)

## Orden de trabajo

1. Esperar a que termine el despliegue. Tomar la captura 01.
2. Abrir **Etiquetas** en el menú de la VM. Si no se localiza la opción, utilizar el buscador del menú lateral de ese recurso.
3. En la fila `reconciler`, sustituir el valor `desired` por `manual-change`. Mantener las demás etiquetas. Pulsar **Guardar** o **Aplicar**, actualizar la vista y tomar la captura 02.
4. Confirmar que ambas capturas están guardadas. Se ejecutará el plan de observación y se guardará su discrepancia antes de corregir nada.
5. Esperar a que Terraform aplique la corrección. Actualizar **Etiquetas** y tomar la captura 03. Confirmar que está guardada antes de destruir la infraestructura.
6. Después de la destrucción, buscar el servicio **Grupos de recursos** en la barra superior del portal. Dentro de la lista, filtrar por nombre `dasradio-h3`; actualizar y tomar la captura 04.

Guardar como PNG en este directorio. Recortar el área relevante sin modificar los valores mostrados; no es necesario incluir el correo, el perfil o datos de facturación. No eliminar recursos manualmente desde el portal durante esta secuencia: la destrucción debe quedar registrada por Terraform.

La captura de una etiqueta restaurada solo se toma después del `apply` corrector y no antes del cambio manual. Las cuatro imágenes están vinculadas a las trazas de la misma sesión, identificando su fecha y su autoría manual.

Referencia de interfaz: [editar etiquetas en Azure Portal](https://learn.microsoft.com/azure/azure-resource-manager/management/tag-resources-portal).

## Evidencias recibidas de esta sesión

- [VM creada: captura 01](01-vm-creada.png), aportada manualmente por el autor; el recorte público muestra nombre, ejecución en Spain Central y tipo de suscripción.
- [Cambio manual guardado: captura 02](02-cambio-manual.png), aportada manualmente por el autor; muestra `manual-change` guardado en Azure Portal.
- [Etiqueta restaurada: captura 03](03-etiqueta-restaurada.png), aportada manualmente por el autor después de la reconciliación; muestra `desired` guardado, sin cambios pendientes.
- [Grupos ausentes: captura 04](04-recursos-eliminados.png), aportada manualmente por el autor después de destruir carga y backend; muestra la suscripción y el filtro correctos, sin resultados.
- [Procedencia y hash de la captura 04](trazas/21-capture-teardown.json) y [manifiesto SHA-256 de las cuatro capturas](trazas/22-capture-manifest.json).
- [Procedencia y hash de la captura 03](trazas/13-capture-restored.json).
- [Procedencia de la deriva y hashes de los originales](trazas/09-portal-induction.json). Los hashes de originales se distinguen de los de las copias públicas recortadas en el manifiesto.
- [Plan de observación](trazas/10-drift-plan.txt): código 2, etiqueta `manual-change` → `desired`, sin reemplazo de VM.
- [Apply corrector](trazas/11-reconcile-apply.txt): cero recursos añadidos, uno modificado y cero destruidos.
- [Plan posterior](trazas/12-reconciled-plan.txt) y [consulta de etiqueta](trazas/12-reconciled-tag.json): código 0 y `desired`.
- [Plan de destrucción de la carga](trazas/14-workload-destroy-plan.txt): 17 eliminaciones previstas. La primera ejecución se interrumpió después de retirar los recursos de Azure y su salida completa no quedó guardada. El [registro de reanudación](trazas/15-interruption-and-resumption.json) conserva el grupo ya ausente y las dos entradas de estado pendientes de refrescar. Tras comprobar que no quedaba ningún proceso Terraform activo, se [liberó el bloqueo huérfano](trazas/15-orphan-lock-recovery.json) y se [repitió `destroy`](trazas/15-workload-destroy-resumed.txt); esta repetición devuelve cero recursos destruidos porque Azure ya los había eliminado. No se presenta ese cero como el total de la sesión.
- [Migración del backend a local](trazas/17-bootstrap-migrate-local.txt) y [destrucción del backend](trazas/19-bootstrap-destroy.txt): cuatro recursos destruidos.
- [Verificación final de esta sesión](trazas/20-final-verification.json): ambos estados con cero recursos, ambos grupos ausentes y ningún recurso del laboratorio restante.

Las trazas publicables sustituyen identificadores, direcciones y clave pública por marcadores. Las trazas de los planes de destrucción comienzan en su resumen y omiten el listado previo de atributos; los originales y planes binarios permanecen fuera de Git.

Las cuatro capturas originales permanecen intactas fuera de Git. Con autorización expresa del autor, se han preparado dos recortes rectangulares con ImageMagick para publicación: la 01 conserva la región `(0, 0, 1650, 600)` y excluye el identificador de suscripción y la IP; la 04 conserva `(0, 145, 2879, 1551)` y excluye la cabecera con el directorio. Las coordenadas indican izquierda, arriba, derecha y abajo sobre el original.

Los píxeles conservados coinciden exactamente con esas regiones de los originales. Las capturas 02 y 03 conservan todos sus bytes. El [manifiesto](trazas/22-capture-manifest.json) registra los hashes originales y públicos y los recortes; los registros de procedencia siguen identificando los originales privados. La [tarea #23](https://github.com/Wid4er/CC-DASRadio/issues/23) enlaza la publicación de esta evidencia.
