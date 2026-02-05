package com.invyhive.gateway.config;

import com.invyhive.gateway.filter.AuthenticationFilter;
import com.invyhive.gateway.filter.AuthorizationFilter;
import org.springframework.cloud.gateway.route.RouteLocator;
import org.springframework.cloud.gateway.route.builder.RouteLocatorBuilder;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

import java.util.List;

@Configuration
public class GatewayConfig {

    private final AuthenticationFilter authenticationFilter;
    private final AuthorizationFilter authorizationFilter;

    public GatewayConfig(AuthenticationFilter authenticationFilter, AuthorizationFilter authorizationFilter) {
        this.authenticationFilter = authenticationFilter;
        this.authorizationFilter = authorizationFilter;
    }

    @Bean
    public RouteLocator routes(RouteLocatorBuilder builder) {
        return builder.routes()
                .route("auth-service", r -> r.path("/api/auth/**")
                        .uri("${auth.service.url}"))
                
                // User Service Routes
                .route("user-service-read", r -> r.path("/api/users/**").and().method("GET")
                        .filters(f -> f.filter(authenticationFilter.apply(new AuthenticationFilter.Config()))
                                .filter(authorizationFilter.apply(permissionConfig("USER_READ"))))
                        .uri("${user.service.url}"))
                .route("user-service-write", r -> r.path("/api/users/**")
                        .and()
                        .method("POST", "PUT", "PATCH", "DELETE")
                        .filters(f -> f.filter(authenticationFilter.apply(new AuthenticationFilter.Config()))
                                .filter(authorizationFilter.apply(permissionConfig("USER_WRITE"))))
                        .uri("${user.service.url}"))
                
                // Inventory Service Routes - Products
                .route("inventory-products-read", r -> r.path("/api/inventory/products/**").and().method("GET")
                        .filters(f -> f.filter(authenticationFilter.apply(new AuthenticationFilter.Config()))
                                .filter(authorizationFilter.apply(permissionConfig("INVENTORY_READ"))))
                        .uri("${inventory.service.url}"))
                .route("inventory-products-write", r -> r.path("/api/inventory/products/**")
                        .and()
                        .method("POST", "PUT", "PATCH", "DELETE")
                        .filters(f -> f.filter(authenticationFilter.apply(new AuthenticationFilter.Config()))
                                .filter(authorizationFilter.apply(permissionConfig("INVENTORY_WRITE"))))
                        .uri("${inventory.service.url}"))
                
                // Inventory Service Routes - Categories
                .route("inventory-categories-read", r -> r.path("/api/inventory/categories/**").and().method("GET")
                        .filters(f -> f.filter(authenticationFilter.apply(new AuthenticationFilter.Config()))
                                .filter(authorizationFilter.apply(permissionConfig("INVENTORY_READ"))))
                        .uri("${inventory.service.url}"))
                .route("inventory-categories-write", r -> r.path("/api/inventory/categories/**")
                        .and()
                        .method("POST", "PUT", "PATCH", "DELETE")
                        .filters(f -> f.filter(authenticationFilter.apply(new AuthenticationFilter.Config()))
                                .filter(authorizationFilter.apply(permissionConfig("INVENTORY_WRITE"))))
                        .uri("${inventory.service.url}"))
                
                // Inventory Service Routes - Stock
                .route("inventory-stock-read", r -> r.path("/api/inventory/stock/**").and().method("GET")
                        .filters(f -> f.filter(authenticationFilter.apply(new AuthenticationFilter.Config()))
                                .filter(authorizationFilter.apply(permissionConfig("STOCK_READ"))))
                        .uri("${inventory.service.url}"))
                .route("inventory-stock-write", r -> r.path("/api/inventory/stock/**")
                        .and()
                        .method("POST", "PUT", "PATCH", "DELETE")
                        .filters(f -> f.filter(authenticationFilter.apply(new AuthenticationFilter.Config()))
                                .filter(authorizationFilter.apply(permissionConfig("STOCK_WRITE"))))
                        .uri("${inventory.service.url}"))
                
                .build();
    }

        private AuthorizationFilter.Config permissionConfig(String permission) {
        AuthorizationFilter.Config config = new AuthorizationFilter.Config();
        config.setPermissions(List.of(permission));
        config.setRequireAll(true);
        return config;
        }
}
