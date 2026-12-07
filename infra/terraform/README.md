# Laboratorio Terraform — Azure

El [plan del Hito 3](../../docs/hito-3.md) explica requisitos, región, coste y limites. La [evidencia de preparación](../../docs/evidencias/hito-3/preparacion.md) y el [registro de ejecución](../../docs/evidencias/hito-3/ejecucion.md) distinguen lo comprobado de lo pendiente. Esta guía describe el procedimiento reproducible; el registro acredita únicamente las operaciones ejecutadas.

## Estructura

```text
terraform/
  main.tf, providers.tf, variables.tf, outputs.tf, versions.tf, backend.tf
  bootstrap/          # Almacenamiento y permisos del estado; ciclo de vida separado.
  modules/network/    # VNet, subredes, NSG y tablas de rutas.
  modules/compute/    # VM, NIC, IP Standard y cloud-init sin secretos.
  modules/persistence/# Disco de datos y conexion a LUN 0.
  tests/              # Planes simulados y controles de seguridad.
```

Los comandos siguientes se ejecutan **desde la raiz de CC-DASRadio**, en Bash. Se requieren Terraform 1.17.3 y Azure CLI; los locks fijan AzureRM 5.16.0. El [backend azurerm](https://developer.hashicorp.com/terraform/language/backend/azurerm) proporciona bloqueo nativo de blobs. La validación de CI usa proveedores simulados, sin acceso a Azure.

## Preparación y credenciales

```bash
umask 077
az login
az account set --subscription "Azure for Students"
az account show --query '{name:name,state:state}' -o table
export TF_VAR_subscription_id="$(az account show --query id -o tsv)"
export TF_VAR_admin_cidr="203.0.113.10/32" # Sustituir por la IPv4 publica real.
export TF_VAR_ssh_public_key="$(cat /ruta/a/la/clave-publica.pub)"
export TF_VAR_ubuntu_image_version="24.04.202612030"
export TF_VAR_storage_account_name="REEMPLAZAR_POR_NOMBRE_UNICO"
```

La clave pública debe corresponder a una privada custodiada en GitHub Secrets. Terraform **no genera ni recibe la privada**, el token de Discord, la contraseña de PostgreSQL ni `SERVICE_TOKEN`. La sesion interactiva de Azure CLI se conserva localmente fuera de Git. La automatizacion del Hito 4 entregará los secretos al ejecutar los contenedores; no se insertan en cloud-init, imagenes o planes Terraform. La configuración real `.tfvars`/`.tfbackend`, estados, planes y `.terraform/` estan ignorados; los locks y ejemplos se versionan.

El estado se trata como información privada aunque se utilice `sensitive`: esa marca solo oculta valores en pantalla. El backend usa Entra ID, TLS, almacenamiento cifrado, contenedor privado y versionado; el acceso por Shared Key esta deshabilitado. Su endpoint de red es público con autenticación, no un Private Endpoint. El permiso `Storage Blob Data Contributor` se concede al operador exclusivamente sobre la cuenta de almacenamiento de este laboratorio. No se asigna un rol a toda la suscripción desde este código.

Revisar políticas y cuotas siguiendo la evidencia de preparación. Si faltan proveedores, registrarlos (no crea VM ni discos):

```bash
az provider register --namespace Microsoft.Compute --wait
az provider register --namespace Microsoft.Network --wait
az provider register --namespace Microsoft.Storage --wait
```

La versión de Ubuntu debe existir en la región. Para actualizarla, consultar y fijar una versión numerica, revisar el cambio de plan y no sustituirla por `latest`:

```bash
az vm image show -l spaincentral --urn Canonical:ubuntu-24_04-lts:server:latest --query name -o tsv
```

## Validación sin crear infraestructura

```bash
terraform -chdir=infra/terraform fmt -check -recursive
terraform -chdir=infra/terraform init -backend=false -input=false -lockfile=readonly
terraform -chdir=infra/terraform validate
terraform -chdir=infra/terraform test
terraform -chdir=infra/terraform/bootstrap init -backend=false -input=false -lockfile=readonly
terraform -chdir=infra/terraform/bootstrap validate
```

Las pruebas comprueban un plan completo simulado, rechazo de SSH abierto, región fuera de la UE, imagen mutable, entradas del NSG, rutas privadas y configuración segura del estado. No acreditan capacidad disponible, montaje efectivo o conectividad real.

## Crear el backend y migrar los estados

El bootstrap tiene inicialmente estado local para resolver la dependencia del propio backend. Revisar su plan antes de aplicar:

```bash
terraform -chdir=infra/terraform/bootstrap plan -out=bootstrap.tfplan
terraform -chdir=infra/terraform/bootstrap apply bootstrap.tfplan
```

Crear `infra/terraform/backend.tfbackend` a partir del ejemplo con el grupo y almacenamiento devueltos por `terraform -chdir=infra/terraform/bootstrap output backend`. No contiene claves de acceso. El nombre del contenedor es `tfstate`; la clave del estado principal es `hito3.tfstate`.

Migrar también el estado del bootstrap a otro blob del mismo contenedor, conservando el fichero local hasta confirmar que la migración ha terminado:

```bash
cp infra/terraform/bootstrap/backend.tf.example infra/terraform/bootstrap/backend.tf
terraform -chdir=infra/terraform/bootstrap init -migrate-state -backend-config=../backend.tfbackend -backend-config=key=bootstrap.tfstate
terraform -chdir=infra/terraform init -reconfigure -backend-config=backend.tfbackend
```

Aceptar la copia de estado solo despues de comprobar el origen y el destino mostrados. La propagación del rol de datos puede tardar varios minutos; ante un 403, comprobar el rol y esperar antes de reintentar, sin habilitar Shared Key. Conservar evidencia del contenedor privado, versionado y un bloqueo observado mientras Terraform opera; no romper un lease activo para simular una prueba.

## Aprovisionar y comprobar el servidor

```bash
terraform -chdir=infra/terraform plan -out=workload.tfplan
terraform -chdir=infra/terraform apply workload.tfplan
terraform -chdir=infra/terraform output
```

El plan crea exclusivamente recursos con el prefijo del laboratorio. Antes de aplicar, revisar región, tamaño y coste descritos en el plan del hito. Crear una VM puede fallar por capacidad aunque el SKU y la cuota esten disponibles; no ampliar el tamaño sin revisar el coste.

La IP Standard de la NIC proporciona salida explícita. Las subredes tienen deshabilitada la salida implicita de Azure. La subred privada no aloja cargas en esta primera configuración; su ruta predeterminada descarta Internet. PostgreSQL esta aislado en la red Docker interna, sin puerto publicado. El NSG solo permite SSH desde `admin_cidr`; la evaluacion web conserva `127.0.0.1:8080` y se accede mediante el tunel indicado en los outputs.

Comprobar el bootstrap de la VM sin imprimir secretos:

```bash
az vm run-command invoke --resource-group dasradio-h3-rg --name dasradio-h3-vm --command-id RunShellScript --scripts 'set -eu' 'cloud-init status --wait' 'docker --version' 'docker compose version' 'findmnt /srv/dasradio/data' 'systemctl is-active docker' --query 'value[].message' -o tsv
```

Cloud-init espera el disco LUN 0, formatea únicamente un disco sin firmas, monta por UUID y prepara el directorio de datos. Rechaza sistemas de archivos desconocidos. Docker depende del montaje, evitando iniciar PostgreSQL sobre un directorio alternativo si el disco falta. El registro de ejecución recoge el montaje y una segunda ejecución del preparador conservando un archivo de prueba; no sustituye una futura comprobacion de la aplicación con PostgreSQL desplegado.

`infra/compose.azure.yaml` conecta `/srv/dasradio/data/postgres` con el destino de PostgreSQL y fija las imagenes GHCR mediante `IMAGE_REVISION` (SHA completo). Se combinara con `compose.yaml` usando `up --no-build`, una vez entregadas las credenciales por el proceso autorizado. El Hito 3 prepara el host; la automatizacion del despliegue y de los secretos corresponde al Hito 4.

## Experimento Reconciler y evidencias

El [registro del experimento en Azure Portal](../../docs/evidencias/hito-3/capturas/README.md) contiene las cuatro capturas manuales del 7 de diciembre, las trazas de observación y reconciliación y la verificación de destrucción de esa sesión.

Guardar capturas y trazas revisadas en `docs/evidencias/hito-3/`; eliminar datos personales, identificadores innecesarios y cualquier secreto antes de versionarlas. Los planes binarios y estados no se publican. Las consultas y las pruebas recogidas por Codex se identificaran como tales.

1. **Estado deseado.** Guardar el resultado del `apply`, la VM y sus etiquetas en el portal. Ejecutar un plan posterior sin cambios y registrar su código 0.
2. **Deriva manual.** En Azure Portal, abrir la VM `dasradio-h3-vm`, seleccionar **Etiquetas** y cambiar solamente `reconciler` de `desired` a `manual-change`. Guardar captura del cambio. No modificar el fichero Terraform ni flexibilizar reglas de acceso.
3. **Observación.** Ejecutar el siguiente plan. El código 2 indica cambios; 0 indica ausencia de cambios y 1 un error. La discrepancia esperada es `reconciler = "manual-change" -> "desired"` en la VM, sin reemplazo de la instancia.

```bash
terraform -chdir=infra/terraform plan -detailed-exitcode -out=reconcile.tfplan
echo "$?"
```

4. **Reconciliación.** Aplicar el plan revisado y guardar la salida y la etiqueta restaurada:

```bash
terraform -chdir=infra/terraform apply reconcile.tfplan
terraform -chdir=infra/terraform plan -detailed-exitcode
echo "$?"
```

El segundo plan debe devolver 0. No usar `refresh-only`, `ignore_changes` ni importar el cambio manual como nuevo estado deseado. Terraform actua cuando se ejecuta; en este hito no existe un reconciliador autonomo continuo. La auditoria automatizada previa al CD se incorpora en el Hito 4.

## Destrucción y control del gasto

El siguiente comando destruye también el disco de datos de este laboratorio. Exportar antes cualquier dato que se quiera conservar. No importar en esta prueba el catálogo musical personal.

```bash
terraform -chdir=infra/terraform destroy
terraform -chdir=infra/terraform state list
az resource list --resource-group dasradio-h3-rg --query '[].{name:name,type:type}' -o table
az group exists --name dasradio-h3-rg
```

Guardar la salida de destrucción, el estado vacío y la ausencia del grupo. `az resource list` puede devolver ResourceGroupNotFound tras destruir el grupo; `az group exists` debe devolver `false`. Registrar por separado que `dasradio-h3-state-rg` sigue existiendo: retener el backend tiene un pequeño consumo y **no equivale a haber eliminado toda la infraestructura**.

Al cerrar definitivamente el laboratorio, guardar la evidencia y una copia privada del estado principal vacío. Retirar el `bootstrap/backend.tf` generado y migrar el estado del bootstrap a local **antes de borrar su propio almacenamiento**:

```bash
terraform -chdir=infra/terraform state pull > infra/terraform/final-empty.tfstate
rm infra/terraform/bootstrap/backend.tf
terraform -chdir=infra/terraform/bootstrap init -migrate-state
terraform -chdir=infra/terraform/bootstrap destroy
az group exists --name dasradio-h3-state-rg
```

Confirmar la copia a local, comprobar que el ultimo comando devuelve `false` y conservar solo las evidencias necesarias fuera de los estados privados. Este cierre permite documentar la eliminacion tanto de la carga como del backend, sin perder el estado mientras se realiza la destrucción.
