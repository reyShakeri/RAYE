package com.raye.server.repository;

import com.raye.server.db.Database;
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
import java.util.Optional;

public final class ProductRepository {
    private static final String SELECT_COLUMNS = "id,name,seller,category,price,discount_price,discount_percentage,"
            + "rating,rating_count,sold_count,stock,image_path,description";
    private final Database database;
    private final ReviewRepository reviews;

    public ProductRepository(Database database, ReviewRepository reviews) {
        this.database = database; this.reviews = reviews;
    }

    public List<Map<String, Object>> list(String category, String search, String sort, int limit, int offset) throws SQLException {
        StringBuilder sql = new StringBuilder("SELECT ").append(SELECT_COLUMNS).append(" FROM products WHERE is_active=1");
        List<Object> params = new ArrayList<>();
        if (category != null && !category.isBlank()) { sql.append(" AND category=?"); params.add(category.trim()); }
        if (search != null && !search.isBlank()) {
            sql.append(" AND (name LIKE ? OR seller LIKE ? OR description LIKE ?)");
            String pattern = "%" + search.trim() + "%";
            params.add(pattern); params.add(pattern); params.add(pattern);
        }
        sql.append(" ORDER BY ").append(sortClause(sort)).append(" LIMIT ? OFFSET ?");
        params.add(Math.max(1, Math.min(limit, 100))); params.add(Math.max(0, offset));
        try (Connection c = database.open(); PreparedStatement ps = c.prepareStatement(sql.toString())) {
            bind(ps, params);
            try (ResultSet rs = ps.executeQuery()) {
                List<Map<String, Object>> result = new ArrayList<>();
                while (rs.next()) result.add(toMap(rs, false));
                return result;
            }
        }
    }

    public Optional<Map<String, Object>> findById(long id) throws SQLException {
        String sql = "SELECT " + SELECT_COLUMNS + " FROM products WHERE id=? AND is_active=1";
        try (Connection c = database.open(); PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setLong(1, id);
            try (ResultSet rs = ps.executeQuery()) {
                if (!rs.next()) return Optional.empty();
                Map<String, Object> product = toMap(rs, false);
                product.put("reviews", reviews.list(id, "newest"));
                return Optional.of(product);
            }
        }
    }

    public List<Map<String, Object>> categories() throws SQLException {
        try (Connection c = database.open(); PreparedStatement ps = c.prepareStatement(
                "SELECT category,COUNT(*) AS product_count FROM products WHERE is_active=1 GROUP BY category ORDER BY category");
             ResultSet rs = ps.executeQuery()) {
            List<Map<String, Object>> result = new ArrayList<>();
            while (rs.next()) {
                Map<String, Object> item = new LinkedHashMap<>();
                item.put("name", rs.getString("category")); item.put("productCount", rs.getInt("product_count"));
                result.add(item);
            }
            return result;
        }
    }

    public List<Map<String, Object>> topSelling(int limit) throws SQLException {
        return list(null, null, "best_selling", limit, 0);
    }

    public List<Map<String, Object>> deals(int limit) throws SQLException {
        // A valid discount is defined by the sale price being lower than the
        // regular price. discount_percentage is a display/cache column and may
        // be zero or stale when an admin edits only discount_price in Workbench.
        String sql = "SELECT " + SELECT_COLUMNS + " FROM products WHERE is_active=1 "
                + "AND discount_price>0 AND discount_price<price "
                + "ORDER BY ((price-discount_price)/price) DESC LIMIT ?";
        try (Connection c = database.open(); PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setInt(1, Math.max(1, Math.min(limit, 100)));
            try (ResultSet rs = ps.executeQuery()) {
                List<Map<String, Object>> result = new ArrayList<>();
                while (rs.next()) result.add(toMap(rs, false));
                return result;
            }
        }
    }

    private static Map<String, Object> toMap(ResultSet rs, boolean includeReviews) throws SQLException {
        Map<String, Object> item = new LinkedHashMap<>();
        item.put("id", rs.getLong("id"));
        item.put("name", rs.getString("name"));
        item.put("brand", rs.getString("seller"));
        item.put("seller", rs.getString("seller"));
        item.put("category", rs.getString("category"));
        BigDecimal price = rs.getBigDecimal("price");
        item.put("price", price);
        BigDecimal discount = rs.getBigDecimal("discount_price");
        BigDecimal effectiveDiscount = discount == null ? price : discount;
        item.put("disPrice", effectiveDiscount);

        item.put("offPercentage", calculateDiscountPercentage(price, effectiveDiscount));
        item.put("rating", rs.getBigDecimal("rating"));
        item.put("ratingCount", rs.getInt("rating_count"));
        item.put("sold", rs.getInt("sold_count"));
        item.put("stock", rs.getInt("stock"));
        item.put("imageUrl", rs.getString("image_path"));
        item.put("description", rs.getString("description"));
        if (includeReviews) item.put("reviews", List.of());
        return item;
    }


    static int calculateDiscountPercentage(BigDecimal price, BigDecimal discountPrice) {
        if (price == null || discountPrice == null
                || price.compareTo(BigDecimal.ZERO) <= 0
                || discountPrice.compareTo(BigDecimal.ZERO) <= 0
                || discountPrice.compareTo(price) >= 0) {
            return 0;
        }
        return price.subtract(discountPrice)
                .multiply(BigDecimal.valueOf(100))
                .divide(price, 0, RoundingMode.HALF_UP)
                .intValue();
    }

    /** Updates inventory from the local admin console. */
    public void updateStock(long productId, int stock) throws SQLException {
        if (stock < 0) {
            throw new IllegalArgumentException("Stock cannot be negative.");
        }
        try (Connection c = database.open(); PreparedStatement ps = c.prepareStatement(
                "UPDATE products SET stock=? WHERE id=? AND is_active=1")) {
            ps.setInt(1, stock);
            ps.setLong(2, productId);
            if (ps.executeUpdate() == 0) {
                throw new IllegalArgumentException("Active product was not found.");
            }
        }
    }

    private static String sortClause(String sort) {
        if (sort == null) return "id ASC";
        return switch (sort.trim().toLowerCase()) {
            case "price_desc", "highest_price" -> "price DESC";
            case "price_asc", "lowest_price" -> "price ASC";
            case "best_selling", "sold_desc" -> "sold_count DESC";
            case "rating_desc", "highest_rating" -> "rating DESC";
            case "name_asc" -> "name ASC";
            case "discount_desc" -> "discount_percentage DESC";
            default -> "id ASC";
        };
    }

    private static void bind(PreparedStatement ps, List<Object> params) throws SQLException {
        for (int i = 0; i < params.size(); i++) ps.setObject(i + 1, params.get(i));
    }
}
