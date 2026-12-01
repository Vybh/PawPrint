package com.pawprint.rescue.dto;

import jakarta.validation.constraints.NotBlank;

public record IncidentRequest(
        @NotBlank(message = "species is required") String species,
        @NotBlank(message = "location is required") String location) {
}
