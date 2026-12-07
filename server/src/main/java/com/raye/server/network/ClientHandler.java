package com.raye.server.network;

import com.raye.server.protocol.Json;
import com.raye.server.service.RequestRouter;
import java.io.BufferedReader;
import java.io.BufferedWriter;
import java.io.IOException;
import java.io.InputStreamReader;
import java.io.OutputStreamWriter;
import java.net.Socket;
import java.nio.charset.StandardCharsets;
import java.util.LinkedHashMap;
import java.util.Map;

final class ClientHandler implements Runnable {
    private static final int MAX_REQUEST_CHARS = 1_000_000;
    private final Socket socket;
    private final RequestRouter router;

    ClientHandler(Socket socket, RequestRouter router) { this.socket = socket; this.router = router; }

    @Override public void run() {
        String remote = String.valueOf(socket.getRemoteSocketAddress());
        try (socket;
             BufferedReader reader = new BufferedReader(new InputStreamReader(socket.getInputStream(), StandardCharsets.UTF_8));
             BufferedWriter writer = new BufferedWriter(new OutputStreamWriter(socket.getOutputStream(), StandardCharsets.UTF_8))) {
            socket.setKeepAlive(true);
            String line;
            while ((line = reader.readLine()) != null) {
                if (line.isBlank()) continue;
                Map<String, Object> response;
                if (line.length() > MAX_REQUEST_CHARS) {
                    response = error(null, "REQUEST_TOO_LARGE", "Request exceeds the 1 MB limit.");
                } else {
                    try { response = router.handle(Json.parseObject(line)); }
                    catch (RuntimeException ex) { response = error(null, "INVALID_JSON", "Request must be a valid JSON object."); }
                }
                writer.write(Json.stringify(response));
                writer.write('\n');
                writer.flush();
            }
        } catch (IOException ex) {
            System.out.println("[SOCKET] Client disconnected: " + remote);
        }
    }

    private static Map<String, Object> error(Object requestId, String code, String message) {
        Map<String, Object> detail = new LinkedHashMap<>(); detail.put("code", code); detail.put("message", message);
        Map<String, Object> response = new LinkedHashMap<>();
        response.put("requestId", requestId); response.put("success", false); response.put("data", null); response.put("error", detail);
        return response;
    }
}
