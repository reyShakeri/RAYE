package com.raye.server.service;

import com.raye.server.config.ServerConfig;
import com.raye.server.protocol.ApiException;
import com.raye.server.repository.UserFileRepository;
import com.raye.server.security.PasswordHasher;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Map;
import java.util.List;

public final class AuthServiceSelfTest {
    public static void main(String[] args) throws Exception {
        Path root = Files.createTempDirectory("raye-auth-test");
        Files.createDirectories(root.resolve("config"));
        Files.writeString(root.resolve("config/server.properties"),
                "users.file=data/users.json\nreset.codeTtlMinutes=10\nreset.exposeCode=true\n");
        ServerConfig config = ServerConfig.load(root);
        UserFileRepository users = new UserFileRepository(config.usersFile);
        SessionManager sessions = new SessionManager();
        AuthService auth = new AuthService(users, sessions, new PasswordHasher(), config);

        Map<String, Object> registered = auth.register(Map.of(
                "username", "raye_user", "email", "raye@example.com", "password", "RayePass123"));
        check("raye_user".equals(registered.get("username")), "registration returns safe user profile");
        check(!registered.containsKey("passwordHash"), "password hash is never returned");
        String userId = String.valueOf(registered.get("userId"));
        check(auth.verifyPaymentPin(userId, "s123"), "payment PIN matches the last four password characters");
        check(!auth.verifyPaymentPin(userId, "0000"), "incorrect payment PIN is rejected");

        try {
            auth.register(Map.of("username", "raye_user", "email", "other@example.com", "password", "OtherPass123"));
            throw new AssertionError("Duplicate username should fail.");
        } catch (ApiException expected) { check("USERNAME_EXISTS".equals(expected.code()), "duplicate username error"); }

        Map<String, Object> login = auth.login(Map.of("identifier", "RAYE_USER", "password", "RayePass123"));
        String token = String.valueOf(login.get("sessionToken"));
        check(!token.isBlank(), "login issues session token");
        check("raye@example.com".equals(auth.profile(token).get("email")), "profile requires and resolves session");
        auth.recordPurchasedProductIds(userId, List.of(7L, 8L, 7L));
        auth.recordPurchasedProductIds(userId, List.of(8L, 9L));
        Object purchased = auth.profile(token).get("purchasedProductIds");
        check(purchased instanceof List<?> values && values.size() == 3,
                "purchased product IDs are persisted in the user text file without duplicates");

        auth.addAddress(token, "12 Sample Street, Sample City", true);
        auth.addAddress(token, "24 Second Avenue, Sample City", false);
        check("12 Sample Street, Sample City".equals(auth.profile(token).get("defaultAddress")),
                "default delivery address is persisted");
        auth.setDefaultAddress(token, "24 Second Avenue, Sample City");
        check("24 Second Avenue, Sample City".equals(auth.profile(token).get("defaultAddress")),
                "default address can be changed");
        auth.removeAddress(token, "12 Sample Street, Sample City");
        check(((List<?>) auth.profile(token).get("addresses")).size() == 1,
                "removed address is deleted from the user file");

        auth.updateSavedProduct(token, "WISHLIST", 101, true);
        auth.updateSavedProduct(token, "WISHLIST", 101, true);
        auth.updateSavedProduct(token, "NEXT_PURCHASE", 202, true);
        check(auth.savedProductIds(token, "WISHLIST").equals(List.of("101")),
                "wishlist IDs persist without duplicates");
        check(auth.savedProductIds(token, "NEXT_PURCHASE").equals(List.of("202")),
                "save-for-later IDs persist independently");
        auth.updateSavedProduct(token, "WISHLIST", 101, false);
        check(auth.savedProductIds(token, "WISHLIST").isEmpty(),
                "wishlist item can be removed from persistent storage");

        auth.setSubscription(userId, "MONTHLY", java.time.Instant.now().plusSeconds(86400).toString());
        check("PREMIUM".equals(auth.profile(token).get("subscriptionType")),
                "active subscription state is mirrored to the user text file");
        check("MONTHLY".equals(auth.profile(token).get("subscriptionPlan")),
                "subscription plan is mirrored to the user text file");

        RequestRouter router = new RequestRouter(auth, null, null, null, null);
        Map<String, Object> pinResponse = router.handle(Map.of(
                "requestId", "pin-check-1",
                "action", "auth.verifyPaymentPin",
                "token", token,
                "payload", Map.of("pin", "s123")));
        check(Boolean.TRUE.equals(pinResponse.get("success")), "payment PIN action succeeds through request router");
        Map<?, ?> pinData = (Map<?, ?>) pinResponse.get("data");
        check(Boolean.TRUE.equals(pinData.get("valid")), "request router returns a valid payment PIN result");
        Map<String, Object> savedListResponse = router.handle(Map.of(
                "requestId", "saved-list-1", "action", "account.saved.list", "token", token,
                "payload", Map.of("collection", "NEXT_PURCHASE")));
        check(Boolean.TRUE.equals(savedListResponse.get("success")), "saved list action is routed through the socket API");
        check(((List<?>) savedListResponse.get("data")).equals(List.of("202")), "saved list action returns persisted IDs");
        Map<String, Object> addressResponse = router.handle(Map.of(
                "requestId", "address-add-1", "action", "account.address.add", "token", token,
                "payload", Map.of("address", "77 Third Street, Sample City", "makeDefault", true)));
        check(Boolean.TRUE.equals(addressResponse.get("success")), "address mutation is routed through the socket API");

        auth.changePassword(token, Map.of("currentPassword", "RayePass123", "newPassword", "RayePass456"));
        try { auth.profile(token); throw new AssertionError("Password change should invalidate old sessions."); }
        catch (ApiException expected) { check("UNAUTHORIZED".equals(expected.code()), "password change invalidates old token"); }

        Map<String, Object> reset = auth.requestPasswordReset(Map.of("email", "raye@example.com"));
        String code = String.valueOf(reset.get("resetCode"));
        auth.resetPassword(Map.of("email", "raye@example.com", "resetCode", code, "newPassword", "RayePass789"));
        Map<String, Object> afterReset = auth.login(Map.of("identifier", "raye@example.com", "password", "RayePass789"));
        check(afterReset.containsKey("sessionToken"), "reset password allows subsequent login");

        Files.deleteIfExists(config.usersFile);
        Files.deleteIfExists(config.usersFile.getParent());
        Files.deleteIfExists(root.resolve("config/server.properties"));
        Files.deleteIfExists(root.resolve("config"));
        Files.deleteIfExists(root);
        System.out.println("AuthServiceSelfTest: all checks passed.");
    }

    private static void check(boolean condition, String name) {
        if (!condition) throw new AssertionError("Failed: " + name);
    }
}
