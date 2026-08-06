package com.travelalbum.security;

import com.travelalbum.config.AppProperties;
import io.jsonwebtoken.Claims;
import io.jsonwebtoken.JwtException;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.security.Keys;
import org.springframework.stereotype.Service;

import javax.crypto.SecretKey;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.Date;
import java.util.UUID;

@Service
public class JwtService {

    private final SecretKey key;
    private final int accessTtlSeconds;

    public JwtService(AppProperties props) {
        byte[] secretBytes = props.jwt().secret().getBytes(StandardCharsets.UTF_8);
        if (secretBytes.length < 32) {
            byte[] padded = new byte[32];
            System.arraycopy(secretBytes, 0, padded, 0, Math.min(secretBytes.length, 32));
            secretBytes = padded;
        }
        this.key = Keys.hmacShaKeyFor(secretBytes);
        this.accessTtlSeconds = props.jwt().accessTtlSeconds();
    }

    public String createAccessToken(UUID userId) {
        return createAccessToken(userId, "USER");
    }

    public String createAccessToken(UUID userId, String role) {
        Instant now = Instant.now();
        String normalized = (role == null || role.isBlank()) ? "USER" : role.trim().toUpperCase();
        return Jwts.builder()
                .subject(userId.toString())
                .claim("type", "access")
                .claim("role", normalized)
                .issuedAt(Date.from(now))
                .expiration(Date.from(now.plusSeconds(accessTtlSeconds)))
                .signWith(key)
                .compact();
    }

    public UUID parseUserId(String token) {
        return UUID.fromString(parseClaims(token).getSubject());
    }

    public String parseRole(String token) {
        String role = parseClaims(token).get("role", String.class);
        return role == null || role.isBlank() ? "USER" : role.trim().toUpperCase();
    }

    private Claims parseClaims(String token) {
        try {
            Claims claims = Jwts.parser()
                    .verifyWith(key)
                    .build()
                    .parseSignedClaims(token)
                    .getPayload();
            if (!"access".equals(claims.get("type", String.class))) {
                throw new JwtException("invalid token type");
            }
            return claims;
        } catch (JwtException | IllegalArgumentException e) {
            throw new JwtException("invalid token", e);
        }
    }

    public int accessTtlSeconds() {
        return accessTtlSeconds;
    }
}
