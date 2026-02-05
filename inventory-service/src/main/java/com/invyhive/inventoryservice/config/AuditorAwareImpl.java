package com.invyhive.inventoryservice.config;

import jakarta.servlet.http.HttpServletRequest;
import org.springframework.data.domain.AuditorAware;
import org.springframework.stereotype.Component;
import org.springframework.web.context.request.RequestContextHolder;
import org.springframework.web.context.request.ServletRequestAttributes;

import java.util.Optional;

@Component("auditorProvider")
public class AuditorAwareImpl implements AuditorAware<Long> {

    @Override
    public Optional<Long> getCurrentAuditor() {
        try {
            ServletRequestAttributes attributes = (ServletRequestAttributes) RequestContextHolder.getRequestAttributes();
            if (attributes != null) {
                HttpServletRequest request = attributes.getRequest();
                String userIdHeader = request.getHeader("userId");
                if (userIdHeader != null && !userIdHeader.isEmpty()) {
                    return Optional.of(Long.parseLong(userIdHeader));
                }
            }
        } catch (Exception e) {
            // Log error but don't fail
        }
        return Optional.of(0L); // Default system user
    }
}
