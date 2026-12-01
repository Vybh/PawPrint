package com.pawprint.release.config;

import org.springframework.amqp.core.Queue;
import org.springframework.amqp.support.converter.Jackson2JsonMessageConverter;
import org.springframework.amqp.support.converter.MessageConverter;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
public class RabbitMQConfig {

    /** Durable queue consumed by rescue-service to close incidents asynchronously. */
    public static final String INCIDENT_CLOSED_QUEUE = "pawprint.incident.closed.queue";

    @Bean
    public Queue incidentClosedQueue() {
        return new Queue(INCIDENT_CLOSED_QUEUE, true);
    }

    @Bean
    public MessageConverter messageConverter() {
        return new Jackson2JsonMessageConverter();
    }
}
