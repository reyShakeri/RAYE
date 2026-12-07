package com.raye.server.repository;

import java.math.BigDecimal;

public final class OrderRepositorySelfTest {
    private OrderRepositorySelfTest() { }

    public static void main(String[] args) {
        check(OrderRepository.isValidCardNumber("4242424242424242"), "standard demo card should pass Luhn");
        check(!OrderRepository.isValidCardNumber("4242424242424243"), "invalid checksum should fail");
        check(!OrderRepository.isValidCardNumber("1234"), "short card should fail");
        check(OrderRepository.effectivePrice(new BigDecimal("100.00"), new BigDecimal("75.00"))
                .compareTo(new BigDecimal("75.00")) == 0, "valid discount should be charged");
        check(OrderRepository.effectivePrice(new BigDecimal("100.00"), new BigDecimal("120.00"))
                .compareTo(new BigDecimal("100.00")) == 0, "higher discount_price must not increase the price");
        check(OrderRepository.effectivePrice(new BigDecimal("100.00"), BigDecimal.ZERO)
                .compareTo(new BigDecimal("100.00")) == 0, "zero discount should use regular price");
        System.out.println("OrderRepositorySelfTest: all checks passed.");
    }

    private static void check(boolean condition, String message) {
        if (!condition) throw new AssertionError(message);
    }
}
