package com.mx.cbtis;

import java.time.Duration;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.boot.web.client.RestTemplateBuilder;
import org.springframework.context.annotation.Bean;
import org.springframework.web.client.RestTemplate;

@SpringBootApplication
public class Ejercicio5ClienteApplication {

	public static void main(String[] args) {
		SpringApplication.run(Ejercicio5ClienteApplication.class, args);
	}


	/**
	 * Se crea con el RestTemplateBuilder de Spring para que Micrometer registre las llamadas al
	 * backend (http.client.requests) y se fijan tiempos maximos de espera: la lectura admite 60 s
	 * porque el backend gratuito en la nube puede tardar en despertar.
	 */
	@Bean
	public RestTemplate restTemplate(RestTemplateBuilder builder) {
		return builder.setConnectTimeout(Duration.ofSeconds(10)).setReadTimeout(Duration.ofSeconds(60)).build();
	}
}
