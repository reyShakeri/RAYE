package com.raye.server.network;

import com.raye.server.config.ServerConfig;
import com.raye.server.protocol.Json;
import com.raye.server.service.RequestRouter;
import java.io.IOException;
import java.net.InetAddress;
import java.net.ServerSocket;
import java.net.Socket;
import java.net.SocketException;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.concurrent.ArrayBlockingQueue;
import java.util.concurrent.Semaphore;
import java.util.concurrent.ThreadPoolExecutor;
import java.util.concurrent.TimeUnit;

public final class SocketServer implements AutoCloseable {
    private final ServerConfig config;
    private final RequestRouter router;
    private final Semaphore connectionSlots;
    private final ThreadPoolExecutor workers;
    private volatile boolean running;
    private ServerSocket serverSocket;

    public SocketServer(ServerConfig config, RequestRouter router) {
        this.config = config; this.router = router;
        this.connectionSlots = new Semaphore(config.maxConnections);
        this.workers = new ThreadPoolExecutor(config.workerThreads, config.workerThreads,
                0L, TimeUnit.MILLISECONDS, new ArrayBlockingQueue<>(config.maxConnections));
    }

    public void start() throws IOException {
        serverSocket = new ServerSocket(config.port, 50, InetAddress.getByName(config.host));
        running = true;
        System.out.printf("[RAYE] Socket server listening on %s:%d (%d worker threads).%n",
                config.host, config.port, config.workerThreads);
        while (running) {
            try {
                Socket client = serverSocket.accept();
                if (!connectionSlots.tryAcquire()) {
                    reject(client, "SERVER_BUSY", "The server has reached its connection limit.");
                    continue;
                }
                try {
                    workers.execute(() -> {
                        try { new ClientHandler(client, router).run(); }
                        finally { connectionSlots.release(); }
                    });
                } catch (RuntimeException ex) {
                    connectionSlots.release();
                    reject(client, "SERVER_BUSY", "The server is currently busy. Try again shortly.");
                }
            } catch (SocketException ex) {
                if (running) throw ex;
            }
        }
    }

    private static void reject(Socket client, String code, String message) {
        try (client) {
            Map<String, Object> error = new LinkedHashMap<>(); error.put("code", code); error.put("message", message);
            Map<String, Object> response = new LinkedHashMap<>(); response.put("requestId", null);
            response.put("success", false); response.put("data", null); response.put("error", error);
            client.getOutputStream().write((Json.stringify(response) + "\n").getBytes(java.nio.charset.StandardCharsets.UTF_8));
        } catch (IOException ignored) { }
    }

    @Override public void close() {
        running = false;
        try { if (serverSocket != null) serverSocket.close(); } catch (IOException ignored) { }
        workers.shutdown();
        try { if (!workers.awaitTermination(5, TimeUnit.SECONDS)) workers.shutdownNow(); }
        catch (InterruptedException ex) { Thread.currentThread().interrupt(); workers.shutdownNow(); }
    }
}
