package com.pawprint.clinic.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;

public record PatientRequest(
        @NotNull(message = "incidentId is required") Long incidentId,
        @NotBlank(message = "species is required") String species,
        @NotBlank(message = "treatment is required") String treatment) {
}
