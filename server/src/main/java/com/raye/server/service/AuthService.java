package com.raye.server.service;

import com.raye.server.config.ServerConfig;
import com.raye.server.protocol.ApiException;
import com.raye.server.repository.UserFileRepository;
import com.raye.server.security.PasswordHasher;
import java.io.IOException;
import java.security.SecureRandom;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.LinkedHashMap;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Locale;
import java.util.Optional;

public final class AuthService {
    private final UserFileRepository users;
    private final SessionManager sessions;
    private final PasswordHasher hasher;
    private final ServerConfig config;
    private final SecureRandom random = new SecureRandom();

    public AuthService(UserFileRepository users, SessionManager sessions, PasswordHasher hasher, ServerConfig config) {
        this.users = users; this.sessions = sessions; this.hasher = hasher; this.config = config;
    }

    public Map<String, Object> register(Map<String, Object> payload) throws IOException {
        String username = required(payload, "username");
        String email = required(payload, "email").toLowerCase(Locale.ROOT);
        String password = required(payload, "password");
        validateNewPassword(username, password);
        if (username.length() < 2 || username.length() > 40) throw new ApiException("INVALID_USERNAME", "Username must contain 2 to 40 characters.");
        if (!email.matches("^[^\\s@]+@[^\\s@]+\\.[^\\s@]+$")) throw new ApiException("INVALID_EMAIL", "Enter a valid email address.");
        try {
            Map<String, Object> user = users.create(username, email, hasher.hash(password), hasher.hash(paymentPin(password)));
            return safeUser(user);
        } catch (IllegalStateException ex) {
            if ("USERNAME_EXISTS".equals(ex.getMessage())) throw new ApiException("USERNAME_EXISTS", "This username is already registered.");
            if ("EMAIL_EXISTS".equals(ex.getMessage())) throw new ApiException("EMAIL_EXISTS", "This email is already registered.");
            throw ex;
        }
    }

    public Map<String, Object> login(Map<String, Object> payload) throws IOException {
        String identifier = required(payload, "identifier");
        String password = required(payload, "password");
        Map<String, Object> user = users.findByIdentifier(identifier)
                .orElseThrow(() -> new ApiException("INVALID_CREDENTIALS", "Username/email or password is incorrect."));
        if (!hasher.verify(password, string(user.get("passwordHash"))))
            throw new ApiException("INVALID_CREDENTIALS", "Username/email or password is incorrect.");
        String token = sessions.create(string(user.get("userId")));
        Map<String, Object> result = new LinkedHashMap<>();
        result.put("sessionToken", token);
        result.put("user", safeUser(user));
        return result;
    }

    public Map<String, Object> requestPasswordReset(Map<String, Object> payload) throws IOException {
        String email = required(payload, "email").toLowerCase(Locale.ROOT);
        Map<String, Object> user = users.findByEmail(email)
                .orElseThrow(() -> new ApiException("ACCOUNT_NOT_FOUND", "No account is registered with this email."));
        String code = String.format(Locale.ROOT, "%06d", random.nextInt(1_000_000));
        Instant expires = Instant.now().plus(config.resetCodeTtlMinutes, ChronoUnit.MINUTES);
        users.update(string(user.get("userId")), record -> {
            record.put("resetCodeHash", hasher.hash(code));
            record.put("resetCodeExpiresAt", expires.toString());
        });
        Map<String, Object> result = new LinkedHashMap<>();
        result.put("message", "A demo reset code was generated. No email is sent by this assignment backend.");
        result.put("expiresAt", expires.toString());
        if (config.exposeResetCode) result.put("resetCode", code);
        return result;
    }

    public Map<String, Object> resetPassword(Map<String, Object> payload) throws IOException {
        String email = required(payload, "email").toLowerCase(Locale.ROOT);
        String code = required(payload, "resetCode");
        String newPassword = required(payload, "newPassword");
        Map<String, Object> user = users.findByEmail(email)
                .orElseThrow(() -> new ApiException("ACCOUNT_NOT_FOUND", "No account is registered with this email."));
        Object expiryValue = user.get("resetCodeExpiresAt");
        Instant expiry;
        try { expiry = Instant.parse(string(expiryValue)); }
        catch (RuntimeException ex) { throw new ApiException("INVALID_RESET_CODE", "The reset code is invalid or expired."); }
        if (!expiry.isAfter(Instant.now()) || !hasher.verify(code, string(user.get("resetCodeHash"))))
            throw new ApiException("INVALID_RESET_CODE", "The reset code is invalid or expired.");
        validateNewPassword(string(user.get("username")), newPassword);
        users.update(string(user.get("userId")), record -> {
            record.put("passwordHash", hasher.hash(newPassword));
            record.put("paymentPinHash", hasher.hash(paymentPin(newPassword)));
            record.put("resetCodeHash", null);
            record.put("resetCodeExpiresAt", null);
        });
        sessions.invalidateUser(string(user.get("userId")));
        return Map.of("message", "Password updated. Please sign in again.");
    }

    public Map<String, Object> changePassword(String token, Map<String, Object> payload) throws IOException {
        Map<String, Object> user = authenticatedUser(token);
        String current = required(payload, "currentPassword");
        String next = required(payload, "newPassword");
        if (!hasher.verify(current, string(user.get("passwordHash")))) throw new ApiException("WRONG_PASSWORD", "Current password is incorrect.");
        validateNewPassword(string(user.get("username")), next);
        users.update(string(user.get("userId")), record -> {
            record.put("passwordHash", hasher.hash(next));
            record.put("paymentPinHash", hasher.hash(paymentPin(next)));
        });
        sessions.invalidateUser(string(user.get("userId")));
        return Map.of("message", "Password updated. Please sign in again.");
    }

    public Map<String, Object> profile(String token) throws IOException { return safeUser(authenticatedUser(token)); }

    public Map<String, Object> updateProfile(String token, Map<String, Object> payload) throws IOException {
        Map<String, Object> current = authenticatedUser(token);
        String userId = string(current.get("userId"));
        String username = required(payload, "username").trim();
        String email = required(payload, "email").trim().toLowerCase(Locale.ROOT);
        if (username.length() < 2 || username.length() > 40) throw new ApiException("INVALID_USERNAME", "Username must contain 2 to 40 characters.");
        if (!email.matches("^[^\\s@]+@[^\\s@]+\\.[^\\s@]+$")) throw new ApiException("INVALID_EMAIL", "Enter a valid email address.");
        try { users.updateProfile(userId, username, email); }
        catch (IllegalStateException ex) {
            if ("USERNAME_EXISTS".equals(ex.getMessage())) throw new ApiException("USERNAME_EXISTS", "This username is already registered.");
            if ("EMAIL_EXISTS".equals(ex.getMessage())) throw new ApiException("EMAIL_EXISTS", "This email is already registered.");
            throw ex;
        }
        return safeUser(users.findById(userId).orElseThrow());
    }

    public Map<String, Object> authenticatedUser(String token) throws IOException {
        String userId = sessions.userIdFor(token);
        if (userId == null) throw new ApiException("UNAUTHORIZED", "Sign in is required for this operation.");
        return users.findById(userId).orElseThrow(() -> new ApiException("UNAUTHORIZED", "The account for this session no longer exists."));
    }

    public boolean verifyPaymentPin(String userId, String pin) throws IOException {
        Optional<Map<String, Object>> user = users.findById(userId);
        return user.isPresent() && hasher.verify(pin, string(user.get().get("paymentPinHash")));
    }

    /** Mirrors purchased product IDs into the assignment-required user text file. */
    public void recordPurchasedProductIds(String userId, List<Long> productIds) throws IOException {
        users.update(userId, record -> {
            List<String> stored = new ArrayList<>();
            Object current = record.get("purchasedProductIds");
            if (current instanceof List<?> values) {
                for (Object value : values) {
                    if (value != null) stored.add(String.valueOf(value));
                }
            }
            for (Long productId : productIds) {
                if (productId != null) {
                    String id = String.valueOf(productId);
                    if (!stored.contains(id)) stored.add(id);
                }
            }
            record.put("purchasedProductIds", stored);
        });
    }

    public Map<String, Object> addAddress(String token, String address, boolean makeDefault) throws IOException {
        String normalized = address == null ? "" : address.trim();
        if (normalized.length() < 8 || normalized.length() > 500) {
            throw new ApiException("INVALID_ADDRESS", "Address must contain 8 to 500 characters.");
        }
        String userId = userIdForToken(token);
        users.update(userId, record -> {
            List<String> addresses = stringList(record.get("addresses"));
            if (!addresses.contains(normalized)) addresses.add(normalized);
            record.put("addresses", addresses);
            if (makeDefault || record.get("defaultAddress") == null || String.valueOf(record.get("defaultAddress")).isBlank()) {
                record.put("defaultAddress", normalized);
            }
        });
        return profile(token);
    }

    public Map<String, Object> removeAddress(String token, String address) throws IOException {
        String userId = userIdForToken(token);
        users.update(userId, record -> {
            List<String> addresses = stringList(record.get("addresses"));
            addresses.remove(address);
            record.put("addresses", addresses);
            if (address.equals(string(record.get("defaultAddress")))) {
                record.put("defaultAddress", addresses.isEmpty() ? null : addresses.get(0));
            }
        });
        return profile(token);
    }

    public Map<String, Object> setDefaultAddress(String token, String address) throws IOException {
        String userId = userIdForToken(token);
        final boolean[] found = {false};
        users.update(userId, record -> {
            List<String> addresses = stringList(record.get("addresses"));
            if (addresses.contains(address)) {
                record.put("defaultAddress", address);
                found[0] = true;
            }
        });
        if (!found[0]) throw new ApiException("ADDRESS_NOT_FOUND", "The selected address is not saved to this account.");
        return profile(token);
    }

    public List<String> savedProductIds(String token, String collection) throws IOException {
        String key = savedCollectionKey(collection);
        Map<String, Object> user = authenticatedUser(token);
        return stringList(user.get(key));
    }

    public Map<String, Object> updateSavedProduct(String token, String collection, long productId, boolean add) throws IOException {
        if (productId <= 0) throw new ApiException("INVALID_PRODUCT_ID", "A valid product ID is required.");
        String key = savedCollectionKey(collection);
        String userId = userIdForToken(token);
        String id = String.valueOf(productId);
        users.update(userId, record -> {
            List<String> ids = stringList(record.get(key));
            if (add) {
                if (!ids.contains(id)) ids.add(id);
            } else {
                ids.remove(id);
            }
            record.put(key, ids);
        });
        return profile(token);
    }

    public Map<String, Object> subscriptionSnapshot(String userId) throws IOException {
        Map<String, Object> user = users.findById(userId)
                .orElseThrow(() -> new ApiException("ACCOUNT_NOT_FOUND", "The account no longer exists."));
        Map<String, Object> snapshot = new LinkedHashMap<>();
        snapshot.put("subscriptionType", user.getOrDefault("subscriptionType", "NORMAL"));
        snapshot.put("subscriptionExpiresAt", user.get("subscriptionExpiresAt"));
        snapshot.put("subscriptionPlan", user.get("subscriptionPlan"));
        return snapshot;
    }

    public void setSubscription(String userId, String planCode, String expiresAt) throws IOException {
        boolean updated = users.update(userId, record -> {
            record.put("subscriptionType", "PREMIUM");
            record.put("subscriptionPlan", planCode);
            record.put("subscriptionExpiresAt", expiresAt);
        });
        if (!updated) throw new IOException("Could not mirror subscription to the user file.");
    }

    public void restoreSubscription(String userId, Map<String, Object> snapshot) throws IOException {
        users.update(userId, record -> {
            record.put("subscriptionType", snapshot.getOrDefault("subscriptionType", "NORMAL"));
            record.put("subscriptionExpiresAt", snapshot.get("subscriptionExpiresAt"));
            record.put("subscriptionPlan", snapshot.get("subscriptionPlan"));
        });
    }

    public void logout(String token) {
        if (sessions.userIdFor(token) == null) throw new ApiException("UNAUTHORIZED", "Session is not active.");
        sessions.invalidate(token);
    }

    public String userIdForToken(String token) {
        String userId = sessions.userIdFor(token);
        if (userId == null) throw new ApiException("UNAUTHORIZED", "Sign in is required for this operation.");
        return userId;
    }

    private static Map<String, Object> safeUser(Map<String, Object> user) {
        Map<String, Object> safe = new LinkedHashMap<>();
        safe.put("userId", user.get("userId"));
        safe.put("username", user.get("username"));
        safe.put("email", user.get("email"));
        safe.put("subscriptionType", user.get("subscriptionType"));
        safe.put("subscriptionExpiresAt", user.get("subscriptionExpiresAt"));
        safe.put("purchasedProductIds", user.getOrDefault("purchasedProductIds", java.util.List.of()));
        safe.put("addresses", user.getOrDefault("addresses", java.util.List.of()));
        safe.put("defaultAddress", user.get("defaultAddress"));
        safe.put("wishlistProductIds", user.getOrDefault("wishlistProductIds", java.util.List.of()));
        safe.put("nextPurchaseProductIds", user.getOrDefault("nextPurchaseProductIds", java.util.List.of()));
        safe.put("subscriptionPlan", user.get("subscriptionPlan"));
        safe.put("createdAt", user.get("createdAt"));
        return safe;
    }

    private static String savedCollectionKey(String collection) {
        if ("WISHLIST".equalsIgnoreCase(collection)) return "wishlistProductIds";
        if ("NEXT_PURCHASE".equalsIgnoreCase(collection)) return "nextPurchaseProductIds";
        throw new ApiException("INVALID_COLLECTION", "Collection must be WISHLIST or NEXT_PURCHASE.");
    }

    private static List<String> stringList(Object value) {
        List<String> result = new ArrayList<>();
        if (value instanceof Iterable<?> values) {
            for (Object item : values) if (item != null) result.add(String.valueOf(item));
        }
        return result;
    }

    private static void validateNewPassword(String username, String password) {
        if (password.length() < 8 || !password.matches(".*[A-Z].*") || !password.matches(".*[a-z].*") || !password.matches(".*\\d.*"))
            throw new ApiException("WEAK_PASSWORD", "Password must be at least 8 characters and include uppercase, lowercase, and a number.");
        if (password.equalsIgnoreCase(username)) throw new ApiException("WEAK_PASSWORD", "Password must not be identical to the username.");
    }
    private static String paymentPin(String password) { return password.substring(Math.max(0, password.length() - 4)); }
    private static String required(Map<String, Object> map, String key) {
        Object value = map.get(key);
        if (value == null || String.valueOf(value).isBlank()) throw new ApiException("MISSING_FIELD", "Missing required field: " + key);
        return String.valueOf(value).trim();
    }
    private static String string(Object value) { return value == null ? "" : String.valueOf(value); }
}
