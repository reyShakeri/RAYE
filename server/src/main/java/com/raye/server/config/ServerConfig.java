package com.raye.server.config;

import java.io.IOException;
import java.io.InputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Properties;

public final class ServerConfig {
    public final String host, dbUrl, dbUser, dbPassword;
    public final int port, workerThreads, maxConnections, resetCodeTtlMinutes;
    public final Path usersFile;
    public final boolean exposeResetCode;

    private ServerConfig(Properties p, Path root) {
        host = value(p, "server.host", "RAYE_SERVER_HOST", "0.0.0.0");
        port = integer(p, "server.port", "RAYE_SERVER_PORT", 5050);
        workerThreads = integer(p, "server.threads", "RAYE_SERVER_THREADS", 32);
        maxConnections = integer(p, "server.maxConnections", "RAYE_SERVER_MAX_CONNECTIONS", 100);
        dbUrl = value(p, "db.url", "RAYE_DB_URL", "jdbc:mysql://127.0.0.1:3306/raye_db?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=UTF-8");
        dbUser = value(p, "db.user", "RAYE_DB_USER", "root");
        dbPassword = value(p, "db.password", "RAYE_DB_PASSWORD", "");
        String path = value(p, "users.file", "RAYE_USERS_FILE", "data/users.json");
        Path configured = Path.of(path);
        usersFile = configured.isAbsolute() ? configured : root.resolve(configured).normalize();
        resetCodeTtlMinutes = integer(p, "reset.codeTtlMinutes", "RAYE_RESET_CODE_TTL_MINUTES", 10);
        exposeResetCode = Boolean.parseBoolean(value(p, "reset.exposeCode", "RAYE_RESET_EXPOSE_CODE", "true"));
        if (port < 1 || port > 65535) throw new IllegalArgumentException("server.port must be between 1 and 65535.");
        if (workerThreads < 2) throw new IllegalArgumentException("server.threads must be at least 2.");
        if (maxConnections < workerThreads) throw new IllegalArgumentException("server.maxConnections must be at least server.threads.");
    }

    public static ServerConfig load(Path root) throws IOException {
        Properties properties = new Properties();
        Path file = root.resolve(System.getProperty("raye.config", "config/server.properties")).normalize();
        if (Files.exists(file)) try (InputStream input = Files.newInputStream(file)) { properties.load(input); }
        return new ServerConfig(properties, root);
    }

    private static String value(Properties p, String key, String env, String fallback) {
        String envValue = System.getenv(env);
        if (envValue != null && !envValue.isBlank()) return envValue.trim();
        return p.getProperty(key, fallback).trim();
    }
    private static int integer(Properties p, String key, String env, int fallback) {
        return Integer.parseInt(value(p, key, env, String.valueOf(fallback)));
    }
}
