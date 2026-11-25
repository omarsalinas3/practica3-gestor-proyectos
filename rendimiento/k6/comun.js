// Funciones compartidas por los escenarios de k6 del Gestor de proyectos.
// Se prueba a traves del frontend (flujo real frontend -> backend -> base de datos).
import http from 'k6/http';

export const BASE = (__ENV.BASE_URL || 'http://localhost:9080').replace(/\/$/, '');
export const API = (__ENV.API_URL || 'http://localhost:8081').replace(/\/$/, '');
export const TOKEN_METRICAS = __ENV.METRICS_TOKEN || '';

const json = (nombre, extra = {}) => ({ headers: { 'Content-Type': 'application/json' }, tags: { name: nombre }, ...extra });

// Datos unicos por ejecucion para no chocar con otros registros y poder borrarlos al final.
export function datosUnicos() {
  const id = `${Date.now()}-${Math.floor(Math.random() * 1e6)}`;
  return { id, email: `k6.${id}@example.com`, clave: `Clave-${id}`, proyecto: `Proyecto k6 ${id}` };
}

export function pagina(ruta) {
  return http.get(`${BASE}${ruta}`, { tags: { name: `GET ${ruta}` } });
}

export function registrar(d) {
  return http.post(`${BASE}/saveUsuario`, {
    nombre: `Usuario k6 ${d.id}`, correo_electronico: d.email, contrasena: d.clave,
    rol: 'Estudiante', imagen_usuario: '#70FAB7',
  }, { redirects: 0, tags: { name: 'POST /saveUsuario' } });
}

export function login(email, clave) {
  return http.post(`${BASE}/verificarLogin`, JSON.stringify({ correo_electronico: email, contrasena: clave }), json('POST /verificarLogin'));
}

export function crearProyecto(nombre) {
  return http.post(`${BASE}/saveProyecto`, {
    nombre, descripcion: 'Creado por k6', fecha_inicio: '2026-11-24', fecha_finalizacion: '2026-12-04',
    estado_proyecto: 'En proceso', fondo: 'azul',
  }, { redirects: 0, tags: { name: 'POST /saveProyecto' } });
}

export function consultarProyectos() {
  return http.post(`${BASE}/consultarProyectos`, null, { tags: { name: 'POST /consultarProyectos' } });
}

export function lista(respuesta) {
  try { const datos = respuesta.json(); return Array.isArray(datos) ? datos : []; } catch (e) { return []; }
}

export function idDeProyecto(nombre) {
  const p = lista(consultarProyectos()).find((x) => x.nombre === nombre);
  return p ? p.id_proyecto : null;
}

export function eliminarProyecto(id) {
  return http.post(`${BASE}/eliminarProyecto`, JSON.stringify({ id_proyecto: id }), json('POST /eliminarProyecto', { redirects: 0 }));
}

export function eliminarUsuario(id) {
  return http.del(`${API}/deleteUsuario`, JSON.stringify({ id_usuario: id }), json('DELETE /deleteUsuario'));
}

export function enviarJson(ruta, cuerpo) {
  return http.post(`${BASE}${ruta}`, JSON.stringify(cuerpo), json(`POST ${ruta}`, { redirects: 0 }));
}
