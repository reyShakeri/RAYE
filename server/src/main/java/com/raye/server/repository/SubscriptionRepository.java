package com.raye.server.repository;

import com.raye.server.db.Database;
import com.raye.server.protocol.ApiException;
import com.raye.server.service.AuthService;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.sql.Timestamp;
import java.time.Instant;
import java.time.ZoneOffset;
import java.time.ZonedDateTime;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/** Stores subscription payments in MySQL and mirrors the active account state to the required user text file. */
public final class SubscriptionRepository {
    private final Database database;

    public SubscriptionRepository(Database database) {
        this.database = database;
    }

    public Map<String, Object> purchase(String userId, Map<String, Object> payload, AuthService auth) throws Exception {
        String checkoutId = required(payload, "checkoutId");
        if (!checkoutId.matches("[A-Fa-f0-9]{32}")) {
            throw new ApiException("INVALID_CHECKOUT_ID", "The subscription payment reference is invalid. Please try again.");
        }
        String planCode = normalizePlan(required(payload, "planCode"));
        BigDecimal price = planPrice(planCode);
        BigDecimal expected;
        try {
            expected = new BigDecimal(required(payload, "expectedTotal")).setScale(2, RoundingMode.HALF_UP);
        } catch (NumberFormatException ex) {
            throw new ApiException("INVALID_TOTAL", "The subscription amount is invalid.");
        }
        if (expected.compareTo(price) != 0) {
            throw new ApiException("PRICE_CHANGED", "The selected subscription price has changed. Review the plan and try again.");
        }
        String cardNumber = required(payload, "cardNumber");
        if (!OrderRepository.isValidCardNumber(cardNumber)) {
            throw new ApiException("INVALID_CARD", "Enter a valid 16-digit demo card number.");
        }

        String reference = "SUB-" + checkoutId.toUpperCase();
        String lockName = "raye_sub_" + userId;
        try (Connection c = database.open()) {
            acquireUserLock(c, lockName);
            try {
                c.setAutoCommit(false);
                Map<String, Object> previous = auth.subscriptionSnapshot(userId);
                boolean mirrored = false;
                try {
                    Map<String, Object> existing = findByReference(c, reference, userId);
                    if (existing != null) {
                        if (!planCode.equals(String.valueOf(existing.get("planCode")))
                                || price.compareTo((BigDecimal) existing.get("amount")) != 0) {
                            throw new ApiException("CHECKOUT_REFERENCE_REUSED", "This payment reference was already used for a different subscription plan.");
                        }
                        auth.setSubscription(userId, String.valueOf(existing.get("planCode")),
                                String.valueOf(existing.get("expiresAt")));
                        mirrored = true;
                        c.commit();
                        return existing;
                    }

                    Instant now = Instant.now();
                    Instant startsAt = latestActiveExpiry(c, userId, now);
                    if (startsAt == null || startsAt.isBefore(now)) startsAt = now;
                    Instant expiresAt = addPlanDuration(startsAt, planCode);

                    long transactionId = insertTransaction(c, reference, userId, price,
                            cardNumber.substring(cardNumber.length() - 4));
                    insertSubscription(c, userId, planCode, price, startsAt, expiresAt, transactionId);

                    auth.setSubscription(userId, planCode, expiresAt.toString());
                    mirrored = true;
                    c.commit();
                    return result(reference, planCode, price, startsAt, expiresAt);
                } catch (Exception ex) {
                    try { c.rollback(); } catch (SQLException rollbackError) { ex.addSuppressed(rollbackError); }
                    if (mirrored) {
                        try { auth.restoreSubscription(userId, previous); }
                        catch (Exception restoreError) { ex.addSuppressed(restoreError); }
                    }
                    throw ex;
                }
            } finally {
                releaseUserLock(c, lockName);
            }
        }
    }

    public Map<String, Object> status(String userId) throws SQLException {
        String sql = "SELECT plan_code,amount,starts_at,expires_at,status FROM subscriptions "
                + "WHERE user_id=? ORDER BY expires_at DESC,id DESC LIMIT 1";
        try (Connection c = database.open()) {
            markExpired(c, userId);
            try (PreparedStatement ps = c.prepareStatement(sql)) {
                ps.setString(1, userId);
                try (ResultSet rs = ps.executeQuery()) {
                    if (!rs.next()) return Map.of("subscriptionType", "NORMAL", "isPremium", false);
                    Instant expiry = rs.getTimestamp("expires_at").toInstant();
                    Map<String, Object> result = new LinkedHashMap<>();
                    boolean active = expiry.isAfter(Instant.now()) && "ACTIVE".equals(rs.getString("status"));
                    result.put("subscriptionType", active ? "PREMIUM" : "NORMAL");
                    result.put("planCode", rs.getString("plan_code"));
                    result.put("amount", rs.getBigDecimal("amount"));
                    result.put("startsAt", rs.getTimestamp("starts_at").toInstant().toString());
                    result.put("expiresAt", expiry.toString());
                    result.put("status", rs.getString("status"));
                    result.put("isPremium", active);
                    return result;
                }
            }
        }
    }

    public List<Map<String, Object>> history(String userId) throws SQLException {
        String sql = "SELECT s.id,s.plan_code,s.amount,s.starts_at,s.expires_at,s.status,t.transaction_ref "
                + "FROM subscriptions s LEFT JOIN transactions t ON t.id=s.transaction_id "
                + "WHERE s.user_id=? ORDER BY s.starts_at DESC,s.id DESC";
        try (Connection c = database.open()) {
            markExpired(c, userId);
            try (PreparedStatement ps = c.prepareStatement(sql)) {
                ps.setString(1, userId);
                try (ResultSet rs = ps.executeQuery()) {
                    List<Map<String, Object>> rows = new ArrayList<>();
                    while (rs.next()) {
                        Map<String, Object> row = new LinkedHashMap<>();
                        row.put("subscriptionId", rs.getLong("id"));
                        row.put("planCode", rs.getString("plan_code"));
                        row.put("amount", rs.getBigDecimal("amount"));
                        row.put("startsAt", rs.getTimestamp("starts_at").toInstant().toString());
                        row.put("expiresAt", rs.getTimestamp("expires_at").toInstant().toString());
                        row.put("status", rs.getString("status"));
                        row.put("transactionRef", rs.getString("transaction_ref"));
                        rows.add(row);
                    }
                    return rows;
                }
            }
        }
    }

    private static void markExpired(Connection c, String userId) throws SQLException {
        try (PreparedStatement ps = c.prepareStatement(
                "UPDATE subscriptions SET status='EXPIRED' WHERE user_id=? AND status='ACTIVE' AND expires_at<=CURRENT_TIMESTAMP")) {
            ps.setString(1, userId);
            ps.executeUpdate();
        }
    }

    private static void acquireUserLock(Connection c, String name) throws SQLException {
        try (PreparedStatement ps = c.prepareStatement("SELECT GET_LOCK(?, 10)")) {
            ps.setString(1, name);
            try (ResultSet rs = ps.executeQuery()) {
                if (!rs.next() || rs.getInt(1) != 1) throw new ApiException("SUBSCRIPTION_BUSY", "Another subscription payment is being processed. Try again shortly.");
            }
        }
    }

    private static void releaseUserLock(Connection c, String name) {
        try (PreparedStatement ps = c.prepareStatement("SELECT RELEASE_LOCK(?)")) {
            ps.setString(1, name);
            ps.executeQuery().close();
        } catch (SQLException ignored) {
            // Closing the connection also releases MySQL named locks.
        }
    }

    private static Instant latestActiveExpiry(Connection c, String userId, Instant now) throws SQLException {
        String sql = "SELECT expires_at FROM subscriptions WHERE user_id=? AND status='ACTIVE' AND expires_at>? ORDER BY expires_at DESC LIMIT 1 FOR UPDATE";
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, userId); ps.setTimestamp(2, Timestamp.from(now));
            try (ResultSet rs = ps.executeQuery()) { return rs.next() ? rs.getTimestamp(1).toInstant() : null; }
        }
    }

    private static long insertTransaction(Connection c, String reference, String userId,
                                          BigDecimal amount, String lastFour) throws SQLException {
        String sql = "INSERT INTO transactions(transaction_ref,order_id,user_id,amount,card_last_four,status) VALUES(?,NULL,?,?,?,'SUCCESS')";
        try (PreparedStatement ps = c.prepareStatement(sql, Statement.RETURN_GENERATED_KEYS)) {
            ps.setString(1, reference); ps.setString(2, userId); ps.setBigDecimal(3, amount); ps.setString(4, lastFour);
            ps.executeUpdate();
            try (ResultSet keys = ps.getGeneratedKeys()) {
                if (!keys.next()) throw new SQLException("MySQL did not return the subscription transaction ID.");
                return keys.getLong(1);
            }
        }
    }

    private static void insertSubscription(Connection c, String userId, String planCode, BigDecimal amount,
                                           Instant startsAt, Instant expiresAt, long transactionId) throws SQLException {
        String sql = "INSERT INTO subscriptions(user_id,plan_code,amount,starts_at,expires_at,transaction_id,status) VALUES(?,?,?,?,?,?,'ACTIVE')";
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, userId); ps.setString(2, planCode); ps.setBigDecimal(3, amount);
            ps.setTimestamp(4, Timestamp.from(startsAt)); ps.setTimestamp(5, Timestamp.from(expiresAt)); ps.setLong(6, transactionId);
            ps.executeUpdate();
        }
    }

    private static Map<String, Object> findByReference(Connection c, String reference, String userId) throws SQLException {
        String sql = "SELECT s.plan_code,s.amount,s.starts_at,s.expires_at,t.transaction_ref "
                + "FROM transactions t JOIN subscriptions s ON s.transaction_id=t.id "
                + "WHERE t.transaction_ref=? AND t.user_id=? LIMIT 1 FOR UPDATE";
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, reference); ps.setString(2, userId);
            try (ResultSet rs = ps.executeQuery()) {
                if (!rs.next()) return null;
                return result(rs.getString("transaction_ref"), rs.getString("plan_code"), rs.getBigDecimal("amount"),
                        rs.getTimestamp("starts_at").toInstant(), rs.getTimestamp("expires_at").toInstant());
            }
        }
    }

    private static Map<String, Object> result(String reference, String planCode, BigDecimal amount,
                                              Instant startsAt, Instant expiresAt) {
        Map<String, Object> result = new LinkedHashMap<>();
        result.put("transactionRef", reference);
        result.put("planCode", planCode);
        result.put("amount", amount);
        result.put("subscriptionType", "PREMIUM");
        result.put("startsAt", startsAt.toString());
        result.put("expiresAt", expiresAt.toString());
        result.put("subscriptionExpiresAt", expiresAt.toString());
        result.put("isPremium", expiresAt.isAfter(Instant.now()));
        return result;
    }

    static Instant addPlanDuration(Instant start, String planCode) {
        ZonedDateTime date = start.atZone(ZoneOffset.UTC);
        return switch (planCode) {
            case "MONTHLY" -> date.plusMonths(1).toInstant();
            case "THREE_MONTHS" -> date.plusMonths(3).toInstant();
            case "YEARLY" -> date.plusYears(1).toInstant();
            default -> throw new ApiException("INVALID_PLAN", "Choose a supported subscription plan.");
        };
    }

    static String normalizePlan(String value) {
        return switch (value.trim().toUpperCase().replace('-', '_').replace(' ', '_')) {
            case "MONTHLY", "MONTH" -> "MONTHLY";
            case "THREE_MONTHS", "QUARTERLY", "THREE_MONTH" -> "THREE_MONTHS";
            case "YEARLY", "YEAR" -> "YEARLY";
            default -> throw new ApiException("INVALID_PLAN", "Choose Monthly, Quarterly, or Yearly.");
        };
    }

    static BigDecimal planPrice(String planCode) {
        return switch (planCode) {
            case "MONTHLY" -> new BigDecimal("9.99");
            case "THREE_MONTHS" -> new BigDecimal("24.99");
            case "YEARLY" -> new BigDecimal("89.99");
            default -> throw new ApiException("INVALID_PLAN", "Choose a supported subscription plan.");
        };
    }

    private static String required(Map<String, Object> map, String key) {
        Object value = map.get(key);
        if (value == null || String.valueOf(value).isBlank()) throw new ApiException("MISSING_FIELD", "Missing required field: " + key);
        return String.valueOf(value).trim();
    }
}
