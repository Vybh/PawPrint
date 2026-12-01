package com.pawprint.gateway.config;

import org.springframework.boot.context.properties.ConfigurationProperties;

/** The single demo account the gateway's /auth/login endpoint accepts. */
@ConfigurationProperties(prefix = "pawprint.auth")
public record GatewayAuthProperties(String username, String password) {
}
