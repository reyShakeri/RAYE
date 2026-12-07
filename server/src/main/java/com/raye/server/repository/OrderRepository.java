package com.raye.server.repository;

import com.raye.server.db.Database;
import com.raye.server.protocol.ApiException;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/** Performs checkout as one MySQL transaction and exposes durable order history. */
public final class OrderRepository {
    private static final BigDecimal STANDARD_SHIPPING_FEE = new BigDecimal("20.00");
    private final Database database;

    public OrderRepository(Database database) {
        this.database = database;
    }

    public Map<String, Object> checkout(String userId, Map<String, Object> payload, boolean premium) throws SQLException {
        String checkoutId = required(payload, "checkoutId");
        if (!checkoutId.matches("[A-Fa-f0-9]{32}")) {
            throw new ApiException("INVALID_CHECKOUT_ID", "The checkout reference is invalid. Please try again.");
        }
        String orderCode = "R-" + checkoutId.toUpperCase();
        String address = required(payload, "shippingAddress");
        if (address.length() < 8 || address.length() > 1000) {
            throw new ApiException("INVALID_ADDRESS", "Enter a complete delivery address.");
        }
        String cardNumber = required(payload, "cardNumber");
        if (!isValidCardNumber(cardNumber)) {
            throw new ApiException("INVALID_CARD", "Enter a valid 16-digit demo card number.");
        }

        try (Connection c = database.open()) {
            c.setAutoCommit(false);
            try {
                Long existingOrderId = findOrderIdByCode(c, orderCode, userId);
                if (existingOrderId != null) {
                    c.commit();
                    return readOrder(c, existingOrderId);
                }

                List<OrderLine> lines = lockCartLines(c, userId);
                if (lines.isEmpty()) {
                    // A concurrent retry may have completed and cleared the cart after our first idempotency check.
                    existingOrderId = findOrderIdByCode(c, orderCode, userId);
                    if (existingOrderId != null) {
                        c.commit();
                        return readOrder(c, existingOrderId);
                    }
                    throw new ApiException("CART_EMPTY", "Your cart is empty.");
                }

                BigDecimal subtotal = BigDecimal.ZERO.setScale(2, RoundingMode.HALF_UP);
                for (OrderLine line : lines) {
                    if (line.quantity < 1) throw new ApiException("INVALID_QUANTITY", "Cart contains an invalid quantity.");
                    if (line.stock < line.quantity) {
                        throw new ApiException("INSUFFICIENT_STOCK", "Not enough stock for " + line.name + ". Please review your cart.");
                    }
                    line.unitPrice = effectivePrice(line.price, line.discountPrice);
                    line.lineTotal = line.unitPrice.multiply(BigDecimal.valueOf(line.quantity)).setScale(2, RoundingMode.HALF_UP);
                    subtotal = subtotal.add(line.lineTotal);
                }

                BigDecimal shipping = premium ? BigDecimal.ZERO.setScale(2) : STANDARD_SHIPPING_FEE;
                BigDecimal total = subtotal.add(shipping).setScale(2, RoundingMode.HALF_UP);
                BigDecimal expectedTotal;
                try {
                    expectedTotal = new BigDecimal(required(payload, "expectedTotal")).setScale(2, RoundingMode.HALF_UP);
                } catch (NumberFormatException ex) {
                    throw new ApiException("INVALID_TOTAL", "The checkout total is invalid. Refresh your cart and try again.");
                }
                if (expectedTotal.compareTo(total) != 0) {
                    throw new ApiException("PRICE_CHANGED", "Product prices or shipping have changed. Your cart has been refreshed; review the new total and try again.");
                }
                long orderId = insertOrder(c, orderCode, userId, subtotal, shipping, total, address);
                insertOrderLines(c, orderId, lines);
                decrementInventory(c, lines);
                insertTransaction(c, "TX-" + checkoutId.toUpperCase(), orderId, userId, total, cardNumber.substring(cardNumber.length() - 4));
                clearCart(c, userId);
                c.commit();
                return readOrder(c, orderId);
            } catch (SQLException | RuntimeException ex) {
                try { c.rollback(); } catch (SQLException rollbackError) { ex.addSuppressed(rollbackError); }
                throw ex;
            }
        }
    }

    public List<Map<String, Object>> listForUser(String userId) throws SQLException {
        String sql = "SELECT id FROM orders WHERE user_id=? ORDER BY created_at DESC,id DESC";
        try (Connection c = database.open(); PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, userId);
            try (ResultSet rs = ps.executeQuery()) {
                List<Long> ids = new ArrayList<>();
                while (rs.next()) ids.add(rs.getLong(1));
                List<Map<String, Object>> result = new ArrayList<>();
                for (Long id : ids) result.add(readOrder(c, id));
                return result;
            }
        }
    }

    private static List<OrderLine> lockCartLines(Connection c, String userId) throws SQLException {
        String sql = "SELECT p.id,p.name,p.price,p.discount_price,p.stock,p.is_active,ci.quantity "
                + "FROM cart_items ci JOIN products p ON p.id=ci.product_id "
                + "WHERE ci.user_id=? ORDER BY p.id FOR UPDATE";
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, userId);
            try (ResultSet rs = ps.executeQuery()) {
                List<OrderLine> lines = new ArrayList<>();
                while (rs.next()) {
                    if (!rs.getBoolean("is_active")) {
                        throw new ApiException("PRODUCT_UNAVAILABLE", "A product in your cart is no longer available.");
                    }
                    OrderLine line = new OrderLine();
                    line.productId = rs.getLong("id");
                    line.name = rs.getString("name");
                    line.price = rs.getBigDecimal("price");
                    line.discountPrice = rs.getBigDecimal("discount_price");
                    line.stock = rs.getInt("stock");
                    line.quantity = rs.getInt("quantity");
                    lines.add(line);
                }
                return lines;
            }
        }
    }

    private static long insertOrder(Connection c, String code, String userId, BigDecimal subtotal,
                                     BigDecimal shipping, BigDecimal total, String address) throws SQLException {
        String sql = "INSERT INTO orders(order_code,user_id,status,subtotal,shipping_fee,total,shipping_address) "
                + "VALUES(?,?,'PAID',?,?,?,?)";
        try (PreparedStatement ps = c.prepareStatement(sql, Statement.RETURN_GENERATED_KEYS)) {
            ps.setString(1, code); ps.setString(2, userId); ps.setBigDecimal(3, subtotal);
            ps.setBigDecimal(4, shipping); ps.setBigDecimal(5, total); ps.setString(6, address);
            ps.executeUpdate();
            try (ResultSet keys = ps.getGeneratedKeys()) {
                if (!keys.next()) throw new SQLException("MySQL did not return the new order ID.");
                return keys.getLong(1);
            }
        }
    }

    private static void insertOrderLines(Connection c, long orderId, List<OrderLine> lines) throws SQLException {
        String sql = "INSERT INTO order_items(order_id,product_id,product_name_snapshot,unit_price,quantity,line_total) VALUES(?,?,?,?,?,?)";
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            for (OrderLine line : lines) {
                ps.setLong(1, orderId); ps.setLong(2, line.productId); ps.setString(3, line.name);
                ps.setBigDecimal(4, line.unitPrice); ps.setInt(5, line.quantity); ps.setBigDecimal(6, line.lineTotal);
                ps.addBatch();
            }
            ps.executeBatch();
        }
    }

    private static void decrementInventory(Connection c, List<OrderLine> lines) throws SQLException {
        String sql = "UPDATE products SET stock=stock-?,sold_count=sold_count+? WHERE id=? AND is_active=1 AND stock>=?";
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            for (OrderLine line : lines) {
                ps.setInt(1, line.quantity); ps.setInt(2, line.quantity); ps.setLong(3, line.productId); ps.setInt(4, line.quantity);
                if (ps.executeUpdate() != 1) {
                    throw new ApiException("INSUFFICIENT_STOCK", "Stock changed during checkout. Please review your cart.");
                }
            }
        }
    }

    private static void insertTransaction(Connection c, String reference, long orderId, String userId,
                                          BigDecimal amount, String lastFour) throws SQLException {
        String sql = "INSERT INTO transactions(transaction_ref,order_id,user_id,amount,card_last_four,status) VALUES(?,?,?,?,?,'SUCCESS')";
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, reference); ps.setLong(2, orderId); ps.setString(3, userId);
            ps.setBigDecimal(4, amount); ps.setString(5, lastFour); ps.executeUpdate();
        }
    }

    private static void clearCart(Connection c, String userId) throws SQLException {
        try (PreparedStatement ps = c.prepareStatement("DELETE FROM cart_items WHERE user_id=?")) {
            ps.setString(1, userId); ps.executeUpdate();
        }
    }

    private static Long findOrderIdByCode(Connection c, String code, String userId) throws SQLException {
        // Locking read is a current read under InnoDB REPEATABLE READ. This
        // makes concurrent retries observe the first committed order instead
        // of a stale transaction snapshot.
        try (PreparedStatement ps = c.prepareStatement("SELECT id FROM orders WHERE order_code=? AND user_id=? FOR UPDATE")) {
            ps.setString(1, code); ps.setString(2, userId);
            try (ResultSet rs = ps.executeQuery()) { return rs.next() ? rs.getLong(1) : null; }
        }
    }

    private static Map<String, Object> readOrder(Connection c, long orderId) throws SQLException {
        String sql = "SELECT id,order_code,status,subtotal,shipping_fee,total,shipping_address,created_at FROM orders WHERE id=?";
        Map<String, Object> order = new LinkedHashMap<>();
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setLong(1, orderId);
            try (ResultSet rs = ps.executeQuery()) {
                if (!rs.next()) throw new SQLException("Order " + orderId + " was not found after checkout.");
                order.put("orderId", rs.getLong("id"));
                order.put("id", rs.getString("order_code"));
                order.put("status", rs.getString("status"));
                order.put("subtotal", rs.getBigDecimal("subtotal"));
                order.put("shippingFee", rs.getBigDecimal("shipping_fee"));
                order.put("total", rs.getBigDecimal("total"));
                order.put("shippingAddress", rs.getString("shipping_address"));
                Timestamp created = rs.getTimestamp("created_at");
                order.put("createdAt", created == null ? Instant.now().toString() : created.toInstant().toString());
            }
        }
        String itemsSql = "SELECT product_id,product_name_snapshot,unit_price,quantity,line_total FROM order_items WHERE order_id=? ORDER BY id";
        try (PreparedStatement ps = c.prepareStatement(itemsSql)) {
            ps.setLong(1, orderId);
            try (ResultSet rs = ps.executeQuery()) {
                List<Map<String, Object>> items = new ArrayList<>();
                while (rs.next()) {
                    Map<String, Object> item = new LinkedHashMap<>();
                    item.put("productId", rs.getLong("product_id"));
                    item.put("name", rs.getString("product_name_snapshot"));
                    item.put("unitPrice", rs.getBigDecimal("unit_price"));
                    item.put("quantity", rs.getInt("quantity"));
                    item.put("lineTotal", rs.getBigDecimal("line_total"));
                    items.add(item);
                }
                order.put("items", items);
            }
        }
        return order;
    }

    static BigDecimal effectivePrice(BigDecimal price, BigDecimal discountPrice) {
        if (price == null) throw new IllegalArgumentException("Product price is missing.");
        if (discountPrice != null && discountPrice.signum() > 0 && discountPrice.compareTo(price) < 0) return discountPrice;
        return price;
    }

    static boolean isValidCardNumber(String value) {
        if (value == null || !value.matches("\\d{16}")) return false;
        int sum = 0;
        boolean doubleDigit = false;
        for (int i = value.length() - 1; i >= 0; i--) {
            int digit = value.charAt(i) - '0';
            if (doubleDigit) { digit *= 2; if (digit > 9) digit -= 9; }
            sum += digit;
            doubleDigit = !doubleDigit;
        }
        return sum % 10 == 0;
    }

    private static String required(Map<String, Object> payload, String key) {
        Object value = payload.get(key);
        if (value == null || String.valueOf(value).isBlank()) throw new ApiException("MISSING_FIELD", "Missing required field: " + key);
        return String.valueOf(value).trim();
    }

    private static final class OrderLine {
        long productId;
        String name;
        BigDecimal price;
        BigDecimal discountPrice;
        BigDecimal unitPrice;
        BigDecimal lineTotal;
        int quantity;
        int stock;
    }
}
