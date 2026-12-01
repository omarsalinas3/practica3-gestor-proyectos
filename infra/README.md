# Infraestructura como código

Terraform crea en la nube la base de datos (Neon, PostgreSQL 16) y los dos microservicios (Render, contenedores Docker construidos desde este repositorio).

## Requisitos (secretos y variables de GitHub Actions)

| Nombre | Tipo | De dónde sale |
|---|---|---|
| `RENDER_API_KEY` | secreto | Render → Account Settings → API Keys |
| `NEON_API_KEY` | secreto | Neon → Account settings → API keys |
| `PG_CONN_STR` | secreto | Conexión **directa** de una base PostgreSQL para el estado remoto |
| `METRICS_TOKEN` | secreto | Token de al menos 24 caracteres |
| `RENDER_OWNER_ID` | variable | Identificador del espacio de trabajo de Render (`tea-...`) |
| `NEON_ORG_ID` | variable | Identificador de la organización de Neon (`org-...`) |

El script `scripts/configurar-nube.ps1` registra los secretos (los escribe la persona propietaria; no se muestran ni se guardan) y lanza la creación.

## Uso

- GitHub → **Actions → Infraestructura (Terraform) → Run workflow**: `plan`, `apply` o `destroy`.
- En local, con las mismas variables de entorno (`TF_VAR_metrics_token`, `TF_VAR_render_owner_id`, `TF_VAR_neon_org_id`):

```bash
cd infra/terraform
terraform init
terraform plan
terraform apply
```

## Estado remoto en Neon: identificador del endpoint

El cliente PostgreSQL que incluye Terraform 1.9 no envía SNI, así que Neon rechaza la conexión con `Endpoint ID is not specified`. El flujo de GitHub Actions lo resuelve solo (deriva `ep-...` del host de `PG_CONN_STR` y lo pasa en `PGOPTIONS`). En local hay que hacer lo mismo antes de `terraform init`:

```powershell
$env:PGOPTIONS = 'endpoint=ep-xxxxxx-xxxxxx'   # primer segmento del host de la cadena de conexión
```

## Limitación conocida

El proveedor `render-oss/render` 1.9.1 no puede actualizar servicios del plan gratuito (issue #80). Por eso un cambio de configuración **recrea** el servicio (`replace_triggered_by`); los cambios de código se despliegan por la API desde el pipeline CI/CD.
