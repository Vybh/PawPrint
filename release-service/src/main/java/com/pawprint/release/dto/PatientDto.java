package com.pawprint.release.dto;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;

/** Release's own view of a patient returned by the Clinic service. */
@JsonIgnoreProperties(ignoreUnknown = true)
public record PatientDto(Long id, Long incidentId, String species, String treatment, String status) {
}
