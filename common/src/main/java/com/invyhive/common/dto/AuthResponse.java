package com.invyhive.common.dto;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.util.List;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class AuthResponse {
    private String token;
    private String type = "Bearer";
    private Long userId;
    private String username;
    private String email;
    private String fullName;
    private Long organizationId;
    private Long defaultLocationId;
    private List<String> roles;
    private List<String> permissions;
    
    public AuthResponse(String token, Long userId, String username, String email, String fullName, 
                       Long organizationId, Long defaultLocationId, List<String> roles, List<String> permissions) {
        this.token = token;
        this.type = "Bearer";
        this.userId = userId;
        this.username = username;
        this.email = email;
        this.fullName = fullName;
        this.organizationId = organizationId;
        this.defaultLocationId = defaultLocationId;
        this.roles = roles;
        this.permissions = permissions;
    }
}

