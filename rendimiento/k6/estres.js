// ESCENARIO DE ESTRES: aumenta los usuarios por escalones para encontrar el punto de degradacion.
// Con limites para no danar el entorno: se aborta solo si los errores superan el 25 %.
// Parametro MAX_VUS (30). Ejecutar unicamente contra entornos propios.
import { check, group, sleep } from 'k6';
import { pagina, consultarProyectos } from './comun.js';

const MAX = Number(__ENV.MAX_VUS || 30);
const escalon = (f) => Math.max(1, Math.round(MAX * f));

export const options = {
  scenarios: {
    estres: {
      executor: 'ramping-vus', startVUs: 0, gracefulRampDown: '15s',
      stages: [
        { duration: '30s', target: escalon(0.25) }, { duration: '45s', target: escalon(0.25) },
        { duration: '30s', target: escalon(0.5) }, { duration: '45s', target: escalon(0.5) },
        { duration: '30s', target: MAX }, { duration: '60s', target: MAX },
        { duration: '30s', target: 0 },
      ],
    },
  },
  thresholds: {
    http_req_failed: [{ threshold: 'rate<0.25', abortOnFail: true, delayAbortEval: '30s' }],
    http_req_duration: ['p(95)<5000'],
  },
  summaryTrendStats: ['avg', 'min', 'med', 'max', 'p(90)', 'p(95)', 'p(99)'],
};

export default function () {
  group('navegacion y consulta', () => {
    check(pagina('/login'), { 'login 200': (r) => r.status === 200 });
    check(consultarProyectos(), { 'consulta 200': (r) => r.status === 200 });
  });
  sleep(0.5);
}
