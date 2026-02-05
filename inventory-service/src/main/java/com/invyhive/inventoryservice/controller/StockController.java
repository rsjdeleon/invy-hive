package com.invyhive.inventoryservice.controller;

import com.invyhive.common.dto.StockLevelResponse;
import com.invyhive.common.dto.StockMovementRequest;
import com.invyhive.inventoryservice.entity.StockLevel;
import com.invyhive.inventoryservice.entity.StockMovement;
import com.invyhive.inventoryservice.service.StockService;
import jakarta.servlet.http.HttpServletRequest;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.stream.Collectors;

@RestController
@RequestMapping("/api/inventory/stock")
@RequiredArgsConstructor
public class StockController {

    private final StockService stockService;

    @GetMapping("/location/{locationId}")
    public ResponseEntity<List<StockLevelResponse>> getStockByLocation(
            @PathVariable Long locationId,
            HttpServletRequest request) {
        
        Long organizationId = getOrganizationId(request);
        List<StockLevel> stockLevels = stockService.getStockByLocation(organizationId, locationId);
        List<StockLevelResponse> response = stockLevels.stream()
            .map(this::toResponse)
            .collect(Collectors.toList());
        return ResponseEntity.ok(response);
    }

    @GetMapping("/product/{productId}")
    public ResponseEntity<List<StockLevelResponse>> getStockByProduct(
            @PathVariable Long productId,
            HttpServletRequest request) {
        
        Long organizationId = getOrganizationId(request);
        List<StockLevel> stockLevels = stockService.getStockByProduct(organizationId, productId);
        List<StockLevelResponse> response = stockLevels.stream()
            .map(this::toResponse)
            .collect(Collectors.toList());
        return ResponseEntity.ok(response);
    }

    @GetMapping("/low-stock")
    public ResponseEntity<List<StockLevelResponse>> getLowStockItems(HttpServletRequest request) {
        Long organizationId = getOrganizationId(request);
        List<StockLevel> stockLevels = stockService.getLowStockItems(organizationId);
        List<StockLevelResponse> response = stockLevels.stream()
            .map(this::toResponse)
            .collect(Collectors.toList());
        return ResponseEntity.ok(response);
    }

    @PostMapping("/in")
    public ResponseEntity<String> recordStockIn(
            @RequestBody StockMovementRequest movementRequest,
            HttpServletRequest request) {
        
        Long organizationId = getOrganizationId(request);
        StockMovement movement = toEntity(movementRequest, organizationId);
        stockService.recordStockIn(movement);
        return ResponseEntity.status(HttpStatus.CREATED).body("Stock IN recorded successfully");
    }

    @PostMapping("/out")
    public ResponseEntity<String> recordStockOut(
            @RequestBody StockMovementRequest movementRequest,
            HttpServletRequest request) {
        
        Long organizationId = getOrganizationId(request);
        StockMovement movement = toEntity(movementRequest, organizationId);
        stockService.recordStockOut(movement);
        return ResponseEntity.status(HttpStatus.CREATED).body("Stock OUT recorded successfully");
    }

    @PostMapping("/adjust")
    public ResponseEntity<String> adjustStock(
            @RequestParam Long locationId,
            @RequestParam Long productId,
            @RequestParam(required = false) Long variantId,
            @RequestParam(required = false) String batchNumber,
            @RequestParam java.math.BigDecimal newQuantity,
            @RequestParam String reason,
            HttpServletRequest request) {
        
        Long organizationId = getOrganizationId(request);
        stockService.adjustStock(organizationId, locationId, productId, variantId, batchNumber, newQuantity, reason);
        return ResponseEntity.ok("Stock adjusted successfully");
    }

    private Long getOrganizationId(HttpServletRequest request) {
        String orgHeader = request.getHeader("organizationId");
        if (orgHeader == null || orgHeader.isEmpty()) {
            throw new RuntimeException("Organization ID not found in request");
        }
        return Long.parseLong(orgHeader);
    }

    private StockMovement toEntity(StockMovementRequest request, Long organizationId) {
        StockMovement movement = new StockMovement();
        movement.setOrganizationId(organizationId);
        movement.setLocationId(request.getLocationId());
        movement.setProductId(request.getProductId());
        movement.setVariantId(request.getVariantId());
        movement.setQuantity(request.getQuantity());
        movement.setUnitCost(request.getUnitCost());
        movement.setBatchNumber(request.getBatchNumber());
        movement.setSerialNumber(request.getSerialNumber());
        movement.setReferenceType(request.getReferenceType());
        movement.setReferenceId(request.getReferenceId());
        movement.setReferenceNumber(request.getReferenceNumber());
        movement.setFromLocationId(request.getFromLocationId());
        movement.setToLocationId(request.getToLocationId());
        movement.setNotes(request.getNotes());
        
        if (request.getUnitCost() != null && request.getQuantity() != null) {
            movement.setTotalCost(request.getUnitCost().multiply(request.getQuantity()));
        }
        
        return movement;
    }

    private StockLevelResponse toResponse(StockLevel stockLevel) {
        StockLevelResponse response = new StockLevelResponse();
        response.setStockLevelId(stockLevel.getStockLevelId());
        response.setOrganizationId(stockLevel.getOrganizationId());
        response.setLocationId(stockLevel.getLocationId());
        response.setProductId(stockLevel.getProductId());
        response.setVariantId(stockLevel.getVariantId());
        response.setQuantityOnHand(stockLevel.getQuantityOnHand());
        response.setQuantityReserved(stockLevel.getQuantityReserved());
        response.setQuantityAvailable(stockLevel.getQuantityAvailable());
        response.setQuantityInTransit(stockLevel.getQuantityInTransit());
        response.setBatchNumber(stockLevel.getBatchNumber());
        response.setSerialNumber(stockLevel.getSerialNumber());
        response.setExpiryDate(stockLevel.getExpiryDate());
        response.setZone(stockLevel.getZone());
        response.setAisle(stockLevel.getAisle());
        response.setRack(stockLevel.getRack());
        response.setBin(stockLevel.getBin());
        response.setMinStockLevel(stockLevel.getMinStockLevel());
        response.setMaxStockLevel(stockLevel.getMaxStockLevel());
        response.setLastCountedAt(stockLevel.getLastCountedAt());
        response.setLastMovementAt(stockLevel.getLastMovementAt());
        return response;
    }
}
