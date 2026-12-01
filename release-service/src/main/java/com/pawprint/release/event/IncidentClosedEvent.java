package com.pawprint.release.event;

import java.time.LocalDate;

/** Published asynchronously when a release closes the originating rescue incident. */
public record IncidentClosedEvent(Long incidentId, Long releaseId, LocalDate releaseDate) {
}
