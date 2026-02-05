package com.invyhive.inventoryservice.service;

import com.invyhive.inventoryservice.entity.StockLevel;
import com.invyhive.inventoryservice.entity.StockMovement;
import com.invyhive.inventoryservice.repository.StockLevelRepository;
import com.invyhive.inventoryservice.repository.StockMovementRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.List;

@Service
@RequiredArgsConstructor
@Slf4j
public class StockService {

    private final StockLevelRepository stockLevelRepository;
    private final StockMovementRepository stockMovementRepository;

    @Transactional(readOnly = true)
    public List<StockLevel> getStockByLocation(Long organizationId, Long locationId) {
        log.debug("Fetching stock for organization: {} at location: {}", organizationId, locationId);
        return stockLevelRepository.findByOrganizationIdAndLocationId(organizationId, locationId);
    }

    @Transactional(readOnly = true)
    public List<StockLevel> getStockByProduct(Long organizationId, Long productId) {
        log.debug("Fetching stock for organization: {} for product: {}", organizationId, productId);
        return stockLevelRepository.findByOrganizationIdAndProductId(organizationId, productId);
    }

    @Transactional(readOnly = true)
    public List<StockLevel> getLowStockItems(Long organizationId) {
        log.debug("Fetching low stock items for organization: {}", organizationId);
        return stockLevelRepository.findLowStockItems(organizationId);
    }

    @Transactional
    public StockMovement recordStockIn(StockMovement movement) {
        log.debug("Recording stock IN for product: {} at location: {}", movement.getProductId(), movement.getLocationId());
        
        movement.setMovementType(StockMovement.MovementType.IN);
        movement.setMovementDate(LocalDateTime.now());
        
        // Save movement record
        StockMovement savedMovement = stockMovementRepository.save(movement);
        
        // Update stock level
        updateStockLevel(movement, movement.getQuantity());
        
        return savedMovement;
    }

    @Transactional
    public StockMovement recordStockOut(StockMovement movement) {
        log.debug("Recording stock OUT for product: {} at location: {}", movement.getProductId(), movement.getLocationId());
        
        movement.setMovementType(StockMovement.MovementType.OUT);
        movement.setMovementDate(LocalDateTime.now());
        
        // Check available stock
        List<StockLevel> availableStock = stockLevelRepository.findAvailableStock(
            movement.getOrganizationId(), movement.getLocationId(), movement.getProductId());
        
        BigDecimal totalAvailable = availableStock.stream()
            .map(StockLevel::getQuantityAvailable)
            .reduce(BigDecimal.ZERO, BigDecimal::add);
        
        if (totalAvailable.compareTo(movement.getQuantity()) < 0) {
            throw new RuntimeException("Insufficient stock available");
        }
        
        // Save movement record
        StockMovement savedMovement = stockMovementRepository.save(movement);
        
        // Update stock level (negative quantity for OUT)
        updateStockLevel(movement, movement.getQuantity().negate());
        
        return savedMovement;
    }

    @Transactional
    public void adjustStock(Long organizationId, Long locationId, Long productId, 
                           Long variantId, String batchNumber, BigDecimal newQuantity, String reason) {
        log.debug("Adjusting stock for product: {} at location: {}", productId, locationId);
        
        StockLevel stockLevel = stockLevelRepository
            .findByOrganizationIdAndLocationIdAndProductIdAndVariantIdAndBatchNumberAndSerialNumber(
                organizationId, locationId, productId, variantId, batchNumber, null)
            .orElseGet(() -> {
                StockLevel newStock = new StockLevel();
                newStock.setOrganizationId(organizationId);
                newStock.setLocationId(locationId);
                newStock.setProductId(productId);
                newStock.setVariantId(variantId);
                newStock.setBatchNumber(batchNumber);
                newStock.setQuantityOnHand(BigDecimal.ZERO);
                newStock.setQuantityReserved(BigDecimal.ZERO);
                return newStock;
            });
        
        BigDecimal oldQuantity = stockLevel.getQuantityOnHand();
        BigDecimal variance = newQuantity.subtract(oldQuantity);
        
        stockLevel.setQuantityOnHand(newQuantity);
        stockLevel.setLastCountedAt(LocalDateTime.now());
        stockLevelRepository.save(stockLevel);
        
        // Record adjustment movement
        StockMovement movement = new StockMovement();
        movement.setOrganizationId(organizationId);
        movement.setLocationId(locationId);
        movement.setProductId(productId);
        movement.setVariantId(variantId);
        movement.setBatchNumber(batchNumber);
        movement.setMovementType(StockMovement.MovementType.ADJUSTMENT);
        movement.setQuantity(variance.abs());
        movement.setNotes(reason);
        movement.setMovementDate(LocalDateTime.now());
        stockMovementRepository.save(movement);
    }

    private void updateStockLevel(StockMovement movement, BigDecimal quantityChange) {
        StockLevel stockLevel = stockLevelRepository
            .findByOrganizationIdAndLocationIdAndProductIdAndVariantIdAndBatchNumberAndSerialNumber(
                movement.getOrganizationId(),
                movement.getLocationId(),
                movement.getProductId(),
                movement.getVariantId(),
                movement.getBatchNumber(),
                movement.getSerialNumber())
            .orElseGet(() -> {
                StockLevel newStock = new StockLevel();
                newStock.setOrganizationId(movement.getOrganizationId());
                newStock.setLocationId(movement.getLocationId());
                newStock.setProductId(movement.getProductId());
                newStock.setVariantId(movement.getVariantId());
                newStock.setBatchNumber(movement.getBatchNumber());
                newStock.setSerialNumber(movement.getSerialNumber());
                newStock.setQuantityOnHand(BigDecimal.ZERO);
                newStock.setQuantityReserved(BigDecimal.ZERO);
                return newStock;
            });
        
        stockLevel.setQuantityOnHand(stockLevel.getQuantityOnHand().add(quantityChange));
        stockLevel.setLastMovementAt(LocalDateTime.now());
        stockLevelRepository.save(stockLevel);
    }

    @Transactional(readOnly = true)
    public List<StockMovement> getMovementHistory(Long organizationId, Long productId) {
        log.debug("Fetching movement history for product: {}", productId);
        return stockMovementRepository.findByOrganizationIdAndProductIdOrderByMovementDateDesc(organizationId, productId);
    }
}
