package com.raye.server.repository;

import com.raye.server.db.Database;
import com.raye.server.protocol.ApiException;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.Statement;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

public final class QuestionRepository {
    private final Database database;
    public QuestionRepository(Database database) { this.database = database; }

    public Map<String, Object> ask(long productId, String userId, String username, String question) throws SQLException {
        if (question == null || question.isBlank()) throw new ApiException("INVALID_QUESTION", "Question cannot be empty.");
        String sql = "INSERT INTO product_questions(product_id,user_id,user_name,question,status) VALUES(?,?,?,?,'PENDING')";
        try (Connection c = database.open(); PreparedStatement ps = c.prepareStatement(sql, Statement.RETURN_GENERATED_KEYS)) {
            ps.setLong(1, productId); ps.setString(2, userId); ps.setString(3, username); ps.setString(4, question.trim());
            ps.executeUpdate();
            try (ResultSet keys = ps.getGeneratedKeys()) {
                if (!keys.next()) throw new SQLException("Question ID was not generated.");
                Map<String, Object> row = new LinkedHashMap<>();
                row.put("id", keys.getLong(1)); row.put("productId", productId); row.put("user", username);
                row.put("question", question.trim()); row.put("answer", null); row.put("status", "PENDING");
                return row;
            }
        }
    }

    public List<Map<String, Object>> listForProduct(long productId) throws SQLException {
        String sql = "SELECT id,product_id,user_name,question,answer,status,created_at,answered_at FROM product_questions WHERE product_id=? ORDER BY created_at DESC";
        try (Connection c = database.open(); PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setLong(1, productId);
            try (ResultSet rs = ps.executeQuery()) { return mapRows(rs); }
        }
    }

    public List<Map<String, Object>> pending() throws SQLException {
        String sql = "SELECT id,product_id,user_name,question,answer,status,created_at,answered_at FROM product_questions WHERE status='PENDING' ORDER BY created_at ASC";
        try (Connection c = database.open(); PreparedStatement ps = c.prepareStatement(sql); ResultSet rs = ps.executeQuery()) {
            return mapRows(rs);
        }
    }

    public void answer(long id, String answer) throws SQLException {
        if (answer == null || answer.isBlank()) throw new ApiException("INVALID_ANSWER", "Answer cannot be empty.");
        try (Connection c = database.open(); PreparedStatement ps = c.prepareStatement(
                "UPDATE product_questions SET answer=?,status='ANSWERED',answered_at=CURRENT_TIMESTAMP WHERE id=? AND status='PENDING'")) {
            ps.setString(1, answer.trim()); ps.setLong(2, id);
            if (ps.executeUpdate() == 0) throw new ApiException("QUESTION_NOT_FOUND", "Pending question was not found.");
        }
    }

    private static List<Map<String, Object>> mapRows(ResultSet rs) throws SQLException {
        List<Map<String, Object>> result = new ArrayList<>();
        while (rs.next()) {
            Map<String, Object> row = new LinkedHashMap<>();
            row.put("id", rs.getLong("id")); row.put("productId", rs.getLong("product_id"));
            row.put("user", rs.getString("user_name")); row.put("question", rs.getString("question"));
            row.put("answer", rs.getString("answer")); row.put("status", rs.getString("status"));
            row.put("createdAt", rs.getTimestamp("created_at").toInstant().toString());
            var answered = rs.getTimestamp("answered_at");
            row.put("answeredAt", answered == null ? null : answered.toInstant().toString());
            result.add(row);
        }
        return result;
    }
}
