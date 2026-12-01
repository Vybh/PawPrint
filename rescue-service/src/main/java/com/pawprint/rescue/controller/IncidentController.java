package com.pawprint.rescue.controller;

import com.pawprint.rescue.dto.IncidentRequest;
import com.pawprint.rescue.model.Incident;
import com.pawprint.rescue.service.IncidentService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/incidents")
@RequiredArgsConstructor
public class IncidentController {

    private final IncidentService service;

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public Incident create(@Valid @RequestBody IncidentRequest request) {
        return service.create(request);
    }

    @GetMapping
    public List<Incident> findAll() {
        return service.findAll();
    }

    @GetMapping("/{id}")
    public Incident findById(@PathVariable Long id) {
        return service.findById(id);
    }

    @PutMapping("/{id}/close")
    public Incident close(@PathVariable Long id) {
        return service.close(id);
    }
}
