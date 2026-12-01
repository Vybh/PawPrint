package com.pawprint.release.service;

import com.pawprint.release.config.RabbitMQConfig;
import com.pawprint.release.event.IncidentClosedEvent;
import lombok.RequiredArgsConstructor;
import org.springframework.amqp.rabbit.core.RabbitTemplate;
import org.springframework.stereotype.Component;

/** Publishes the asynchronous "incident closed" event consumed by rescue-service. */
@Component
@RequiredArgsConstructor
public class IncidentEventPublisher {

    private final RabbitTemplate rabbitTemplate;

    public void publishIncidentClosed(IncidentClosedEvent event) {
        rabbitTemplate.convertAndSend(RabbitMQConfig.INCIDENT_CLOSED_QUEUE, event);
    }
}
