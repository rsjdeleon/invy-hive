package com.invyhive.gateway.filter;

import com.invyhive.gateway.security.JwtUtil;
import org.springframework.http.HttpHeaders;
import org.springframework.cloud.gateway.filter.GatewayFilter;
import org.springframework.cloud.gateway.filter.factory.AbstractGatewayFilterFactory;
import org.springframework.http.HttpStatus;
import org.springframework.http.server.reactive.ServerHttpRequest;
import org.springframework.http.server.reactive.ServerHttpResponse;
import org.springframework.stereotype.Component;
import org.springframework.web.server.ServerWebExchange;
import reactor.core.publisher.Mono;

import java.util.List;
import java.util.Objects;

@Component
public class AuthenticationFilter extends AbstractGatewayFilterFactory<AuthenticationFilter.Config> {

    private final JwtUtil jwtUtil;

    public AuthenticationFilter(JwtUtil jwtUtil) {
        super(Config.class);
        this.jwtUtil = jwtUtil;
    }

    @Override
    public GatewayFilter apply(Config config) {
        return (exchange, chain) -> {
            ServerHttpRequest request = exchange.getRequest();

            if (isAuthMissing(request)) {
                return onError(exchange, HttpStatus.UNAUTHORIZED);
            }

            final String token = getAuthHeader(request);

            if (token != null && jwtUtil.validateToken(token)) {
                populateRequestWithHeaders(exchange, token);
            } else {
                return onError(exchange, HttpStatus.UNAUTHORIZED);
            }

            return chain.filter(exchange);
        };
    }

    private Mono<Void> onError(ServerWebExchange exchange, HttpStatus httpStatus) {
        ServerHttpResponse response = exchange.getResponse();
        response.setStatusCode(httpStatus);
        return response.setComplete();
    }

    private String getAuthHeader(ServerHttpRequest request) {
        List<String> authHeaders = request.getHeaders().getOrEmpty(HttpHeaders.AUTHORIZATION);
        if (authHeaders.isEmpty()) {
            return null;
        }
        String authHeader = authHeaders.get(0);
        if (authHeader != null && authHeader.startsWith("Bearer ")) {
            return authHeader.substring(7);
        }
        return null;
    }

    private boolean isAuthMissing(ServerHttpRequest request) {
        List<String> authHeaders = request.getHeaders().getOrEmpty(HttpHeaders.AUTHORIZATION);
        return authHeaders.isEmpty() || authHeaders.get(0) == null;
    }

    private void populateRequestWithHeaders(ServerWebExchange exchange, String token) {
        String username = jwtUtil.extractUsername(token);
        String userId = jwtUtil.extractUserId(token);
        String organizationId = jwtUtil.extractOrganizationId(token);
        List<String> roles = jwtUtil.extractRoles(token);
        List<String> permissions = jwtUtil.extractPermissions(token);

        exchange.getRequest().mutate()
                .header("username", Objects.toString(username, ""))
                .header("userId", Objects.toString(userId, ""))
                .header("organizationId", Objects.toString(organizationId, ""))
                .header("roles", roles == null ? "" : String.join(",", roles))
                .header("permissions", permissions == null ? "" : String.join(",", permissions))
                .build();
    }

    public static class Config {
        // Configuration properties if needed
    }
}
