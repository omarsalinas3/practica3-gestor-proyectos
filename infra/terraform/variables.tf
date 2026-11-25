variable "render_owner_id" {
  description = "Identificador del espacio de trabajo de Render (tea-...). No es secreto."
  type        = string
}

variable "neon_org_id" {
  description = "Identificador de la organizacion de Neon (org-...). No es secreto."
  type        = string
}

variable "metrics_token" {
  description = "Token Bearer que protege /actuator/prometheus. Se pasa como TF_VAR_metrics_token; nunca va en el repositorio."
  type        = string
  sensitive   = true

  validation {
    condition     = length(var.metrics_token) >= 24
    error_message = "Usa un token de al menos 24 caracteres (por ejemplo: openssl rand -hex 24)."
  }
}

variable "prefijo" {
  description = "Prefijo de los nombres de los recursos en la nube."
  type        = string
  default     = "gestor-iac"
}

variable "repo_url" {
  description = "Repositorio que Render clona para construir las imagenes Docker."
  type        = string
  default     = "https://github.com/omarsalinas3/practica3-gestor-proyectos"
}

variable "rama" {
  description = "Rama que se despliega."
  type        = string
  default     = "main"
}

variable "region_render" {
  type    = string
  default = "oregon"
}

variable "region_neon" {
  description = "Region de Neon; us-west-2 esta junto a la region oregon de Render."
  type        = string
  default     = "aws-us-west-2"
}

variable "plan_render" {
  description = "Plan de los servicios web. El gratuito se duerme tras 15 minutos sin trafico."
  type        = string
  default     = "free"
}

variable "java_opts" {
  description = "Opciones de la JVM ajustadas a instancias de 512 MB."
  type        = string
  default     = "-Xmx280m -XX:+UseSerialGC -XX:MaxMetaspaceSize=128m"
}
