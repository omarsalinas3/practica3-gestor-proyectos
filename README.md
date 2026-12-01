# Gestor de proyectos — Circuito DevOps con Infraestructura como Código

[![CI/CD](https://github.com/omarsalinas3/practica3-gestor-proyectos/actions/workflows/ci-cd.yml/badge.svg)](https://github.com/omarsalinas3/practica3-gestor-proyectos/actions/workflows/ci-cd.yml)
[![Infraestructura](https://github.com/omarsalinas3/practica3-gestor-proyectos/actions/workflows/infraestructura.yml/badge.svg)](https://github.com/omarsalinas3/practica3-gestor-proyectos/actions/workflows/infraestructura.yml)

Sistema de administración de proyectos en Java 21 y Spring Boot conectado a una base de datos relacional, con su circuito DevOps completo.

![Arquitectura](docs/arquitectura/arquitectura.png)

| Componente | Carpeta | Descripción |
|---|---|---|
| Backend (API REST) | [`Ejercicio5MyAPIGestor`](Ejercicio5MyAPIGestor) | Spring Boot 2.7; usuarios, proyectos, tareas, asignaciones y comentarios |
| Frontend | [`Ejercicio5Cliente`](Ejercicio5Cliente) | Spring Boot 3.2 + Thymeleaf; consume la API |
| Base de datos | [`database`](database) | Esquema y validación (MariaDB local, PostgreSQL en la nube) |
| CI/CD | [`.github/workflows`](.github/workflows), [`jenkins`](jenkins) | Pruebas, cobertura, SAST, secretos, imágenes y despliegue |
| IaC | [`infra/terraform`](infra/terraform) | Neon (base de datos) y Render (microservicios) |
| Monitoreo | [`monitoreo`](monitoreo) | Prometheus, Grafana, Alertmanager, Blackbox y Loki |
| Rendimiento | [`rendimiento/k6`](rendimiento/k6) | Validaciones, carga y estrés con k6 |
| Informe y evidencias | [`docs`](docs) | Informe técnico, arquitectura y reportes |

## Ejecutar en local

```bash
cp .env.example .env      # define las contraseñas (por ejemplo: openssl rand -hex 16)
docker compose up -d --build
```

Aplicación en http://localhost:9080 y API en http://localhost:8081. Más detalle en [DESPLIEGUE_DOCKER.md](DESPLIEGUE_DOCKER.md).

## Monitoreo

```bash
cd monitoreo
cp .env.example .env      # GRAFANA_ADMIN_PASSWORD
# escribe el token de métricas en secretos/token_local y secretos/token_nube
docker compose up -d
```

Grafana en http://localhost:3000, Prometheus en :9090 y Alertmanager en :9093. Simulacro de incidente: `bash scripts/simulacro-incidente.sh`.

## Pruebas de validación y rendimiento (k6)

```bash
docker run --rm --network gestor-red -v "$PWD/rendimiento:/r" grafana/k6 run \
  -e BASE_URL=http://frontend:9080 -e API_URL=http://backend:8081 /r/k6/validaciones.js
```

En la nube: pestaña **Actions → Rendimiento (k6)**.

## Nube

1. Registrar las claves como secretos y aplicar Terraform: `powershell -ExecutionPolicy Bypass -File scripts\configurar-nube.ps1`
2. **Actions → Infraestructura (Terraform)** permite `plan`, `apply` y `destroy`.
3. El flujo **CI/CD** despliega en Render solo si pasan las pruebas y la seguridad.

No se incluyen contraseñas, tokens ni llaves en el repositorio.
