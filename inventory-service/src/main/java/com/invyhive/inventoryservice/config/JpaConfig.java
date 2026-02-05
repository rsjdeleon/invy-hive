package com.invyhive.inventoryservice.config;

import org.springframework.context.annotation.Configuration;
import org.springframework.data.domain.AuditingEntityListener;
import org.springframework.data.jpa.domain.support.AuditingEntityListener;
import org.springframework.data.jpa.repository.config.EnableJpaAuditing;

@Configuration
@EnableJpaAuditing(auditorAwareRef = "auditorProvider")
public class JpaConfig {
}
