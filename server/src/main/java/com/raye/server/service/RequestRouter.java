package com.raye.server.service;

import com.raye.server.protocol.ApiException;
import com.raye.server.repository.ProductRepository;
import com.raye.server.repository.CartRepository;
import com.raye.server.repository.OrderRepository;
import com.raye.server.repository.SubscriptionRepository;
import com.raye.server.repository.QuestionRepository;
import com.raye.server.repository.RestockRepository;
import com.raye.server.repository.ReviewRepository;
import java.sql.SQLException;
import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

public final class RequestRouter {
    private final AuthService auth;
    private final ProductRepository products;
    private final ReviewRepository reviews;
    private final QuestionRepository questions;
    private final RestockRepository restock;
    private final CartRepository cart;
    private final OrderRepository orders;
    private final SubscriptionRepository subscriptions;

    public RequestRouter(AuthService auth, ProductRepository products, ReviewRepository reviews,
                         QuestionRepository questions, RestockRepository restock,
                         CartRepository cart, OrderRepository orders, SubscriptionRepository subscriptions) {
        this.auth = auth; this.products = products; this.reviews = reviews; this.questions = questions;
        this.restock = restock; this.cart = cart; this.orders = orders; this.subscriptions = subscriptions;
    }

    /** Backwards-compatible constructor for authentication-only self tests. */
    public RequestRouter(AuthService auth, ProductRepository products, ReviewRepository reviews,
                         QuestionRepository questions, RestockRepository restock) {
        this(auth, products, reviews, questions, restock, null, null, null);
    }

    public Map<String, Object> handle(Map<String, Object> request) {
        Object requestId = request.get("requestId");
        String action = string(request.get("action"));
        String token = nullableString(request.get("token"));
        Map<String, Object> payload = object(request.get("payload"));
        try {
            Object data = dispatch(action, token, payload);
            return success(requestId, data);
        } catch (ApiException ex) {
            return failure(requestId, ex.code(), ex.getMessage());
        } catch (SQLException ex) {
            System.err.println("[DB] " + action + " failed: " + ex.getMessage());
            return failure(requestId, "DATABASE_ERROR", "The server could not complete the database operation.");
        } catch (Exception ex) {
            System.err.println("[SERVER] " + action + " failed: " + ex.getClass().getSimpleName() + ": " + ex.getMessage());
            return failure(requestId, "INTERNAL_ERROR", "An unexpected server error occurred.");
        }
    }

    private Object dispatch(String action, String token, Map<String, Object> p) throws Exception {
        return switch (action) {
            case "health.ping" -> Map.of("server", "RAYE Java Socket Server", "status", "ok", "time", Instant.now().toString());
            case "auth.register" -> auth.register(p);
            case "auth.login" -> auth.login(p);
            case "auth.requestPasswordReset" -> auth.requestPasswordReset(p);
            case "auth.resetPassword" -> auth.resetPassword(p);
            case "auth.changePassword" -> auth.changePassword(token, p);
            case "auth.verifyPaymentPin" -> Map.of(
                    "valid", auth.verifyPaymentPin(auth.userIdForToken(token), required(p, "pin")));
            case "auth.logout" -> { auth.logout(token); yield Map.of("message", "Session invalidated."); }
            case "account.profile" -> auth.profile(token);
            case "account.update" -> auth.updateProfile(token, p);
            case "account.address.add" -> auth.addAddress(token, required(p, "address"), boolValue(p.get("makeDefault"), true));
            case "account.address.remove" -> auth.removeAddress(token, required(p, "address"));
            case "account.address.default" -> auth.setDefaultAddress(token, required(p, "address"));
            case "account.saved.list" -> auth.savedProductIds(token, required(p, "collection"));
            case "account.saved.add", "account.saved.remove" -> {
                long productId = longValue(p.get("productId"));
                if (products != null && products.findById(productId).isEmpty()) {
                    throw new ApiException("PRODUCT_NOT_FOUND", "The selected product does not exist.");
                }
                yield auth.updateSavedProduct(token, required(p, "collection"), productId, "account.saved.add".equals(action));
            }
            case "products.list" -> products.list(nullableString(p.get("category")), nullableString(p.get("search")),
                    nullableString(p.get("sort")), intValue(p.get("limit"), 50), intValue(p.get("offset"), 0));
            case "products.search" -> products.list(nullableString(p.get("category")), required(p, "query"),
                    nullableString(p.get("sort")), intValue(p.get("limit"), 50), intValue(p.get("offset"), 0));
            case "products.get" -> products.findById(longValue(p.get("productId")))
                    .orElseThrow(() -> new ApiException("PRODUCT_NOT_FOUND", "Product does not exist."));
            case "products.categories" -> products.categories();
            case "products.topSelling" -> products.topSelling(intValue(p.get("limit"), 10));
            case "products.deals" -> products.deals(intValue(p.get("limit"), 10));
            case "reviews.list" -> reviews.list(
                    longValue(p.get("productId")),
                    nullableString(p.get("sort")),
                    token == null || token.isBlank() ? null : auth.userIdForToken(token));
            case "reviews.add" -> {
                Map<String, Object> user = auth.authenticatedUser(token);
                Integer rating = p.get("rating") == null ? null : intValue(p.get("rating"), 0);
                yield reviews.add(longValue(p.get("productId")), string(user.get("userId")), string(user.get("username")),
                        required(p, "comment"), rating);
            }
            case "reviews.vote" -> {
                String userId = auth.userIdForToken(token);
                yield reviews.vote(longValue(p.get("reviewId")), userId, required(p, "vote"));
            }
            case "questions.ask" -> {
                Map<String, Object> user = auth.authenticatedUser(token);
                yield questions.ask(longValue(p.get("productId")), string(user.get("userId")), string(user.get("username")), required(p, "question"));
            }
            case "questions.list" -> questions.listForProduct(longValue(p.get("productId")));
            case "restock.status" -> restock.status(auth.userIdForToken(token), longValue(p.get("productId")));
            case "restock.subscribe" -> restock.subscribe(auth.userIdForToken(token), longValue(p.get("productId")));
            case "restock.unsubscribe" -> restock.unsubscribe(auth.userIdForToken(token), longValue(p.get("productId")));
            case "restock.notifications" -> restock.consumeAvailableNotifications(auth.userIdForToken(token));
            case "cart.get" -> cart.list(auth.userIdForToken(token));
            case "cart.add" -> cart.add(auth.userIdForToken(token), longValue(p.get("productId")), intValue(p.get("quantity"), 1));
            case "cart.update" -> cart.updateQuantity(auth.userIdForToken(token), longValue(p.get("productId")), intValue(p.get("quantity"), 0));
            case "cart.remove" -> cart.remove(auth.userIdForToken(token), longValue(p.get("productId")));
            case "cart.clear" -> cart.clear(auth.userIdForToken(token));
            case "orders.checkout" -> {
                Map<String, Object> user = auth.authenticatedUser(token);
                String userId = string(user.get("userId"));
                String pin = required(p, "paymentPin");
                if (!auth.verifyPaymentPin(userId, pin)) {
                    throw new ApiException("INVALID_PAYMENT_PIN", "The payment PIN does not match your account password.");
                }
                Map<String, Object> completedOrder = orders.checkout(userId, p, isPremium(user));
                Object rawItems = completedOrder.get("items");
                List<Long> purchasedIds = new java.util.ArrayList<>();
                if (rawItems instanceof Iterable<?> values) {
                    for (Object value : values) {
                        if (value instanceof Map<?, ?> item && item.get("productId") instanceof Number id) {
                            purchasedIds.add(id.longValue());
                        }
                    }
                }
                // The assignment requires purchased product IDs to be mirrored in the user text file.
                auth.recordPurchasedProductIds(userId, purchasedIds);
                yield completedOrder;
            }
            case "orders.list" -> orders.listForUser(auth.userIdForToken(token));
            case "subscriptions.purchase" -> {
                String userId = auth.userIdForToken(token);
                if (!auth.verifyPaymentPin(userId, required(p, "paymentPin"))) {
                    throw new ApiException("INVALID_PAYMENT_PIN", "The payment PIN does not match your account password.");
                }
                if (subscriptions == null) throw new ApiException("SERVICE_UNAVAILABLE", "Subscription payments are not available.");
                yield subscriptions.purchase(userId, p, auth);
            }
            case "subscriptions.status" -> {
                if (subscriptions == null) throw new ApiException("SERVICE_UNAVAILABLE", "Subscription status is not available.");
                yield subscriptions.status(auth.userIdForToken(token));
            }
            case "subscriptions.history" -> {
                if (subscriptions == null) throw new ApiException("SERVICE_UNAVAILABLE", "Subscription history is not available.");
                yield subscriptions.history(auth.userIdForToken(token));
            }
            default -> throw new ApiException("UNKNOWN_ACTION", "Unsupported action: " + action);
        };
    }

    private static boolean isPremium(Map<String, Object> user) {
        if (!"PREMIUM".equalsIgnoreCase(string(user.get("subscriptionType")))) return false;
        String expiry = nullableString(user.get("subscriptionExpiresAt"));
        if (expiry == null || expiry.isBlank()) return true;
        try { return java.time.Instant.parse(expiry).isAfter(java.time.Instant.now()); }
        catch (RuntimeException ex) { return false; }
    }

    private static Map<String, Object> success(Object id, Object data) {
        Map<String, Object> response = new LinkedHashMap<>();
        response.put("requestId", id); response.put("success", true); response.put("data", data); response.put("error", null);
        return response;
    }
    private static Map<String, Object> failure(Object id, String code, String message) {
        Map<String, Object> error = new LinkedHashMap<>(); error.put("code", code); error.put("message", message);
        Map<String, Object> response = new LinkedHashMap<>();
        response.put("requestId", id); response.put("success", false); response.put("data", null); response.put("error", error);
        return response;
    }
    @SuppressWarnings("unchecked") private static Map<String, Object> object(Object value) {
        return value instanceof Map<?, ?> map ? (Map<String, Object>) map : Map.of();
    }
    private static String string(Object value) { return value == null ? "" : String.valueOf(value); }
    private static String nullableString(Object value) { return value == null ? null : String.valueOf(value); }
    private static String required(Map<String, Object> map, String key) {
        String value = string(map.get(key)).trim();
        if (value.isEmpty()) throw new ApiException("MISSING_FIELD", "Missing required field: " + key);
        return value;
    }
    private static int intValue(Object value, int fallback) {
        if (value instanceof Number n) return n.intValue();
        try { return value == null ? fallback : Integer.parseInt(String.valueOf(value)); }
        catch (NumberFormatException ex) { return fallback; }
    }
    private static boolean boolValue(Object value, boolean fallback) {
        if (value instanceof Boolean b) return b;
        if (value == null) return fallback;
        return "true".equalsIgnoreCase(String.valueOf(value)) || "1".equals(String.valueOf(value));
    }
    private static long longValue(Object value) {
        if (value instanceof Number n) return n.longValue();
        try { return Long.parseLong(String.valueOf(value)); }
        catch (NumberFormatException ex) { throw new ApiException("INVALID_ID", "A valid numeric ID is required."); }
    }
}
