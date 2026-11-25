// ESCENARIO DE VALIDACIONES: comprueba que el sistema desplegado funciona de punta a punta.
// 1 usuario virtual, 1 iteracion. Si una sola validacion falla, k6 termina con error.
//   k6 run -e BASE_URL=https://... -e API_URL=https://... [-e METRICS_TOKEN=...] validaciones.js
import http from 'k6/http';
import { check, group } from 'k6';
import { BASE, API, TOKEN_METRICAS, datosUnicos, pagina, registrar, login, crearProyecto, consultarProyectos,
  lista, idDeProyecto, eliminarProyecto, eliminarUsuario, enviarJson } from './comun.js';

export const options = {
  scenarios: {
    validaciones: { executor: 'shared-iterations', vus: 1, iterations: 1, maxDuration: '5m' },
  },
  thresholds: {
    checks: ['rate==1.0'],          // todas las validaciones deben pasar
    http_req_failed: ['rate==0.0'], // sin respuestas de error inesperadas
  },
};

export default function () {
  const d = datosUnicos();
  let idUsuario = null;
  let idProyecto = null;
  let idTarea = null;

  group('V01 Disponibilidad de los servicios', () => {
    for (const [nombre, url] of [['frontend', BASE], ['backend', API]]) {
      const r = http.get(`${url}/actuator/health`, { tags: { name: `GET health ${nombre}` }, timeout: '90s' });
      check(r, {
        [`V01 ${nombre}: health responde 200`]: (x) => x.status === 200,
        [`V01 ${nombre}: estado UP`]: (x) => x.status === 200 && x.json('status') === 'UP',
      });
    }
  });

  group('V02 Paginas del frontend', () => {
    const esperadas = [['/', 'Men'], ['/login', 'Iniciar'], ['/register', 'Registr'], ['/inicio', 'Agregar'],
      ['/tutorial', '<title>Tutorial'], ['/manual', '<title>Tutorial']];
    for (const [ruta, texto] of esperadas) {
      check(pagina(ruta), {
        [`V02 ${ruta} responde 200`]: (r) => r.status === 200,
        [`V02 ${ruta} muestra su contenido`]: (r) => String(r.body).includes(texto),
      });
    }
  });

  group('V03 Registro y autenticacion', () => {
    check(registrar(d), {
      'V03 registro redirige al login': (r) => r.status === 302 && String(r.headers.Location).endsWith('/login'),
    });
    const ok = login(d.email, d.clave);
    check(ok, {
      'V03 login correcto responde 200': (r) => r.status === 200,
      'V03 login correcto devuelve el usuario': (r) => r.json('correo_electronico') === d.email && r.json('id_usuario') > 0,
    });
    idUsuario = ok.status === 200 ? ok.json('id_usuario') : null;
    check(login(d.email, 'contrasena-incorrecta'), {
      'V03 login con contrasena incorrecta es rechazado': (r) => r.status === 200 && r.json('nombre') === '000' && r.json('id_usuario') === null,
    });
  });

  group('V04 Proyectos', () => {
    check(crearProyecto(d.proyecto), {
      'V04 alta de proyecto redirige a inicio': (r) => r.status === 302 && String(r.headers.Location).endsWith('/inicio'),
    });
    const r = consultarProyectos();
    check(r, {
      'V04 la consulta devuelve el proyecto creado': (x) => lista(x).some((p) => p.nombre === d.proyecto && p.estado_proyecto === 'En proceso'),
    });
    idProyecto = idDeProyecto(d.proyecto);
    check(idProyecto, { 'V04 el proyecto tiene identificador': (v) => v > 0 });
  });

  group('V05 Tareas y comentarios (integracion con la base de datos)', () => {
    const tarea = `Tarea k6 ${d.id}`;
    check(enviarJson('/verificarTarea', { nombre: tarea, descripcion: 'k6', fecha_vencimiento: '2026-12-01',
      lista: 'Pendiente', estado: 'Pendiente', id_proyecto: idProyecto }), {
      'V05 alta de tarea responde 1': (r) => r.status === 200 && r.json() === 1,
    });
    const tareas = lista(enviarJson('/obtenerTareas', { id_proyecto: idProyecto }));
    const t = tareas.find((x) => x.nombre === tarea);
    idTarea = t ? t.id_tarea : null;
    check(idTarea, { 'V05 la tarea aparece en su proyecto': (v) => v > 0 });
    const texto = `Comentario k6 ${d.id}`;
    check(enviarJson('/saveComentario', { id_usuario: d.email, id_tarea: idTarea, texto_comentario: texto,
      fecha_hora: '2026-11-24 10:00:00' }), { 'V05 alta de comentario aceptada': (r) => r.status < 400 });
    const comentarios = lista(enviarJson('/obtenerComentarios', { id_tarea: idTarea }));
    check(comentarios, { 'V05 el comentario aparece en la tarea': (c) => c.some((x) => x.texto_comentario === texto) });

    // limpieza del comentario y la tarea creados
    const c = comentarios.find((x) => x.texto_comentario === texto);
    if (c) {
      check(http.del(`${API}/deleteComentario`, JSON.stringify({ id_comentario: c.id_comentario }),
        { headers: { 'Content-Type': 'application/json' }, tags: { name: 'DELETE /deleteComentario' } }),
      { 'V05 limpieza: comentario eliminado': (r) => r.status === 200 });
    }
    if (idTarea) {
      check(enviarJson('/eliminarTarea', { id_tarea: idTarea }), { 'V05 limpieza: tarea eliminada': (r) => r.status < 400 });
    }
  });

  group('V06 Seguridad y manejo de errores', () => {
    const invalido = http.post(`${BASE}/verificarLogin`, '{ esto no es json', {
      headers: { 'Content-Type': 'application/json' }, tags: { name: 'POST /verificarLogin invalido' },
      responseCallback: http.expectedStatuses(400),
    });
    check(invalido, { 'V06 una peticion mal formada recibe 400 y no 500': (r) => r.status === 400 });
    if (TOKEN_METRICAS) {
      for (const [nombre, url] of [['frontend', BASE], ['backend', API]]) {
        const sin = http.get(`${url}/actuator/prometheus`, { tags: { name: `GET metricas sin token ${nombre}` }, responseCallback: http.expectedStatuses(401) });
        const con = http.get(`${url}/actuator/prometheus`, { headers: { Authorization: `Bearer ${TOKEN_METRICAS}` }, tags: { name: `GET metricas ${nombre}` } });
        check(sin, { [`V06 ${nombre}: metricas sin token -> 401`]: (r) => r.status === 401 });
        check(con, { [`V06 ${nombre}: metricas con token -> 200`]: (r) => r.status === 200 && String(r.body).includes('jvm_memory_used_bytes') });
      }
    }
    check(http.get(`${API}/actuator/env`, { tags: { name: 'GET actuator env' }, responseCallback: http.expectedStatuses(404) }),
      { 'V06 actuator no expone configuracion (env -> 404)': (r) => r.status === 404 });
  });

  group('V07 Limpieza de los datos de prueba', () => {
    if (idProyecto) {
      check(eliminarProyecto(idProyecto), { 'V07 proyecto eliminado': (r) => r.status === 302 });
      check(consultarProyectos(), { 'V07 el proyecto ya no aparece': (r) => !lista(r).some((p) => p.nombre === d.proyecto) });
    }
    if (idUsuario) {
      check(eliminarUsuario(idUsuario), { 'V07 usuario eliminado': (r) => r.status === 200 && r.json() === 1 });
      check(login(d.email, d.clave), { 'V07 el usuario eliminado ya no puede entrar': (r) => r.json('nombre') === '000' });
    }
  });
}
