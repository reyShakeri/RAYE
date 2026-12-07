package com.raye.server.repository;

import com.raye.server.protocol.Json;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.AtomicMoveNotSupportedException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.time.Instant;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.locks.ReentrantReadWriteLock;
import java.util.function.Consumer;

/** Required text-file persistence for user accounts. Passwords are hashed, never stored as plain text. */
public final class UserFileRepository {
    private final Path file;
    private final ReentrantReadWriteLock lock = new ReentrantReadWriteLock();

    public UserFileRepository(Path file) throws IOException {
        this.file = file.toAbsolutePath().normalize();
        Files.createDirectories(this.file.getParent());
        if (!Files.exists(this.file)) Files.writeString(this.file, "[]", StandardCharsets.UTF_8);
        readAll(); // Fail fast rather than overwriting a corrupt user file.
    }

    public Optional<Map<String, Object>> findByIdentifier(String identifier) throws IOException {
        String key = normalize(identifier); lock.readLock().lock();
        try { return readAll().stream().filter(u -> normalize(str(u.get("username"))).equals(key)
                || normalize(str(u.get("email"))).equals(key)).findFirst().map(UserFileRepository::copy); }
        finally { lock.readLock().unlock(); }
    }
    public Optional<Map<String, Object>> findByEmail(String email) throws IOException {
        String key = normalize(email); lock.readLock().lock();
        try { return readAll().stream().filter(u -> normalize(str(u.get("email"))).equals(key)).findFirst().map(UserFileRepository::copy); }
        finally { lock.readLock().unlock(); }
    }
    public Optional<Map<String, Object>> findById(String id) throws IOException {
        lock.readLock().lock();
        try { return readAll().stream().filter(u -> id.equals(str(u.get("userId")))).findFirst().map(UserFileRepository::copy); }
        finally { lock.readLock().unlock(); }
    }
    public boolean usernameExists(String username, String exceptId) throws IOException {
        String key = normalize(username); lock.readLock().lock();
        try { return readAll().stream().anyMatch(u -> key.equals(normalize(str(u.get("username")))) && !str(u.get("userId")).equals(exceptId)); }
        finally { lock.readLock().unlock(); }
    }
    public boolean emailExists(String email, String exceptId) throws IOException {
        String key = normalize(email); lock.readLock().lock();
        try { return readAll().stream().anyMatch(u -> key.equals(normalize(str(u.get("email")))) && !str(u.get("userId")).equals(exceptId)); }
        finally { lock.readLock().unlock(); }
    }
    public Map<String, Object> create(String username, String email, String passwordHash, String pinHash) throws IOException {
        lock.writeLock().lock();
        try {
            List<Map<String, Object>> users = readAll();
            for (Map<String, Object> u : users) {
                if (normalize(username).equals(normalize(str(u.get("username"))))) throw new IllegalStateException("USERNAME_EXISTS");
                if (normalize(email).equals(normalize(str(u.get("email"))))) throw new IllegalStateException("EMAIL_EXISTS");
            }
            Map<String, Object> user = new LinkedHashMap<>();
            user.put("userId", UUID.randomUUID().toString()); user.put("username", username.trim());
            user.put("email", normalize(email)); user.put("passwordHash", passwordHash); user.put("paymentPinHash", pinHash);
            user.put("subscriptionType", "NORMAL"); user.put("subscriptionExpiresAt", null); user.put("subscriptionPlan", null);
            user.put("addresses", new ArrayList<>()); user.put("defaultAddress", null);
            user.put("wishlistProductIds", new ArrayList<>()); user.put("nextPurchaseProductIds", new ArrayList<>());
            user.put("purchasedProductIds", new ArrayList<>()); user.put("createdAt", Instant.now().toString());
            user.put("resetCodeHash", null); user.put("resetCodeExpiresAt", null);
            users.add(user); writeAll(users); return copy(user);
        } finally { lock.writeLock().unlock(); }
    }
    public void updateProfile(String userId, String username, String email) throws IOException {
        lock.writeLock().lock();
        try {
            List<Map<String, Object>> users = readAll();
            for (Map<String, Object> user : users) {
                String existingId = str(user.get("userId"));
                if (existingId.equals(userId)) continue;
                if (normalize(str(user.get("username"))).equals(normalize(username)))
                    throw new IllegalStateException("USERNAME_EXISTS");
                if (normalize(str(user.get("email"))).equals(normalize(email)))
                    throw new IllegalStateException("EMAIL_EXISTS");
            }
            for (Map<String, Object> user : users) if (str(user.get("userId")).equals(userId)) {
                user.put("username", username.trim());
                user.put("email", normalize(email));
                writeAll(users);
                return;
            }
            throw new IllegalStateException("USER_NOT_FOUND");
        } finally { lock.writeLock().unlock(); }
    }

    public boolean update(String userId, Consumer<Map<String, Object>> updater) throws IOException {
        lock.writeLock().lock();
        try {
            List<Map<String, Object>> users = readAll();
            for (Map<String, Object> user : users) if (userId.equals(str(user.get("userId")))) {
                updater.accept(user); writeAll(users); return true;
            }
            return false;
        } finally { lock.writeLock().unlock(); }
    }

    private List<Map<String, Object>> readAll() throws IOException {
        Object parsed;
        try { parsed = Json.parse(Files.readString(file, StandardCharsets.UTF_8)); }
        catch (RuntimeException ex) { throw new IOException("User file contains invalid JSON: " + file, ex); }
        if (!(parsed instanceof List<?> list)) throw new IOException("User file root must be a JSON array: " + file);
        List<Map<String, Object>> users = new ArrayList<>();
        for (Object item : list) {
            if (!(item instanceof Map<?, ?> map)) throw new IOException("Invalid user record in " + file);
            Map<String, Object> user = new LinkedHashMap<>();
            for (Map.Entry<?, ?> e : map.entrySet()) user.put(String.valueOf(e.getKey()), e.getValue());
            users.add(user);
        }
        return users;
    }
    private void writeAll(List<Map<String, Object>> users) throws IOException {
        Path temp = file.resolveSibling(file.getFileName() + ".tmp");
        Files.writeString(temp, Json.stringify(users), StandardCharsets.UTF_8);
        try { Files.move(temp, file, StandardCopyOption.REPLACE_EXISTING, StandardCopyOption.ATOMIC_MOVE); }
        catch (AtomicMoveNotSupportedException ex) { Files.move(temp, file, StandardCopyOption.REPLACE_EXISTING); }
    }
    private static Map<String, Object> copy(Map<String, Object> source) {
        Map<String, Object> result = new LinkedHashMap<>(source);
        for (String key : List.of("purchasedProductIds", "addresses", "wishlistProductIds", "nextPurchaseProductIds")) {
            if (source.get(key) instanceof List<?> list) result.put(key, new ArrayList<>(list));
        }
        return result;
    }
    private static String str(Object value) { return value == null ? "" : String.valueOf(value); }
    private static String normalize(String value) { return value == null ? "" : value.trim().toLowerCase(Locale.ROOT); }
}
