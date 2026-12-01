package com.pawprint.release.service;

import com.pawprint.release.dto.PatientDto;
import com.pawprint.release.exception.BadRequestException;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.springframework.web.client.HttpClientErrorException;
import org.springframework.web.client.RestTemplate;

@Component
@RequiredArgsConstructor
public class ClinicClient {

    private final RestTemplate restTemplate;

    @Value("${clinic.service.base-url}")
    private String clinicBaseUrl;

    public PatientDto getPatient(Long patientId) {
        try {
            return restTemplate.getForObject(clinicBaseUrl + "/patients/{id}", PatientDto.class, patientId);
        } catch (HttpClientErrorException.NotFound ex) {
            throw new BadRequestException("Patient not found");
        }
    }
}
