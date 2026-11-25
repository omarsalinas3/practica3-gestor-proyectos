package com.mx.cbtis.config;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

/**
 * Protege el endpoint de metricas (/actuator/prometheus) con un token Bearer.
 * El token se recibe por la variable de entorno METRICS_TOKEN (nunca va en el repositorio).
 * Si no hay token configurado el endpoint queda abierto, pensado solo para desarrollo local.
 */
@Component
public class MetricsTokenFilter extends OncePerRequestFilter {

	static final String RUTA_METRICAS = "/actuator/prometheus";

	private final String token;

	public MetricsTokenFilter(@Value("${metrics.token:}") String token) {
		this.token = token;
	}

	@Override
	protected boolean shouldNotFilter(HttpServletRequest request) {
		return token.isEmpty() || !request.getRequestURI().startsWith(RUTA_METRICAS);
	}

	@Override
	protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response, FilterChain chain)
			throws ServletException, IOException {
		String esperado = "Bearer " + token;
		String recibido = request.getHeader("Authorization");
		boolean valido = recibido != null && MessageDigest.isEqual(
				esperado.getBytes(StandardCharsets.UTF_8), recibido.getBytes(StandardCharsets.UTF_8));
		if (valido) {
			chain.doFilter(request, response);
		} else {
			response.sendError(HttpServletResponse.SC_UNAUTHORIZED, "Token de metricas requerido");
		}
	}
}
