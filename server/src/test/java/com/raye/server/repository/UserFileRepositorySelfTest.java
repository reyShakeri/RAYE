package com.raye.server.repository;

import com.raye.server.security.PasswordHasher;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Map;

public final class UserFileRepositorySelfTest {
    public static void main(String[] args) throws Exception {
        Path directory = Files.createTempDirectory("raye-user-store-test");
        Path file = directory.resolve("users.json");
        UserFileRepository repository = new UserFileRepository(file);
        PasswordHasher hasher = new PasswordHasher();
        String passwordHash = hasher.hash("RayePass123");
        String pinHash = hasher.hash("s123");
        Map<String, Object> created = repository.create("raye_user", "raye@example.com", passwordHash, pinHash);
        String id = String.valueOf(created.get("userId"));
        check(repository.findByIdentifier("RAYE_USER").isPresent(), "case-insensitive username lookup");
        check(repository.findByEmail("RAYE@example.com").isPresent(), "case-insensitive email lookup");
        check(hasher.verify("RayePass123", passwordHash), "password hash verification");
        check(!hasher.verify("wrong", passwordHash), "wrong password rejected");
        repository.updateProfile(id, "raye_new", "new@example.com");
        check(repository.findByIdentifier("raye_new").isPresent(), "profile update persisted");
        check(Files.readString(file).contains("passwordHash"), "text file contains password hash field");
        check(!Files.readString(file).contains("RayePass123"), "plain password is not written to disk");
        try {
            repository.create("raye_new", "other@example.com", passwordHash, pinHash);
            throw new AssertionError("Duplicate username should be rejected.");
        } catch (IllegalStateException expected) {
            check("USERNAME_EXISTS".equals(expected.getMessage()), "duplicate username rejected");
        }
        Files.deleteIfExists(file);
        Files.deleteIfExists(directory);
        System.out.println("UserFileRepositorySelfTest: all checks passed.");
    }
    private static void check(boolean condition, String name) {
        if (!condition) throw new AssertionError("Failed: " + name);
    }
}
