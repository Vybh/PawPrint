package com.pawprint.rescue.event;

import java.time.LocalDate;

/** Mirrors release-service's event: published when a release closes the originating incident. */
public record IncidentClosedEvent(Long incidentId, Long releaseId, LocalDate releaseDate) {
}
