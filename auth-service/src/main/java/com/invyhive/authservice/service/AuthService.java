package com.invyhive.authservice.service;

import com.invyhive.authservice.entity.Role;
import com.invyhive.authservice.entity.User;
import com.invyhive.authservice.repository.RoleRepository;
import com.invyhive.authservice.repository.UserRepository;
import com.invyhive.authservice.security.JwtUtil;
import com.invyhive.common.dto.AuthRequest;
import com.invyhive.common.dto.AuthResponse;
import com.invyhive.common.dto.RegisterRequest;
import lombok.RequiredArgsConstructor;
import org.springframework.security.authentication.AuthenticationManager;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.Authentication;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
public class AuthService {

    private final UserRepository userRepository;
    private final RoleRepository roleRepository;
    private final PasswordEncoder passwordEncoder;
    private final JwtUtil jwtUtil;
    private final AuthenticationManager authenticationManager;

    @Transactional
    public AuthResponse register(RegisterRequest request) {
        if (userRepository.existsByUsername(request.getUsername())) {
            throw new RuntimeException("Username already exists");
        }
        if (userRepository.existsByEmail(request.getEmail())) {
            throw new RuntimeException("Email already exists");
        }

        // Get roles or assign default
        Set<Role> roles = new HashSet<>();
        if (request.getRoles() != null && !request.getRoles().isEmpty()) {
            for (String roleName : request.getRoles()) {
                Role role = roleRepository.findByRoleName(roleName)
                        .orElseThrow(() -> new RuntimeException("Role not found: " + roleName));
                roles.add(role);
            }
        } else {
            // Assign default role
            Role defaultRole = roleRepository.findByRoleName("INVENTORY_CLERK")
                    .orElseThrow(() -> new RuntimeException("Default role not found"));
            roles.add(defaultRole);
        }

        User user = User.builder()
                .username(request.getUsername())
                .email(request.getEmail())
                .password(passwordEncoder.encode(request.getPassword()))
                .fullName(request.getFullName())
                .phoneNumber(request.getPhoneNumber())
                .organizationId(request.getOrganizationId())
                .defaultLocationId(request.getDefaultLocationId())
                .roles(roles)
                .enabled(true)
                .isLocked(false)
                .emailVerified(false)
                .failedLoginAttempts(0)
                .build();

        userRepository.save(user);

        String token = jwtUtil.generateToken(user);
        
        return new AuthResponse(
                token,
                user.getId(),
                user.getUsername(),
                user.getEmail(),
                user.getFullName(),
                user.getOrganizationId(),
                user.getDefaultLocationId(),
                user.getRoles().stream().map(Role::getRoleName).collect(Collectors.toList()),
                user.getRoles().stream()
                        .flatMap(role -> role.getPermissions().stream())
                        .map(permission -> permission.getPermissionName())
                        .distinct()
                        .collect(Collectors.toList())
        );
    }

    @Transactional
    public AuthResponse login(AuthRequest request) {
        try {
            Authentication authentication = authenticationManager.authenticate(
                    new UsernamePasswordAuthenticationToken(request.getUsername(), request.getPassword())
            );

            User user = userRepository.findByUsername(request.getUsername())
                    .orElseThrow(() -> new RuntimeException("User not found"));

            // Check if account is locked
            if (user.getIsLocked()) {
                throw new RuntimeException("Account is locked. Please contact administrator.");
            }

            // Update last login and reset failed attempts
            user.setLastLoginAt(LocalDateTime.now());
            user.setFailedLoginAttempts(0);
            userRepository.save(user);

            String token = jwtUtil.generateToken(user);
            
            return new AuthResponse(
                    token,
                    user.getId(),
                    user.getUsername(),
                    user.getEmail(),
                    user.getFullName(),
                    user.getOrganizationId(),
                    user.getDefaultLocationId(),
                    user.getRoles().stream().map(Role::getRoleName).collect(Collectors.toList()),
                    user.getRoles().stream()
                            .flatMap(role -> role.getPermissions().stream())
                            .map(permission -> permission.getPermissionName())
                            .distinct()
                            .collect(Collectors.toList())
            );
        } catch (Exception e) {
            // Increment failed login attempts
            userRepository.findByUsername(request.getUsername()).ifPresent(user -> {
                user.setFailedLoginAttempts(user.getFailedLoginAttempts() + 1);
                
                // Lock account after 5 failed attempts
                if (user.getFailedLoginAttempts() >= 5) {
                    user.setIsLocked(true);
                    user.setLockedAt(LocalDateTime.now());
                }
                
                userRepository.save(user);
            });
            
            throw new RuntimeException("Invalid username or password");
        }
    }

    public Boolean validateToken(String token) {
        return jwtUtil.validateToken(token);
    }
}

