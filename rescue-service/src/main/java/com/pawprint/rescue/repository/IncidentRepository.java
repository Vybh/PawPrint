package com.pawprint.rescue.repository;

import com.pawprint.rescue.model.Incident;
import org.springframework.data.jpa.repository.JpaRepository;

public interface IncidentRepository extends JpaRepository<Incident, Long> {
}
