package com.pawprint.release.controller;

import com.pawprint.release.dto.ReleaseRequest;
import com.pawprint.release.model.Release;
import com.pawprint.release.service.ReleaseService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/releases")
@RequiredArgsConstructor
public class ReleaseController {

    private final ReleaseService service;

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public Release create(@Valid @RequestBody ReleaseRequest request) {
        return service.create(request);
    }

    @GetMapping
    public List<Release> findAll() {
        return service.findAll();
    }

    @GetMapping("/{id}")
    public Release findById(@PathVariable Long id) {
        return service.findById(id);
    }
}
