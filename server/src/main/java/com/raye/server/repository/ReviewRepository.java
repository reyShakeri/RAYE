package com.raye.server.repository;

import com.raye.server.db.Database;
import com.raye.server.protocol.ApiException;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.sql.Types;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

public final class ReviewRepository {
    private final Database database;

    public ReviewRepository(Database database) {
        this.database = database;
    }

    public List<Map<String, Object>> list(long productId, String sort) throws SQLException {
        return list(productId, sort, null);
    }

    public List<Map<String, Object>> list(long productId, String sort, String userId)
            throws SQLException {
        String order = switch (sort == null ? "newest" : sort.toLowerCase()) {
            case "most_liked", "most_helpful" -> "r.like_count DESC, r.created_at DESC";
            case "most_disliked" -> "r.dislike_count DESC, r.created_at DESC";
            case "highest_rating" -> "r.rating DESC, r.created_at DESC";
            default -> "r.created_at DESC";
        };
        String sql = "SELECT r.id,r.user_name,r.comment,r.rating,r.like_count,"
                + "r.dislike_count,r.created_at,v.vote_type AS user_vote "
                + "FROM product_reviews r LEFT JOIN review_votes v "
                + "ON v.review_id=r.id AND v.user_id=? WHERE r.product_id=? ORDER BY " + order;
        try (Connection c = database.open(); PreparedStatement ps = c.prepareStatement(sql)) {
            if (userId == null || userId.isBlank()) {
                ps.setNull(1, Types.CHAR);
            } else {
                ps.setString(1, userId);
            }
            ps.setLong(2, productId);
            try (ResultSet rs = ps.executeQuery()) {
                List<Map<String, Object>> result = new ArrayList<>();
                while (rs.next()) {
                    Map<String, Object> row = new LinkedHashMap<>();
                    row.put("id", rs.getLong("id"));
                    row.put("user", rs.getString("user_name"));
                    row.put("comment", rs.getString("comment"));
                    int rating = rs.getInt("rating");
                    row.put("rating", rs.wasNull() ? null : rating);
                    row.put("likes", rs.getInt("like_count"));
                    row.put("dislikes", rs.getInt("dislike_count"));
                    row.put("userVote", rs.getString("user_vote"));
                    row.put("createdAt", rs.getTimestamp("created_at").toInstant().toString());
                    result.add(row);
                }
                return result;
            }
        }
    }

    public Map<String, Object> add(long productId, String userId, String username,
                                   String comment, Integer rating) throws SQLException {
        if (comment == null || comment.isBlank()) {
            throw new ApiException("INVALID_REVIEW", "Review text cannot be empty.");
        }
        if (rating != null && (rating < 0 || rating > 5)) {
            throw new ApiException("INVALID_RATING", "Rating must be between 0 and 5.");
        }
        String sql = "INSERT INTO product_reviews(product_id,user_id,user_name,comment,rating) VALUES(?,?,?,?,?)";
        try (Connection c = database.open()) {
            c.setAutoCommit(false);
            try (PreparedStatement ps = c.prepareStatement(sql, Statement.RETURN_GENERATED_KEYS)) {
                ps.setLong(1, productId);
                ps.setString(2, userId);
                ps.setString(3, username);
                ps.setString(4, comment.trim());
                if (rating == null) ps.setNull(5, Types.INTEGER); else ps.setInt(5, rating);
                ps.executeUpdate();
                long id;
                try (ResultSet keys = ps.getGeneratedKeys()) {
                    if (!keys.next()) throw new SQLException("Review ID was not generated.");
                    id = keys.getLong(1);
                }
                if (rating != null) {
                    try (PreparedStatement update = c.prepareStatement(
                            "UPDATE products SET rating=((rating*rating_count)+?)/(rating_count+1),"
                                    + "rating_count=rating_count+1 WHERE id=?")) {
                        update.setInt(1, rating);
                        update.setLong(2, productId);
                        if (update.executeUpdate() == 0) {
                            throw new ApiException("PRODUCT_NOT_FOUND", "Product does not exist.");
                        }
                    }
                }
                c.commit();
                Map<String, Object> result = new LinkedHashMap<>();
                result.put("id", id);
                result.put("user", username);
                result.put("comment", comment.trim());
                result.put("rating", rating);
                result.put("likes", 0);
                result.put("dislikes", 0);
                result.put("userVote", null);
                return result;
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

    /** A repeated vote is toggled off when the client sends NONE. */
    public Map<String, Object> vote(long reviewId, String userId, String vote)
            throws SQLException {
        String normalized = vote == null ? "" : vote.trim().toUpperCase();
        if (!normalized.equals("LIKE") && !normalized.equals("DISLIKE")
                && !normalized.equals("NONE")) {
            throw new ApiException("INVALID_VOTE", "Vote must be LIKE, DISLIKE or NONE.");
        }
        try (Connection c = database.open()) {
            c.setAutoCommit(false);
            try {
                String oldVote = null;
                try (PreparedStatement select = c.prepareStatement(
                        "SELECT vote_type FROM review_votes WHERE review_id=? AND user_id=? FOR UPDATE")) {
                    select.setLong(1, reviewId);
                    select.setString(2, userId);
                    try (ResultSet rs = select.executeQuery()) {
                        if (rs.next()) oldVote = rs.getString(1);
                    }
                }

                if (normalized.equals(oldVote) || (normalized.equals("NONE") && oldVote == null)) {
                    c.commit();
                    return Map.of("reviewId", reviewId, "vote", oldVote == null ? "NONE" : oldVote,
                            "changed", false);
                }

                if (normalized.equals("NONE")) {
                    try (PreparedStatement delete = c.prepareStatement(
                            "DELETE FROM review_votes WHERE review_id=? AND user_id=?")) {
                        delete.setLong(1, reviewId);
                        delete.setString(2, userId);
                        delete.executeUpdate();
                    }
                } else if (oldVote == null) {
                    try (PreparedStatement insert = c.prepareStatement(
                            "INSERT INTO review_votes(review_id,user_id,vote_type) VALUES(?,?,?)")) {
                        insert.setLong(1, reviewId);
                        insert.setString(2, userId);
                        insert.setString(3, normalized);
                        insert.executeUpdate();
                    }
                } else {
                    try (PreparedStatement update = c.prepareStatement(
                            "UPDATE review_votes SET vote_type=? WHERE review_id=? AND user_id=?")) {
                        update.setString(1, normalized);
                        update.setLong(2, reviewId);
                        update.setString(3, userId);
                        update.executeUpdate();
                    }
                }

                int likeDelta = (normalized.equals("LIKE") ? 1 : 0)
                        - ("LIKE".equals(oldVote) ? 1 : 0);
                int dislikeDelta = (normalized.equals("DISLIKE") ? 1 : 0)
                        - ("DISLIKE".equals(oldVote) ? 1 : 0);
                try (PreparedStatement update = c.prepareStatement(
                        "UPDATE product_reviews SET like_count=GREATEST(0,like_count+?),"
                                + "dislike_count=GREATEST(0,dislike_count+?) WHERE id=?")) {
                    update.setInt(1, likeDelta);
                    update.setInt(2, dislikeDelta);
                    update.setLong(3, reviewId);
                    if (update.executeUpdate() == 0) {
                        throw new ApiException("REVIEW_NOT_FOUND", "Review does not exist.");
                    }
                }
                c.commit();
                return Map.of("reviewId", reviewId, "vote", normalized, "changed", true);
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
