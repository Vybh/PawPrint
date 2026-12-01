package com.pawprint.gateway.controller;

import com.pawprint.gateway.config.GatewayAuthProperties;
import com.pawprint.gateway.dto.LoginRequest;
import com.pawprint.gateway.dto.LoginResponse;
import com.pawprint.gateway.security.JwtService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;
import reactor.core.publisher.Mono;

/** Issues the JWT that every other route behind this gateway requires. */
@RestController
@RequiredArgsConstructor
public class AuthController {

    private final GatewayAuthProperties authProperties;
    private final JwtService jwtService;

    @PostMapping("/auth/login")
    public Mono<LoginResponse> login(@Valid @RequestBody LoginRequest request) {
        if (!authProperties.username().equals(request.username())
                || !authProperties.password().equals(request.password())) {
            return Mono.error(new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Invalid credentials"));
        }
        return Mono.just(LoginResponse.bearer(jwtService.generateToken(request.username())));
    }
}
