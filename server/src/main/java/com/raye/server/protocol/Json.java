package com.raye.server.protocol;

import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/** Small JSON codec used to keep the socket protocol dependency-light. */
public final class Json {
    private Json() {}

    public static Object parse(String source) {
        if (source == null) throw new IllegalArgumentException("JSON input is null.");
        Parser parser = new Parser(source);
        Object value = parser.readValue();
        parser.skipWhitespace();
        if (!parser.isAtEnd()) throw parser.error("Unexpected characters after JSON value.");
        return value;
    }

    @SuppressWarnings("unchecked")
    public static Map<String, Object> parseObject(String source) {
        Object value = parse(source);
        if (!(value instanceof Map<?, ?>)) throw new IllegalArgumentException("Expected a JSON object.");
        return (Map<String, Object>) value;
    }

    public static String stringify(Object value) {
        StringBuilder out = new StringBuilder();
        writeValue(out, value);
        return out.toString();
    }

    private static void writeValue(StringBuilder out, Object value) {
        if (value == null) out.append("null");
        else if (value instanceof String text) writeString(out, text);
        else if (value instanceof Number || value instanceof Boolean) out.append(value);
        else if (value instanceof Map<?, ?> map) {
            out.append('{');
            boolean first = true;
            for (Map.Entry<?, ?> entry : map.entrySet()) {
                if (!first) out.append(',');
                first = false;
                writeString(out, String.valueOf(entry.getKey()));
                out.append(':');
                writeValue(out, entry.getValue());
            }
            out.append('}');
        } else if (value instanceof Iterable<?> iterable) {
            out.append('[');
            boolean first = true;
            for (Object item : iterable) {
                if (!first) out.append(',');
                first = false;
                writeValue(out, item);
            }
            out.append(']');
        } else if (value.getClass().isArray()) {
            out.append('[');
            int length = java.lang.reflect.Array.getLength(value);
            for (int i = 0; i < length; i++) {
                if (i > 0) out.append(',');
                writeValue(out, java.lang.reflect.Array.get(value, i));
            }
            out.append(']');
        } else writeString(out, value.toString());
    }

    private static void writeString(StringBuilder out, String value) {
        out.append('"');
        for (int i = 0; i < value.length(); i++) {
            char c = value.charAt(i);
            switch (c) {
                case '"' -> out.append("\\\"");
                case '\\' -> out.append("\\\\");
                case '\b' -> out.append("\\b");
                case '\f' -> out.append("\\f");
                case '\n' -> out.append("\\n");
                case '\r' -> out.append("\\r");
                case '\t' -> out.append("\\t");
                default -> { if (c < 0x20) out.append(String.format("\\u%04x", (int) c)); else out.append(c); }
            }
        }
        out.append('"');
    }

    private static final class Parser {
        private final String input;
        private int index;
        private Parser(String input) { this.input = input; }
        private boolean isAtEnd() { return index >= input.length(); }
        private void skipWhitespace() { while (!isAtEnd() && Character.isWhitespace(input.charAt(index))) index++; }
        private IllegalArgumentException error(String message) { return new IllegalArgumentException(message + " At character " + index + "."); }

        private Object readValue() {
            skipWhitespace();
            if (isAtEnd()) throw error("Unexpected end of JSON input.");
            return switch (input.charAt(index)) {
                case '{' -> readObject();
                case '[' -> readArray();
                case '"' -> readString();
                case 't' -> readLiteral("true", Boolean.TRUE);
                case 'f' -> readLiteral("false", Boolean.FALSE);
                case 'n' -> readLiteral("null", null);
                default -> readNumber();
            };
        }

        private Map<String, Object> readObject() {
            index++;
            Map<String, Object> result = new LinkedHashMap<>();
            skipWhitespace();
            if (consume('}')) return result;
            while (true) {
                skipWhitespace();
                if (isAtEnd() || input.charAt(index) != '"') throw error("Expected an object key.");
                String key = readString();
                skipWhitespace();
                if (!consume(':')) throw error("Expected ':' after object key.");
                result.put(key, readValue());
                skipWhitespace();
                if (consume('}')) return result;
                if (!consume(',')) throw error("Expected ',' or '}' in object.");
            }
        }

        private List<Object> readArray() {
            index++;
            List<Object> result = new ArrayList<>();
            skipWhitespace();
            if (consume(']')) return result;
            while (true) {
                result.add(readValue());
                skipWhitespace();
                if (consume(']')) return result;
                if (!consume(',')) throw error("Expected ',' or ']' in array.");
            }
        }

        private String readString() {
            if (!consume('"')) throw error("Expected string.");
            StringBuilder result = new StringBuilder();
            while (!isAtEnd()) {
                char c = input.charAt(index++);
                if (c == '"') return result.toString();
                if (c != '\\') {
                    if (c < 0x20) throw error("Unescaped control character in string.");
                    result.append(c);
                    continue;
                }
                if (isAtEnd()) throw error("Incomplete escape sequence.");
                char escaped = input.charAt(index++);
                switch (escaped) {
                    case '"', '\\', '/' -> result.append(escaped);
                    case 'b' -> result.append('\b');
                    case 'f' -> result.append('\f');
                    case 'n' -> result.append('\n');
                    case 'r' -> result.append('\r');
                    case 't' -> result.append('\t');
                    case 'u' -> {
                        if (index + 4 > input.length()) throw error("Incomplete unicode escape.");
                        String hex = input.substring(index, index + 4);
                        try { result.append((char) Integer.parseInt(hex, 16)); }
                        catch (NumberFormatException ex) { throw error("Invalid unicode escape."); }
                        index += 4;
                    }
                    default -> throw error("Invalid escape sequence.");
                }
            }
            throw error("Unterminated string.");
        }

        private Object readNumber() {
            int start = index;
            if (consume('-')) { /* sign */ }
            if (consume('0')) { /* leading zero */ }
            else {
                if (isAtEnd() || !Character.isDigit(input.charAt(index))) throw error("Invalid JSON value.");
                while (!isAtEnd() && Character.isDigit(input.charAt(index))) index++;
            }
            if (consume('.')) {
                if (isAtEnd() || !Character.isDigit(input.charAt(index))) throw error("Invalid number fraction.");
                while (!isAtEnd() && Character.isDigit(input.charAt(index))) index++;
            }
            if (!isAtEnd() && (input.charAt(index) == 'e' || input.charAt(index) == 'E')) {
                index++;
                if (!isAtEnd() && (input.charAt(index) == '+' || input.charAt(index) == '-')) index++;
                if (isAtEnd() || !Character.isDigit(input.charAt(index))) throw error("Invalid number exponent.");
                while (!isAtEnd() && Character.isDigit(input.charAt(index))) index++;
            }
            String raw = input.substring(start, index);
            try {
                if (!raw.contains(".") && !raw.contains("e") && !raw.contains("E")) return Long.parseLong(raw);
                return new BigDecimal(raw);
            } catch (NumberFormatException ex) { throw error("Invalid number."); }
        }

        private Object readLiteral(String literal, Object value) {
            if (!input.startsWith(literal, index)) throw error("Invalid literal.");
            index += literal.length();
            return value;
        }

        private boolean consume(char expected) {
            if (!isAtEnd() && input.charAt(index) == expected) { index++; return true; }
            return false;
        }
    }
}
