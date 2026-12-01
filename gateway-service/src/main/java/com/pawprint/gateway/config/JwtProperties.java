package com.pawprint.gateway.config;

import org.springframework.boot.context.properties.ConfigurationProperties;

@ConfigurationProperties(prefix = "pawprint.jwt")
public record JwtProperties(String secret, long expirationMs) {
}
