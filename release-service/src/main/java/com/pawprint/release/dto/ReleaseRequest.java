package com.pawprint.release.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;

public record ReleaseRequest(
        @NotNull(message = "patientId is required") Long patientId,
        @NotBlank(message = "site is required") String site) {
}
