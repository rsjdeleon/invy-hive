package com.invyhive.gateway.filter;

import com.invyhive.gateway.security.JwtUtil;
import org.springframework.cloud.gateway.filter.GatewayFilter;
import org.springframework.cloud.gateway.filter.factory.AbstractGatewayFilterFactory;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.server.reactive.ServerHttpRequest;
import org.springframework.http.server.reactive.ServerHttpResponse;
import org.springframework.stereotype.Component;
import org.springframework.web.server.ServerWebExchange;
import reactor.core.publisher.Mono;

import java.util.Collections;
import java.util.List;

@Component
public class AuthorizationFilter extends AbstractGatewayFilterFactory<AuthorizationFilter.Config> {

    private final JwtUtil jwtUtil;

    public AuthorizationFilter(JwtUtil jwtUtil) {
        super(Config.class);
        this.jwtUtil = jwtUtil;
    }

    @Override
    public GatewayFilter apply(Config config) {
        return (exchange, chain) -> {
            ServerHttpRequest request = exchange.getRequest();

            String token = getAuthHeader(request);
            if (token == null || !jwtUtil.validateToken(token)) {
                return onError(exchange, HttpStatus.UNAUTHORIZED);
            }

            List<String> roles = jwtUtil.extractRoles(token);
            if (roles != null && roles.contains("SUPER_ADMIN")) {
                return chain.filter(exchange);
            }

            List<String> permissions = jwtUtil.extractPermissions(token);
            List<String> required = config.getPermissions();
            if (required == null || required.isEmpty()) {
                return chain.filter(exchange);
            }

            boolean authorized = isAuthorized(permissions, required, config.isRequireAll());
            if (!authorized) {
                return onError(exchange, HttpStatus.FORBIDDEN);
            }

            return chain.filter(exchange);
        };
    }

    private boolean isAuthorized(List<String> permissions, List<String> required, boolean requireAll) {
        List<String> safePermissions = permissions == null ? Collections.emptyList() : permissions;
        if (requireAll) {
            return safePermissions.containsAll(required);
        }
        for (String permission : required) {
            if (safePermissions.contains(permission)) {
                return true;
            }
        }
        return false;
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

    public static class Config {
        private List<String> permissions = Collections.emptyList();
        private boolean requireAll = false;

        public List<String> getPermissions() {
            return permissions;
        }

        public void setPermissions(List<String> permissions) {
            this.permissions = permissions;
        }

        public boolean isRequireAll() {
            return requireAll;
        }

        public void setRequireAll(boolean requireAll) {
            this.requireAll = requireAll;
        }
    }
}
