terraform {
  required_version = ">= 1.9.0"

  required_providers {
    render = {
      source  = "render-oss/render"
      version = "~> 1.9"
    }
    neon = {
      source  = "kislerdm/neon"
      version = "0.18.0" # proveedor de la comunidad: version exacta para reproducibilidad
    }
  }

  # Estado remoto en PostgreSQL (la cadena de conexion llega por la variable de entorno PG_CONN_STR).
  # Permite aplicar los cambios desde GitHub Actions y desde un equipo local sobre el mismo estado.
  backend "pg" {
    schema_name = "terraform_gestor"
  }
}

# Las claves se leen de las variables de entorno RENDER_API_KEY y NEON_API_KEY (nunca del repositorio).
provider "render" {
  owner_id = var.render_owner_id
}

provider "neon" {}
