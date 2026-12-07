package com.raye.server.security;

import java.security.GeneralSecurityException;
import java.security.SecureRandom;
import java.util.Base64;
import javax.crypto.SecretKeyFactory;
import javax.crypto.spec.PBEKeySpec;

public final class PasswordHasher {
    private static final int ITERATIONS = 210_000, KEY_BITS = 256, SALT_BYTES = 16;
    private static final SecureRandom RANDOM = new SecureRandom();

    public String hash(String value) {
        byte[] salt = new byte[SALT_BYTES]; RANDOM.nextBytes(salt);
        return ITERATIONS + "$" + Base64.getEncoder().encodeToString(salt) + "$"
                + Base64.getEncoder().encodeToString(derive(value, salt, ITERATIONS));
    }
    public boolean verify(String value, String encoded) {
        if (value == null || encoded == null) return false;
        try {
            String[] parts = encoded.split("\\$", 3);
            if (parts.length != 3) return false;
            byte[] actual = derive(value, Base64.getDecoder().decode(parts[1]), Integer.parseInt(parts[0]));
            byte[] expected = Base64.getDecoder().decode(parts[2]);
            if (actual.length != expected.length) return false;
            int diff = 0; for (int i = 0; i < actual.length; i++) diff |= actual[i] ^ expected[i];
            return diff == 0;
        } catch (RuntimeException ex) { return false; }
    }
    private byte[] derive(String value, byte[] salt, int iterations) {
        PBEKeySpec spec = new PBEKeySpec(value.toCharArray(), salt, iterations, KEY_BITS);
        try { return SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256").generateSecret(spec).getEncoded(); }
        catch (GeneralSecurityException ex) { throw new IllegalStateException("Password hashing is unavailable.", ex); }
        finally { spec.clearPassword(); }
    }
}
