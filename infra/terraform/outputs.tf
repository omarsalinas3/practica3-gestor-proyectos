output "url_frontend" {
  description = "Direccion publica de la aplicacion."
  value       = render_web_service.frontend.url
}

output "url_backend" {
  description = "Direccion publica de la API."
  value       = render_web_service.backend.url
}

output "id_frontend" {
  value = render_web_service.frontend.id
}

output "id_backend" {
  value = render_web_service.backend.id
}

output "neon_proyecto" {
  value = neon_project.bd.id
}

# Destinos para Prometheus (monitoreo/prometheus/targets/*.json)
output "destinos_prometheus" {
  value = [
    { targets = [trimprefix(render_web_service.backend.url, "https://")], labels = { entorno = "nube", servicio = "backend" } },
    { targets = [trimprefix(render_web_service.frontend.url, "https://")], labels = { entorno = "nube", servicio = "frontend" } },
  ]
}
