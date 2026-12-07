package com.raye.server.repository;

import java.math.BigDecimal;
import java.time.Instant;

public final class SubscriptionRepositorySelfTest {
    public static void main(String[] args) {
        check("MONTHLY".equals(SubscriptionRepository.normalizePlan("monthly")), "monthly plan normalization");
        check("THREE_MONTHS".equals(SubscriptionRepository.normalizePlan("Quarterly")), "quarterly plan normalization");
        check("YEARLY".equals(SubscriptionRepository.normalizePlan("yearly")), "yearly plan normalization");
        check(new BigDecimal("9.99").compareTo(SubscriptionRepository.planPrice("MONTHLY")) == 0, "monthly server price");
        check(new BigDecimal("24.99").compareTo(SubscriptionRepository.planPrice("THREE_MONTHS")) == 0, "quarterly server price");
        check(new BigDecimal("89.99").compareTo(SubscriptionRepository.planPrice("YEARLY")) == 0, "yearly server price");

        Instant start = Instant.parse("2026-01-31T12:00:00Z");
        check(Instant.parse("2026-02-28T12:00:00Z").equals(
                SubscriptionRepository.addPlanDuration(start, "MONTHLY")), "monthly duration uses calendar month");
        check(Instant.parse("2026-04-30T12:00:00Z").equals(
                SubscriptionRepository.addPlanDuration(start, "THREE_MONTHS")), "quarterly duration uses three calendar months");
        check(OrderRepository.isValidCardNumber("4242424242424242"), "demo card passes Luhn validation");
        check(!OrderRepository.isValidCardNumber("4242424242424243"), "invalid demo card fails Luhn validation");
        System.out.println("SubscriptionRepositorySelfTest: all checks passed.");
    }

    private static void check(boolean condition, String name) {
        if (!condition) throw new AssertionError("Failed: " + name);
    }
}
