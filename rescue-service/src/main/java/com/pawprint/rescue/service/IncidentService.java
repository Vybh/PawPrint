package com.pawprint.rescue.service;

import com.pawprint.rescue.dto.IncidentRequest;
import com.pawprint.rescue.exception.ResourceNotFoundException;
import com.pawprint.rescue.model.Incident;
import com.pawprint.rescue.model.IncidentStatus;
import com.pawprint.rescue.repository.IncidentRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;

@Service
@RequiredArgsConstructor
public class IncidentService {

    private final IncidentRepository repository;

    public Incident create(IncidentRequest request) {
        Incident incident = new Incident();
        incident.setSpecies(request.species());
        incident.setLocation(request.location());
        incident.setStatus(IncidentStatus.REPORTED);
        return repository.save(incident);
    }

    public List<Incident> findAll() {
        return repository.findAll();
    }

    public Incident findById(Long id) {
        return repository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("Incident " + id + " not found"));
    }

    @Transactional
    public Incident close(Long id) {
        Incident incident = findById(id);
        incident.setStatus(IncidentStatus.CLOSED);
        return repository.save(incident);
    }
}
