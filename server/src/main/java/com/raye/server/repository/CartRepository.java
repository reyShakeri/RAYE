package com.raye.server.repository;

import com.raye.server.db.Database;
import com.raye.server.protocol.ApiException;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/** Persistent, per-user cart stored in MySQL. Product prices and stock are always read from products. */
public final class CartRepository {
    private final Database database;

    public CartRepository(Database database) {
        this.database = database;
    }

    public List<Map<String, Object>> list(String userId) throws SQLException {
        String sql = "SELECT p.id,p.name,p.seller,p.category,p.price,p.discount_price,p.rating,p.rating_count,"
                + "p.sold_count,p.stock,p.is_active,p.image_path,p.description,ci.quantity "
                + "FROM cart_items ci JOIN products p ON p.id=ci.product_id "
                + "WHERE ci.user_id=? ORDER BY ci.updated_at DESC, p.id";
        try (Connection c = database.open(); PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, userId);
            try (ResultSet rs = ps.executeQuery()) {
                List<Map<String, Object>> items = new ArrayList<>();
                while (rs.next()) items.add(toProductMap(rs));
                return items;
            }
        }
    }

    public List<Map<String, Object>> add(String userId, long productId, int quantity) throws SQLException {
        if (quantity < 1 || quantity > 99) throw new ApiException("INVALID_QUANTITY", "Quantity must be between 1 and 99.");
        try (Connection c = database.open()) {
            c.setAutoCommit(false);
            try {
                int stock = lockActiveProduct(c, productId);
                int existing = currentQuantity(c, userId, productId);
                int next = existing + quantity;
                if (stock <= 0) throw new ApiException("OUT_OF_STOCK", "This product is currently out of stock.");
                if (next > stock) throw new ApiException("INSUFFICIENT_STOCK", "The requested quantity exceeds the available stock.");
                if (existing == 0) {
                    try (PreparedStatement ps = c.prepareStatement(
                            "INSERT INTO cart_items(user_id,product_id,quantity) VALUES(?,?,?)")) {
                        ps.setString(1, userId); ps.setLong(2, productId); ps.setInt(3, next); ps.executeUpdate();
                    }
                } else {
                    try (PreparedStatement ps = c.prepareStatement(
                            "UPDATE cart_items SET quantity=?,updated_at=CURRENT_TIMESTAMP WHERE user_id=? AND product_id=?")) {
                        ps.setInt(1, next); ps.setString(2, userId); ps.setLong(3, productId); ps.executeUpdate();
                    }
                }
                c.commit();
            } catch (SQLException | RuntimeException ex) {
                rollback(c, ex);
                throw ex;
            }
        }
        return list(userId);
    }

    public List<Map<String, Object>> updateQuantity(String userId, long productId, int quantity) throws SQLException {
        if (quantity < 1 || quantity > 99) throw new ApiException("INVALID_QUANTITY", "Quantity must be between 1 and 99.");
        try (Connection c = database.open()) {
            c.setAutoCommit(false);
            try {
                int stock = lockActiveProduct(c, productId);
                int existing = currentQuantity(c, userId, productId);
                if (existing == 0) throw new ApiException("CART_ITEM_NOT_FOUND", "This product is not in your cart.");
                if (stock <= 0) throw new ApiException("OUT_OF_STOCK", "This product is currently out of stock.");
                if (quantity > stock) throw new ApiException("INSUFFICIENT_STOCK", "The requested quantity exceeds the available stock.");
                try (PreparedStatement ps = c.prepareStatement(
                        "UPDATE cart_items SET quantity=?,updated_at=CURRENT_TIMESTAMP WHERE user_id=? AND product_id=?")) {
                    ps.setInt(1, quantity); ps.setString(2, userId); ps.setLong(3, productId);
                    ps.executeUpdate();
                }
                c.commit();
            } catch (SQLException | RuntimeException ex) {
                rollback(c, ex);
                throw ex;
            }
        }
        return list(userId);
    }

    public List<Map<String, Object>> remove(String userId, long productId) throws SQLException {
        try (Connection c = database.open(); PreparedStatement ps = c.prepareStatement(
                "DELETE FROM cart_items WHERE user_id=? AND product_id=?")) {
            ps.setString(1, userId); ps.setLong(2, productId); ps.executeUpdate();
        }
        return list(userId);
    }

    public List<Map<String, Object>> clear(String userId) throws SQLException {
        try (Connection c = database.open(); PreparedStatement ps = c.prepareStatement(
                "DELETE FROM cart_items WHERE user_id=?")) {
            ps.setString(1, userId); ps.executeUpdate();
        }
        return List.of();
    }

    private static int lockActiveProduct(Connection c, long productId) throws SQLException {
        try (PreparedStatement ps = c.prepareStatement(
                "SELECT stock FROM products WHERE id=? AND is_active=1 FOR UPDATE")) {
            ps.setLong(1, productId);
            try (ResultSet rs = ps.executeQuery()) {
                if (!rs.next()) throw new ApiException("PRODUCT_NOT_FOUND", "This product is unavailable.");
                return rs.getInt("stock");
            }
        }
    }

    private static int currentQuantity(Connection c, String userId, long productId) throws SQLException {
        try (PreparedStatement ps = c.prepareStatement(
                "SELECT quantity FROM cart_items WHERE user_id=? AND product_id=? FOR UPDATE")) {
            ps.setString(1, userId); ps.setLong(2, productId);
            try (ResultSet rs = ps.executeQuery()) { return rs.next() ? rs.getInt(1) : 0; }
        }
    }

    private static Map<String, Object> toProductMap(ResultSet rs) throws SQLException {
        Map<String, Object> item = new LinkedHashMap<>();
        item.put("id", rs.getLong("id"));
        item.put("name", rs.getString("name"));
        item.put("brand", rs.getString("seller"));
        item.put("seller", rs.getString("seller"));
        item.put("category", rs.getString("category"));
        BigDecimal price = rs.getBigDecimal("price");
        BigDecimal discount = rs.getBigDecimal("discount_price");
        if (discount == null) discount = price;
        item.put("price", price);
        item.put("disPrice", discount);
        item.put("offPercentage", discount.signum() > 0 && discount.compareTo(price) < 0
                ? price.subtract(discount).multiply(BigDecimal.valueOf(100)).divide(price, 0, RoundingMode.HALF_UP).intValue()
                : 0);
        item.put("rating", rs.getBigDecimal("rating"));
        item.put("ratingCount", rs.getInt("rating_count"));
        item.put("sold", rs.getInt("sold_count"));
        item.put("stock", rs.getBoolean("is_active") ? rs.getInt("stock") : 0);
        item.put("imageUrl", rs.getString("image_path"));
        item.put("description", rs.getString("description"));
        item.put("quantity", rs.getInt("quantity"));
        return item;
    }

    private static void rollback(Connection c, Exception original) {
        try { c.rollback(); } catch (SQLException rollbackError) { original.addSuppressed(rollbackError); }
    }
}
