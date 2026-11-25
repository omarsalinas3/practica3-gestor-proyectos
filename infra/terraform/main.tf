# Infraestructura del Gestor de proyectos en la nube:
#   Neon  -> base de datos PostgreSQL
#   Render -> microservicio backend y microservicio frontend (imagenes Docker construidas desde el repositorio)

resource "neon_project" "bd" {
  name                      = "${var.prefijo}-bd"
  org_id                    = var.neon_org_id
  region_id                 = var.region_neon
  pg_version                = 16
  history_retention_seconds = 21600 # maximo del plan gratuito (6 horas)
  autoscaling_limit_min_cu  = 0.25
  autoscaling_limit_max_cu  = 0.25
}

locals {
  env_backend = {
    SPRING_DATASOURCE_URL                      = "jdbc:postgresql://${neon_project.bd.database_host}/${neon_project.bd.database_name}?sslmode=require"
    SPRING_DATASOURCE_USERNAME                 = neon_project.bd.database_user
    SPRING_DATASOURCE_PASSWORD                 = neon_project.bd.database_password
    SPRING_DATASOURCE_HIKARI_MAXIMUM_POOL_SIZE = "5"
    SPRING_JPA_SHOW_SQL                        = "false"
    SERVER_PORT                                = "10000"
    JAVA_TOOL_OPTIONS                          = var.java_opts
    METRICS_TOKEN                              = var.metrics_token
  }

  env_frontend = {
    GESTOR_BACKEND_URL = render_web_service.backend.url
    SERVER_PORT        = "10000"
    JAVA_TOOL_OPTIONS  = var.java_opts
    METRICS_TOKEN      = var.metrics_token
  }
}

# El proveedor de Render (v1.9.1) no puede actualizar servicios del plan gratuito
# (render-oss/terraform-provider-render, issue #80). Por eso cualquier cambio de configuracion
# recrea el servicio en lugar de actualizarlo. El codigo se actualiza con despliegues por API (CI/CD).
resource "terraform_data" "config_backend" {
  input = sha256(jsonencode([local.env_backend, var.repo_url, var.rama, var.plan_render]))
}

resource "terraform_data" "config_frontend" {
  input = sha256(jsonencode([local.env_frontend, var.repo_url, var.rama, var.plan_render]))
}

resource "render_web_service" "backend" {
  name   = "${var.prefijo}-backend"
  plan   = var.plan_render
  region = var.region_render

  runtime_source = {
    docker = {
      repo_url        = var.repo_url
      branch          = var.rama
      dockerfile_path = "./Ejercicio5MyAPIGestor/Dockerfile"
      context         = "./Ejercicio5MyAPIGestor"
      auto_deploy     = false # despliega GitHub Actions, solo si pasan las pruebas y la seguridad
    }
  }

  env_vars          = { for clave, valor in local.env_backend : clave => { value = valor } }
  health_check_path = "/actuator/health"

  lifecycle {
    replace_triggered_by = [terraform_data.config_backend]
  }
}

resource "render_web_service" "frontend" {
  name   = "${var.prefijo}-frontend"
  plan   = var.plan_render
  region = var.region_render

  runtime_source = {
    docker = {
      repo_url        = var.repo_url
      branch          = var.rama
      dockerfile_path = "./Ejercicio5Cliente/Dockerfile"
      context         = "./Ejercicio5Cliente"
      auto_deploy     = false
    }
  }

  env_vars          = { for clave, valor in local.env_frontend : clave => { value = valor } }
  health_check_path = "/actuator/health"

  lifecycle {
    replace_triggered_by = [terraform_data.config_frontend]
  }
}
