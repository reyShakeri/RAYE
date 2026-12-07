package com.raye.server.db;

import com.raye.server.config.ServerConfig;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;

public final class Database {
    private final ServerConfig config;
    public Database(ServerConfig config) { this.config = config; }
    public Connection open() throws SQLException { return DriverManager.getConnection(config.dbUrl, config.dbUser, config.dbPassword); }
    public void verifyConnection() throws SQLException {
        try (Connection c = open(); var s = c.createStatement(); var r = s.executeQuery("SELECT 1")) {
            if (!r.next() || r.getInt(1) != 1) throw new SQLException("MySQL health check failed.");
        }
    }
}
