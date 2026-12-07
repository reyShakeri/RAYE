package com.raye.server.protocol;

import java.math.BigDecimal;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

public final class JsonSelfTest {
    public static void main(String[] args) {
        Map<String, Object> original = new LinkedHashMap<>();
        original.put("message", "RAYE \"shop\" — فارسی");
        original.put("count", 36);
        original.put("price", new BigDecimal("18.50"));
        original.put("active", true);
        original.put("items", List.of(Map.of("id", 1, "name", "Lip Glow"), "line\nbreak", nullValue()));
        String encoded = Json.stringify(original);
        Map<String, Object> decoded = Json.parseObject(encoded);
        check("RAYE \"shop\" — فارسی".equals(decoded.get("message")), "Unicode and escaped quote round-trip");
        check(((Number) decoded.get("count")).longValue() == 36L, "integer round-trip");
        check(decoded.get("price") instanceof BigDecimal, "decimal round-trip");
        check(Boolean.TRUE.equals(decoded.get("active")), "boolean round-trip");
        check(Json.parse("[1,2,3]") instanceof List<?>, "array parsing");
        expectFailure("{bad json}");
        System.out.println("JsonSelfTest: all checks passed.");
    }

    private static Object nullValue() { return "null-safe-array-marker"; }
    private static void check(boolean condition, String name) {
        if (!condition) throw new AssertionError("Failed: " + name);
    }
    private static void expectFailure(String value) {
        try { Json.parse(value); throw new AssertionError("Malformed JSON should fail."); }
        catch (IllegalArgumentException expected) { /* expected */ }
    }
}
