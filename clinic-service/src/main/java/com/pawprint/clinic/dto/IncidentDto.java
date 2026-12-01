package com.pawprint.clinic.dto;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;

/** Clinic's own view of an incident returned by the Rescue service. */
@JsonIgnoreProperties(ignoreUnknown = true)
public record IncidentDto(Long id, String species, String location, String status) {
}
