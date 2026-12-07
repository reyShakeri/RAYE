package com.raye.server.repository;

import com.raye.server.db.Database;
import com.raye.server.protocol.ApiException;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

public final class RestockRepository {
    private final Database database;

    public RestockRepository(Database database) {
        this.database = database;
    }

    public Map<String, Object> status(String userId, long productId) throws SQLException {
        String sql = "SELECT is_active FROM restock_alerts WHERE user_id=? AND product_id=?";
        try (Connection c = database.open(); PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, userId);
            ps.setLong(2, productId);
            try (ResultSet rs = ps.executeQuery()) {
                return Map.of("productId", productId, "subscribed", rs.next() && rs.getBoolean("is_active"));
            }
        }
    }

    public Map<String, Object> subscribe(String userId, long productId) throws SQLException {
        try (Connection c = database.open()) {
            try (PreparedStatement check = c.prepareStatement(
                    "SELECT stock FROM products WHERE id=? AND is_active=1")) {
                check.setLong(1, productId);
                try (ResultSet rs = check.executeQuery()) {
                    if (!rs.next()) throw new ApiException("PRODUCT_NOT_FOUND", "Product does not exist.");
                    if (rs.getInt(1) > 0) {
                        throw new ApiException("PRODUCT_IN_STOCK", "This product is currently in stock.");
                    }
                }
            }
            try (PreparedStatement ps = c.prepareStatement(
                    "INSERT INTO restock_alerts(user_id,product_id,is_active,created_at,notified_at) "
                            + "VALUES(?,?,TRUE,CURRENT_TIMESTAMP,NULL) "
                            + "ON DUPLICATE KEY UPDATE is_active=TRUE,created_at=CURRENT_TIMESTAMP,notified_at=NULL")) {
                ps.setString(1, userId);
                ps.setLong(2, productId);
                ps.executeUpdate();
            }
        }
        return Map.of("productId", productId, "subscribed", true);
    }

    public Map<String, Object> unsubscribe(String userId, long productId) throws SQLException {
        try (Connection c = database.open(); PreparedStatement ps = c.prepareStatement(
                "UPDATE restock_alerts SET is_active=FALSE WHERE user_id=? AND product_id=?")) {
            ps.setString(1, userId);
            ps.setLong(2, productId);
            ps.executeUpdate();
        }
        return Map.of("productId", productId, "subscribed", false);
    }

    /**
     * Poll-based delivery for clients that are online. Each alert is returned once,
     * after which it is marked delivered. This does not require a push provider.
     */
    public List<Map<String, Object>> consumeAvailableNotifications(String userId)
            throws SQLException {
        try (Connection c = database.open()) {
            c.setAutoCommit(false);
            try {
                String sql = "SELECT a.id AS alert_id,p.id AS product_id,p.name,p.stock "
                        + "FROM restock_alerts a JOIN products p ON p.id=a.product_id "
                        + "WHERE a.user_id=? AND a.is_active=TRUE AND a.notified_at IS NULL "
                        + "AND p.is_active=TRUE AND p.stock>0 FOR UPDATE";
                List<Map<String, Object>> notifications = new ArrayList<>();
                List<Long> alertIds = new ArrayList<>();
                try (PreparedStatement ps = c.prepareStatement(sql)) {
                    ps.setString(1, userId);
                    try (ResultSet rs = ps.executeQuery()) {
                        while (rs.next()) {
                            Map<String, Object> item = new LinkedHashMap<>();
                            item.put("productId", rs.getLong("product_id"));
                            item.put("productName", rs.getString("name"));
                            item.put("stock", rs.getInt("stock"));
                            notifications.add(item);
                            alertIds.add(rs.getLong("alert_id"));
                        }
                    }
                }
                try (PreparedStatement update = c.prepareStatement(
                        "UPDATE restock_alerts SET is_active=FALSE,notified_at=CURRENT_TIMESTAMP WHERE id=?")) {
                    for (Long alertId : alertIds) {
                        update.setLong(1, alertId);
                        update.addBatch();
                    }
                    if (!alertIds.isEmpty()) update.executeBatch();
                }
                c.commit();
                return notifications;
            } catch (Exception ex) {
                c.rollback();
                if (ex instanceof SQLException sqlEx) throw sqlEx;
                if (ex instanceof RuntimeException runtime) throw runtime;
                throw new SQLException(ex);
            } finally {
                c.setAutoCommit(true);
            }
        }
    }
}
