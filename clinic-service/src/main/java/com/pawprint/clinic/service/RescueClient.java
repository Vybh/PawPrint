package com.pawprint.clinic.service;

import com.pawprint.clinic.dto.IncidentDto;
import com.pawprint.clinic.exception.BadRequestException;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.springframework.web.client.HttpClientErrorException;
import org.springframework.web.client.RestTemplate;

@Component
@RequiredArgsConstructor
public class RescueClient {

    private final RestTemplate restTemplate;

    @Value("${rescue.service.base-url}")
    private String rescueBaseUrl;

    /**
     * Fetches an incident from the Rescue service.
     * A 404 becomes a 400 "Incident not found"; connection failures bubble up as
     * ResourceAccessException and are mapped to 503 by the global handler.
     */
    public IncidentDto getIncident(Long incidentId) {
        try {
            return restTemplate.getForObject(rescueBaseUrl + "/incidents/{id}", IncidentDto.class, incidentId);
        } catch (HttpClientErrorException.NotFound ex) {
            throw new BadRequestException("Incident not found");
        }
    }
}
