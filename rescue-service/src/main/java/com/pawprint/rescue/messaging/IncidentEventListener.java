package com.pawprint.rescue.messaging;

import com.pawprint.rescue.config.RabbitMQConfig;
import com.pawprint.rescue.event.IncidentClosedEvent;
import com.pawprint.rescue.exception.ResourceNotFoundException;
import com.pawprint.rescue.service.IncidentService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.stereotype.Component;

/** Consumes release-service's asynchronous event and closes the originating incident. */
@Component
@RequiredArgsConstructor
@Slf4j
public class IncidentEventListener {

    private final IncidentService incidentService;

    @RabbitListener(queues = RabbitMQConfig.INCIDENT_CLOSED_QUEUE)
    public void onIncidentClosed(IncidentClosedEvent event) {
        try {
            incidentService.close(event.incidentId());
            log.info("Closed incident {} from release {}", event.incidentId(), event.releaseId());
        } catch (ResourceNotFoundException e) {
            log.warn("Incident {} referenced by release {} does not exist - dropping event",
                    event.incidentId(), event.releaseId());
        }
    }
}
