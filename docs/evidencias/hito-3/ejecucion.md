# Ejecución del laboratorio Azure — 6 de diciembre de 2026

Operaciones realizadas con asistencia de Codex y autenticación local del autor. El [procedimiento](../../../infra/terraform/README.md) permite reproducirlas. Los estados y planes binarios se conservan fuera de Git; las trazas que se publiquen deben omitir identificadores personales y direcciones del administrador.

## Resultados comprobados

| Comprobacion | Resultado real |
|---|---|
| Terraform | 1.17.3; AzureRM 5.16.0 firmado y fijado en los locks. |
| Validación | `fmt`, `validate` de carga y bootstrap; seis pruebas Terraform simuladas correctas, también sin Azure CLI en PATH ni sesion de Azure disponible. |
| Workflow | actionlint 1.7.12 correcto, sin ShellCheck; YAML y enlaces locales revisados. No se presenta como una ejecución remota de Actions. |
| Compose Azure | Configuración validada con y sin Discord, sin credenciales reales; PostgreSQL usa bind al disco y web/API conservan loopback. |
| Backend inicial | `Apply complete! Resources: 4 added, 0 changed, 0 destroyed.` |
| Estado | Bootstrap migrado a `bootstrap.tfstate`; carga inicializada con `hito3.tfstate`. |
| Seguridad del backend | Blobs públicos deshabilitados, Shared Key deshabilitada, HTTPS obligatorio, TLS 1.2 y claves de cifrado de Microsoft.Storage. Contenedor sin acceso público; versionado y borrado recuperable habilitados. |
| Bloqueo observado durante apply | Lease `duration=infinite`, `state=leased`, `status=locked`. |
| Carga | `Apply complete! Resources: 17 added, 0 changed, 0 destroyed.` |
| Plan inicial posterior | Código 0: `No changes. Your infrastructure matches the configuration.` |
| Cloud-init | `status: done`. |
| Docker | 29.1.3, paquete Ubuntu 24.04. |
| Compose | 2.40.3. |
| Disco | `/srv/dasradio/data`, ext4; servicio Docker activo y directorio de PostgreSQL existente. |
| Preparador repetido | `DATA_MOUNT_AND_IDEMPOTENCE_OK`; archivo testigo conservado tras repetir el script, sin formatear el sistema existente. |

## Experimento Reconciler por CLI

El autor indico continuar con Azure CLI y dejar pendientes las capturas del portal. La descripcion del enunciado admite CLI para inducir la deriva; su listado de entregables pide la modificación desde la consola web. Por tanto, se acredita el comportamiento mediante trazas y se mantiene pendiente esa captura GUI, sin presentar ambas evidencias como equivalentes.

| Fase | Resultado real |
|---|---|
| Deseado | Tras el despliegue, plan con código 0 y etiqueta `reconciler=desired`. |
| Inducción | `az vm update --resource-group dasradio-h3-rg --name dasradio-h3-vm --set tags.reconciler=manual-change`; consulta posterior confirma `manual-change`. No se modifica HCL. |
| Observación | `plan -detailed-exitcode` devuelve 2. Único recurso: `module.compute.azurerm_linux_virtual_machine.radio`; única accion `update`, etiqueta `manual-change` -> `desired`, cero reemplazos y cero cambios adicionales. |
| Reconciliación | `Apply complete! Resources: 0 added, 1 changed, 0 destroyed.` |
| Convergencia | Plan posterior con código 0: `No changes. Your infrastructure matches the configuration.` La consulta a Azure devuelve `desired`. |

El plan se reviso antes de aplicar: no abre puertos, no aumenta el tamaño y no reemplaza la VM. El experimento muestra reconciliación bajo demanda; no se atribuye a Terraform un bucle autonomo permanente.

## Cierre

Se reviso un plan con 17 eliminaciones y se ejecuto `terraform destroy` sobre la carga: **`Destroy complete! Resources: 17 destroyed.`** El estado principal quedo vacío y `az group exists --name dasradio-h3-rg` devolvio `false`.

Antes de eliminar el almacenamiento que contenia su propio estado, se guardo una copia privada del estado principal vacío y se migro el estado del bootstrap de Blob Storage a local. Despues se revisaron las cuatro eliminaciones y se ejecuto `terraform destroy` sobre el bootstrap: **`Destroy complete! Resources: 4 destroyed.`** Su estado también quedo vacío.

Consulta independiente final:

```json
{
  "workload_state_resource_count": 0,
  "bootstrap_state_resource_count": 0,
  "workload_group_exists": false,
  "backend_group_exists": false,
  "remaining_lab_resources": []
}
```

**No quedan VM, discos, IP, red ni almacenamiento del laboratorio en Azure.** Los proveedores de Azure registrados no se desregistran; no son recursos facturables del laboratorio. El crédito consumido no se presenta como cero: esta comprobacion acredita la retirada de recursos, no una liquidacion de facturacion en tiempo real.

## Trazas revisadas

Se publican salidas reales con UUID, dirección del administrador, IP de la VM, nombre de almacenamiento y clave pública sustituidos por marcadores. Las trazas de destrucción comienzan en el resumen del plan; se omite su listado previo de atributos. Los originales completos, estados y planes binarios permanecen fuera de Git.

| Fase | Archivos |
|---|---|
| Backend | [Creación](01-bootstrap-apply.txt), [seguridad y bloqueo](02-backend-verification.json). |
| Aprovisionamiento | [Plan](03-workload-plan.txt), [apply](04-workload-apply.txt), [plan sin cambios](05-baseline-plan.txt). |
| Servidor y datos | [Cloud-init, Docker, Compose y disco](06-host-verification.json), [inventario previo](12-resources-before.json). |
| Deriva | [Inducción CLI](07-drift-induction.json), [plan de observación](08-drift-plan.txt), [resumen de la discrepancia](09-drift-plan-summary.json). |
| Reconciliación | [Apply corrector](10-reconcile-apply.txt), [plan posterior sin cambios](11-reconciled-plan.txt). |
| Apagado | [Destroy de la carga](13-workload-destroy.txt), [destroy del backend](14-bootstrap-destroy.txt), [consulta final independiente](15-final-verification.json). |

En una [segunda sesión, el 7 de diciembre](capturas/README.md), el autor realizó el cambio desde Azure Portal y aportó las cuatro capturas: VM creada, cambio manual guardado, etiqueta restaurada y grupos ausentes tras la destrucción. Las trazas de esa sesión acreditan su propia observación, reconciliación y verificación final; se mantiene separado el experimento CLI del 6 de diciembre. Las imágenes están completas. La [tarea #23](https://github.com/Wid4er/CC-DASRadio/issues/23) registra la PR, las comprobaciones de publicación y el cierre del Hito 3.

La VM prepara el entorno para contenedores. No se han enviado credenciales del bot ni del PostgreSQL de la aplicación a Azure, y esta prueba de infraestructura no acredita una nueva reproduccion audible ni un despliegue continuo. La clave SSH del laboratorio se guarda como `H3_LAB_SSH_PRIVATE_KEY` en GitHub Secrets; su copia privada temporal local se elimino tras el alta.
