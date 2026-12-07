package com.raye.server.repository;

import java.math.BigDecimal;

public final class ProductRepositorySelfTest {
    public static void main(String[] args) {
        expect(25, "100.00", "75.00");
        expect(50, "200.00", "100.00");
        expect(0, "100.00", "100.00");
        expect(0, "100.00", "0.00");
        expect(0, "0.00", "10.00");
        System.out.println("ProductRepositorySelfTest: all checks passed.");
    }

    private static void expect(int expected, String price, String discountPrice) {
        int actual = ProductRepository.calculateDiscountPercentage(
                new BigDecimal(price), new BigDecimal(discountPrice));
        if (actual != expected) {
            throw new AssertionError(
                    "Expected " + expected + "% for " + price + " -> " + discountPrice
                            + ", got " + actual + "%.");
        }
    }
}
