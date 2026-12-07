package com.raye.server.service;

import java.security.SecureRandom;
import java.util.Base64;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

public final class SessionManager {
    private final Map<String, String> sessions = new ConcurrentHashMap<>();
    private final SecureRandom random = new SecureRandom();
    public String create(String userId) {
        byte[] bytes = new byte[32]; random.nextBytes(bytes);
        String token = Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
        sessions.put(token, userId); return token;
    }
    public String userIdFor(String token) { return token == null ? null : sessions.get(token); }
    public void invalidate(String token) { if (token != null) sessions.remove(token); }
    public void invalidateUser(String userId) { sessions.entrySet().removeIf(e -> e.getValue().equals(userId)); }
}
