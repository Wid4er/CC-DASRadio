# Hito 4 — Despliegue continuo en Azure

La [CI](../.github/workflows/ci.yml) valida la aplicación y Terraform, publica las tres imágenes del commit en GHCR y guarda sus digests como artefactos de esa ejecución. El [CD](../.github/workflows/cd.yml) se activa al terminar con éxito la CI de un `push` al `main` de este repositorio. Usa el SHA validado para el código y los archivos Compose y comprueba que sigue siendo el `main` actual antes de auditar y antes de enviar el despliegue. Una ejecución previa queda excluida aunque se relance su CI.

## Auditoría y despliegue

El job de auditoría inicializa el backend de la carga y ejecuta `terraform plan -detailed-exitcode` con lectura de recursos reales y bloqueo del estado. `0` permite desplegar, `2` bloquea por diferencias y cualquier error bloquea el job. El pipeline registra el código de salida. El operador investiga y reconcilia con el procedimiento del [Hito 3](../infra/terraform/README.md#experimento-reconciler-y-evidencias) y vuelve a ejecutar el job fallido una vez revisado el plan. El CD carece de permisos de aprovisionamiento.

El job de despliegue toma los digests de la ejecución de CI que lo activó. La VM recibe las configuraciones Compose y las referencias `@sha256`, descarga las imágenes antes de intervenir y verifica la revisión OCI. El reemplazo inmutable recrea los contenedores afectados y espera su salud. La comprobación de la API consulta PostgreSQL y la ruta `/api/state` verifica la comunicación web → API. Con una VM y un controlador de reproducción puede haber una interrupción durante el reemplazo. El despliegue conserva PostgreSQL en `/srv/dasradio/data/postgres` y comprueba el montaje antes de arrancar. Si la actualización falla, el script intenta reactivar la última versión saludable con las mismas credenciales. Cualquier migración futura debe conservar compatibilidad con dicha versión para que esa recuperación sea viable.

El primer despliegue real detectó que el directorio de datos recién creado por cloud-init pertenecía a `root` y conservaba permisos `0700`. PostgreSQL 18 necesita atravesar ese directorio para inicializar el subdirectorio de su versión. El despliegue asigna el directorio superior al usuario `postgres` de la imagen si todavía pertenece a `root`. La corrección conserva los permisos y termina en ese directorio, sin cambios recursivos ni borrado de datos. [Imagen oficial de PostgreSQL](https://hub.docker.com/_/postgres)

La web y la API siguen enlazadas a loopback. El acceso de evaluación puede hacerse por el túnel descrito en la [guía del Hito 3](../infra/terraform/README.md#aprovisionar-y-comprobar-el-servidor). El bot queda disponible mediante `H4_DISCORD_ENABLED=true` y `DISCORD_TOKEN`. La demostración web usa PostgreSQL y los dos tonos generados por la aplicación.

## Preparación del entorno

Reutilizar [Terraform](../infra/terraform/README.md) con configuración y directorios de trabajo privados propios del Hito 4. Fijar `name_prefix=dasradio-h4`, `location=spaincentral`, la versión concreta de Ubuntu y un tamaño de VM permitido. Consultar cuota y coste antes de aplicar. Crear primero el backend LRS y luego aprovisionar la carga. Usar `tfstate/hito4.tfstate` para la carga y conservar el estado del bootstrap fuera de ese contenedor, en el entorno privado de operación. La auditoría y el operador deben usar la misma suscripción, prefijo, región, tamaño, imagen, clave pública y CIDR administrativo. Registrar `Microsoft.ManagedIdentity` en Azure si aún falta, además de los proveedores requeridos en el Hito 3.

### Identidades de Azure y entornos de GitHub

Crear los entornos `hito4-audit` y `hito4-deploy` en **Settings → Environments**. En cada uno, restringir las ramas de despliegue a `main`. Asociar una identidad administrada asignada por el usuario a cada entorno mediante federación OIDC. Configurar el emisor `https://token.actions.githubusercontent.com` y la audiencia `api://AzureADTokenExchange`. Obtener el prefijo inmutable del repositorio con `gh api repos/Wid4er/CC-DASRadio/actions/oidc/customization/sub --jq .sub_claim_prefix` y añadir `:environment:hito4-audit` o `:environment:hito4-deploy` para obtener cada `sub`. [Formato OIDC de GitHub](https://docs.github.com/en/actions/reference/security/oidc#immutable-subject-claims)

| Identidad | Permisos Azure | Alcance |
| --- | --- | --- |
| `hito4-audit` | `Reader` | Grupo `dasradio-h4-rg`. |
| `hito4-audit` | `Storage Blob Data Contributor` para leer el estado y adquirir el lease de bloqueo | Contenedor `tfstate` de H4, reservado al estado de carga. |
| `hito4-deploy` | Rol personalizado con `Microsoft.Compute/virtualMachines/runCommands/read` y `Microsoft.Compute/virtualMachines/runCommands/write` | VM `dasradio-h4-vm`. |

Managed Run Command usa el agente de Azure y evita ampliar el NSG para los runners de GitHub. Este permiso permite ejecutar como administrador dentro de la VM de destino. El rol se asigna a esa VM y su identidad queda vinculada al entorno de despliegue. El operador de Terraform conserva la responsabilidad sobre aprovisionamiento, reconciliación y retirada de la infraestructura.

### Secrets y variables

| Ubicación | Configuración |
| --- | --- |
| Secretos de cada entorno | `AZURE_CLIENT_ID` de su identidad y `AZURE_TENANT_ID` y `AZURE_SUBSCRIPTION_ID` de Azure. OIDC emite credenciales temporales. |
| Secretos de `hito4-audit` | `H4_ADMIN_CIDR` y `H4_SSH_PUBLIC_KEY` con los datos públicos usados en Terraform. La clave SSH privada administrativa se custodia en GitHub Secrets y el pipeline no la solicita. |
| Variables de `hito4-audit` | `H4_TF_STATE_ACCOUNT`, `H4_VM_SIZE` y `H4_UBUNTU_IMAGE_VERSION`. |
| Secretos de `hito4-deploy` | `H4_POSTGRES_PASSWORD` y `H4_SERVICE_TOKEN` exclusivos del laboratorio. `DISCORD_TOKEN` se usa solo al habilitar Discord. |
| Variable de `hito4-deploy` | `H4_DISCORD_ENABLED=true` si se desea ejecutar el bot. |
| Variable del repositorio | `H4_CD_ENABLED=true` cuando la infraestructura, el estado y ambas identidades estén operativos. |

Las credenciales de aplicación llegan al proceso de despliegue como parámetros protegidos de Azure. El historial de versiones de la VM contiene los Compose y digests. Los secretos se usan en memoria durante el despliegue y en el entorno de los contenedores que los requieren, accesible para administradores del host. Los valores quedan fuera de Git, GHCR, cloud-init, Terraform y registros de CI/CD. Mantener la contraseña de PostgreSQL estable entre despliegues. Cambiar el secret por sí solo no cambia una contraseña ya inicializada en PostgreSQL.

## Evidencia de ejecución y residencia

Para verificar la entrega, registrar el enlace a una CI de `main` con sus imágenes, el CD asociado con código `0` y la comprobación de versión y salud en la VM. Introducir luego una deriva controlada en la etiqueta `reconciler` de la VM, acreditar el código `2` y el job de despliegue omitido. Restaurar el valor deseado con un plan revisado y verificar una nueva ejecución con código `0`. Usar el catálogo demo y comprobar que el estado de PostgreSQL persiste tras actualizar.

La comprobación de residencia cubre la VM, sus discos y la cuenta de estado en `spaincentral` (Madrid, España). Registrar sus regiones, la redundancia local del almacenamiento y el montaje de PostgreSQL. Azure opera el centro de datos y la infraestructura subyacente. El proyecto configura identidades, reglas de red, sistema invitado, acceso a datos y retención. GHCR aloja imágenes de aplicación y Actions conserva metadatos de ejecución y digests. Discord es un servicio externo y queda fuera de la prueba de residencia del laboratorio. Usar datos sintéticos y guardar únicamente evidencias revisadas, sin credenciales ni datos de cuenta innecesarios. [Regiones de Azure](https://learn.microsoft.com/en-us/azure/reliability/regions-list?tabs=europe)

Al cerrar un laboratorio temporal, desactivar `H4_CD_ENABLED` y comprobar que terminaron las ejecuciones en curso. Conservar evidencia y los datos autorizados, revisar el plan de destrucción y retirar la carga, las identidades de H4 y el backend en ese orden. El disco de la carga se elimina con Terraform. Confirmar después el inventario real y los estados finales.

## Resultados del laboratorio

| Comprobación | Resultado |
| --- | --- |
| Publicación desde `main` | Validación de aplicación y Terraform correctas. Tres imágenes en GHCR y sus digests asociados al commit `c810547dfaf9`. [CI de main](https://github.com/Wid4er/CC-DASRadio/actions/runs/52156759481) |
| Despliegue en Azure | Auditoría con código `0` y despliegue confirmado por Managed Run Command. La web y la API quedaron saludables con el disco montado y PostgreSQL operativo. [CD de despliegue](https://github.com/Wid4er/CC-DASRadio/actions/runs/52157105920/attempts/2) |
| Prueba funcional | Dos oyentes web compartieron la emisión. La prueba leyó audio de demostración por HTTP y verificó la salida de los oyentes. Se insertó un marcador de prueba en PostgreSQL para comprobar la persistencia tras la siguiente actualización. |
| Deriva real | Se cambió solo la etiqueta `reconciler` de la VM de `desired` a `manual-change`. La auditoría devolvió `2` y se omitió el despliegue. [CD bloqueado](https://github.com/Wid4er/CC-DASRadio/actions/runs/52157105920/attempts/3) |
| Reconciliación | El operador aplicó un plan revisado con una actualización de la etiqueta, cero altas y cero bajas. La siguiente auditoría de Terraform devolvió `0`. |
| Residencia e IAM | El inventario real registró la carga y el backend en `spaincentral`. El backend informó `Standard_LRS`. Se comprobó el alcance real de las tres asignaciones de rol y los dos permisos de Managed Run Command de la identidad de despliegue. |

El [seguimiento del Hito 4](https://github.com/Wid4er/CC-DASRadio/issues/26) enlaza los resultados finales de actualización, persistencia y retirada. Las ejecuciones y consultas de evidencia se realizaron con asistencia de Codex.
