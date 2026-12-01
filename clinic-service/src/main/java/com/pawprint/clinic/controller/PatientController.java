package com.pawprint.clinic.controller;

import com.pawprint.clinic.dto.PatientRequest;
import com.pawprint.clinic.model.Patient;
import com.pawprint.clinic.service.PatientService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/patients")
@RequiredArgsConstructor
public class PatientController {

    private final PatientService service;

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public Patient create(@Valid @RequestBody PatientRequest request) {
        return service.create(request);
    }

    @GetMapping
    public List<Patient> findAll() {
        return service.findAll();
    }

    @GetMapping("/{id}")
    public Patient findById(@PathVariable Long id) {
        return service.findById(id);
    }

    @PutMapping("/{id}/recover")
    public Patient recover(@PathVariable Long id) {
        return service.recover(id);
    }
}
