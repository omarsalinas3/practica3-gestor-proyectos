package com.mx.cbtis.gestor.config;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockFilterChain;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;

/** Pruebas del filtro que protege /actuator/prometheus con un token Bearer. */
class MetricsTokenFilterTest {

	private MockHttpServletRequest peticion(String ruta, String autorizacion) {
		MockHttpServletRequest req = new MockHttpServletRequest("GET", ruta);
		req.setRequestURI(ruta);
		if (autorizacion != null) {
			req.addHeader("Authorization", autorizacion);
		}
		return req;
	}

	@Test
	@DisplayName("OBS-01 Sin token configurado el endpoint de metricas queda abierto (desarrollo local)")
	void sinTokenConfiguradoNoFiltra() throws Exception {
		MetricsTokenFilter filtro = new MetricsTokenFilter("");
		MockFilterChain cadena = new MockFilterChain();
		MockHttpServletResponse resp = new MockHttpServletResponse();

		filtro.doFilter(peticion("/actuator/prometheus", null), resp, cadena);

		assertNotNull(cadena.getRequest());
		assertEquals(200, resp.getStatus());
	}

	@Test
	@DisplayName("OBS-02 Con token configurado, una peticion sin cabecera recibe 401")
	void sinCabeceraRecibe401() throws Exception {
		MetricsTokenFilter filtro = new MetricsTokenFilter("secreto-de-prueba");
		MockFilterChain cadena = new MockFilterChain();
		MockHttpServletResponse resp = new MockHttpServletResponse();

		filtro.doFilter(peticion("/actuator/prometheus", null), resp, cadena);

		assertNull(cadena.getRequest());
		assertEquals(401, resp.getStatus());
	}

	@Test
	@DisplayName("OBS-03 Con token configurado, un token incorrecto recibe 401")
	void tokenIncorrectoRecibe401() throws Exception {
		MetricsTokenFilter filtro = new MetricsTokenFilter("secreto-de-prueba");
		MockFilterChain cadena = new MockFilterChain();
		MockHttpServletResponse resp = new MockHttpServletResponse();

		filtro.doFilter(peticion("/actuator/prometheus", "Bearer otro-valor"), resp, cadena);

		assertNull(cadena.getRequest());
		assertEquals(401, resp.getStatus());
	}

	@Test
	@DisplayName("OBS-04 Con el token correcto se permite el acceso a las metricas")
	void tokenCorrectoPermiteElAcceso() throws Exception {
		MetricsTokenFilter filtro = new MetricsTokenFilter("secreto-de-prueba");
		MockFilterChain cadena = new MockFilterChain();
		MockHttpServletResponse resp = new MockHttpServletResponse();

		filtro.doFilter(peticion("/actuator/prometheus", "Bearer secreto-de-prueba"), resp, cadena);

		assertNotNull(cadena.getRequest());
		assertEquals(200, resp.getStatus());
	}

	@Test
	@DisplayName("OBS-05 Las demas rutas de la API no se filtran aunque haya token")
	void otrasRutasNoSeFiltran() throws Exception {
		MetricsTokenFilter filtro = new MetricsTokenFilter("secreto-de-prueba");
		MockFilterChain cadena = new MockFilterChain();
		MockHttpServletResponse resp = new MockHttpServletResponse();

		filtro.doFilter(peticion("/buscarProyectos", null), resp, cadena);

		assertNotNull(cadena.getRequest());
		assertEquals(200, resp.getStatus());
	}
}
