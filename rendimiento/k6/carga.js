// ESCENARIO DE CARGA controlada: simula usuarios navegando, iniciando sesion y consultando proyectos,
// con una fraccion de escrituras (crear y borrar un proyecto). Solo contra entornos propios.
// Parametros: VUS (usuarios, 10), RAMPA (30s), DURACION (2m), P95_MS (2000)
import http from 'k6/http';
import { check, group, sleep } from 'k6';
import { datosUnicos, pagina, registrar, login, crearProyecto, consultarProyectos, lista,
  idDeProyecto, eliminarProyecto, eliminarUsuario } from './comun.js';

const VUS = Number(__ENV.VUS || 10);
const RAMPA = __ENV.RAMPA || '30s';
const DURACION = __ENV.DURACION || '2m';
const P95 = Number(__ENV.P95_MS || 2000);

export const options = {
  scenarios: {
    carga: {
      executor: 'ramping-vus', startVUs: 0, gracefulRampDown: '15s',
      stages: [{ duration: RAMPA, target: VUS }, { duration: DURACION, target: VUS }, { duration: RAMPA, target: 0 }],
    },
  },
  thresholds: {
    http_req_failed: ['rate<0.02'],                       // menos del 2 % de errores
    http_req_duration: [`p(95)<${P95}`],                  // latencia p95
    checks: ['rate>0.98'],
    'http_req_duration{name:POST /verificarLogin}': [`p(95)<${P95}`],
    'http_req_duration{name:POST /consultarProyectos}': [`p(95)<${P95}`],
  },
  summaryTrendStats: ['avg', 'min', 'med', 'max', 'p(90)', 'p(95)', 'p(99)'],
};

export function setup() {
  const d = datosUnicos();
  registrar(d);
  const r = login(d.email, d.clave);
  const proyectos = [1, 2, 3].map((n) => `${d.proyecto} base ${n}`);
  proyectos.forEach((p) => crearProyecto(p));
  return { d, idUsuario: r.json('id_usuario'), proyectos };
}

export default function (datos) {
  group('navegacion', () => {
    check(pagina('/'), { 'inicio 200': (r) => r.status === 200 });
    check(pagina('/login'), { 'login 200': (r) => r.status === 200 });
  });
  group('sesion y consulta', () => {
    check(login(datos.d.email, datos.d.clave), { 'sesion iniciada': (r) => r.status === 200 && r.json('id_usuario') === datos.idUsuario });
    check(consultarProyectos(), { 'proyectos listados': (r) => r.status === 200 && lista(r).length >= datos.proyectos.length });
  });
  if (Math.random() < 0.1) { // 10 % de las iteraciones escriben y limpian
    group('escritura', () => {
      const nombre = `Carga k6 ${__VU}-${__ITER}-${datos.d.id}`;
      check(crearProyecto(nombre), { 'proyecto creado': (r) => r.status === 302 });
      const id = idDeProyecto(nombre);
      if (id) check(eliminarProyecto(id), { 'proyecto borrado': (r) => r.status === 302 });
    });
  }
  sleep(1);
}

export function teardown(datos) {
  const todos = lista(consultarProyectos()).filter((p) => String(p.nombre).includes(datos.d.id));
  todos.forEach((p) => eliminarProyecto(p.id_proyecto));
  if (datos.idUsuario) eliminarUsuario(datos.idUsuario);
}
