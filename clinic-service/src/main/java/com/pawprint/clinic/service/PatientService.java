package com.pawprint.clinic.service;

import com.pawprint.clinic.dto.PatientRequest;
import com.pawprint.clinic.exception.ResourceNotFoundException;
import com.pawprint.clinic.model.Patient;
import com.pawprint.clinic.model.PatientStatus;
import com.pawprint.clinic.repository.PatientRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;

@Service
@RequiredArgsConstructor
public class PatientService {

    private final PatientRepository repository;
    private final RescueClient rescueClient;

    public Patient create(PatientRequest request) {
        rescueClient.getIncident(request.incidentId()); // throws if the incident doesn't exist

        Patient patient = new Patient();
        patient.setIncidentId(request.incidentId());
        patient.setSpecies(request.species());
        patient.setTreatment(request.treatment());
        patient.setStatus(PatientStatus.UNDER_TREATMENT);
        return repository.save(patient);
    }

    public List<Patient> findAll() {
        return repository.findAll();
    }

    public Patient findById(Long id) {
        return repository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("Patient " + id + " not found"));
    }

    @Transactional
    public Patient recover(Long id) {
        Patient patient = findById(id);
        patient.setStatus(PatientStatus.RECOVERED);
        return repository.save(patient);
    }
}
