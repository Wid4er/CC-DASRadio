# Preparación del Hito 3 — 6 de diciembre de 2026

Comprobaciones realizadas con asistencia de Codex, mediante Azure CLI y consultas de solo lectura al catálogo, políticas y cuotas. Se han omitido identificadores de suscripción, tenant, usuario y direcciones personales.

| Comprobacion | Resultado observado |
|---|---|
| Suscripción | Azure for Students, Enabled; crédito de 100 USD confirmado por el autor. |
| Permisos efectivos | Acciones de administracion `*`, sin exclusiones en la respuesta consultada. |
| Regiones permitidas | germanywestcentral, belgiumcentral, spaincentral, denmarkeast, switzerlandnorth. |
| Restriccion adicional | West Europe bloqueada por política de la suscripción. |
| Proveedores | Compute, Network y Storage registrados durante la preparación. |
| Cuota Spain Central | 6 vCPU regionales, 0 usadas; Basv2: 10 vCPU, 0 usadas. |
| VM candidata | Standard_B2als_v2, x64, 2 vCPU y 4 GB; zona 3 restringida, sin solicitar zona en Terraform. |
| Imagen consultada | Canonical:ubuntu-24_04-lts:server:24.04.202612030; x64, generación V2. |
| Herramientas locales | Terraform 1.17.3, Azure CLI 2.94.0, AzureRM 5.16.0 firmado por HashiCorp. |

Consultas reproducibles, una vez iniciada la sesion y seleccionada la suscripción:

```bash
az account show --query '{name:name,state:state}' -o table
az policy assignment list --query '[].{name:name,parameters:parameters}' -o json
az provider list --query "[?namespace=='Microsoft.Compute' || namespace=='Microsoft.Network' || namespace=='Microsoft.Storage'].{name:namespace,state:registrationState}" -o table
az vm list-usage -l spaincentral --query "[?name.value=='cores' || name.value=='standardBasv2Family'].{name:name.value,used:currentValue,limit:limit}" -o table
az vm list-skus -l spaincentral --resource-type virtualMachines --size Standard_B2als_v2 --all -o json
az vm image show -l spaincentral --urn Canonical:ubuntu-24_04-lts:server:24.04.202612030 --query '{version:name,architecture:architecture,generation:hyperVGeneration}' -o json
```

Esta evidencia no demuestra recursos desplegados, recepcion de audio, montaje real del disco, bloqueo concurrente observado ni reconciliación. Esas comprobaciones requieren ejecutar y documentar el [laboratorio](../../../infra/terraform/README.md).
