package com.pawprint.release.service;

import com.pawprint.release.dto.PatientDto;
import com.pawprint.release.dto.ReleaseRequest;
import com.pawprint.release.event.IncidentClosedEvent;
import com.pawprint.release.exception.BadRequestException;
import com.pawprint.release.exception.ResourceNotFoundException;
import com.pawprint.release.model.Release;
import com.pawprint.release.repository.ReleaseRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.util.List;

@Service
@RequiredArgsConstructor
public class ReleaseService {

    private static final String RECOVERED = "RECOVERED";

    private final ReleaseRepository repository;
    private final ClinicClient clinicClient;
    private final IncidentEventPublisher incidentEventPublisher;

    /**
     * Saves the release, synchronously confirming the patient is recovered via clinic-service,
     * then publishes an asynchronous event so rescue-service closes the originating incident
     * on its own time - release creation does not depend on rescue-service being reachable.
     */
    @Transactional
    public Release create(ReleaseRequest request) {
        PatientDto patient = clinicClient.getPatient(request.patientId());
        if (!RECOVERED.equals(patient.status())) {
            throw new BadRequestException("Patient " + patient.id() + " is not recovered yet (status: "
                    + patient.status() + ")");
        }

        Release release = new Release();
        release.setPatientId(request.patientId());
        release.setSite(request.site());
        release.setReleaseDate(LocalDate.now());
        Release saved = repository.save(release);

        incidentEventPublisher.publishIncidentClosed(
                new IncidentClosedEvent(patient.incidentId(), saved.getId(), saved.getReleaseDate()));
        return saved;
    }

    public List<Release> findAll() {
        return repository.findAll();
    }

    public Release findById(Long id) {
        return repository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("Release " + id + " not found"));
    }
}
