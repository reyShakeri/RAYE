package com.raye.server;

import com.raye.server.admin.AdminConsole;
import com.raye.server.config.ServerConfig;
import com.raye.server.db.Database;
import com.raye.server.network.SocketServer;
import com.raye.server.repository.ProductRepository;
import com.raye.server.repository.CartRepository;
import com.raye.server.repository.OrderRepository;
import com.raye.server.repository.QuestionRepository;
import com.raye.server.repository.RestockRepository;
import com.raye.server.repository.ReviewRepository;
import com.raye.server.repository.UserFileRepository;
import com.raye.server.repository.SubscriptionRepository;
import com.raye.server.security.PasswordHasher;
import com.raye.server.service.AuthService;
import com.raye.server.service.RequestRouter;
import com.raye.server.service.SessionManager;
import java.nio.file.Path;

public final class ServerMain {
    private ServerMain() { }

    public static void main(String[] args) throws Exception {
        Path root = Path.of("").toAbsolutePath().normalize();
        ServerConfig config = ServerConfig.load(root);
        Database database = new Database(config);
        try { database.verifyConnection(); }
        catch (Exception ex) {
            System.err.println("[STARTUP] Cannot connect to MySQL. Check config/server.properties and run database/schema.sql first.");
            System.err.println("[STARTUP] " + ex.getMessage());
            System.exit(2);
            return;
        }

        UserFileRepository userFileRepository = new UserFileRepository(config.usersFile);
        SessionManager sessions = new SessionManager();
        PasswordHasher passwordHasher = new PasswordHasher();
        AuthService auth = new AuthService(userFileRepository, sessions, passwordHasher, config);
        ReviewRepository reviewRepository = new ReviewRepository(database);
        ProductRepository productRepository = new ProductRepository(database, reviewRepository);
        QuestionRepository questionRepository = new QuestionRepository(database);
        RestockRepository restockRepository = new RestockRepository(database);
        CartRepository cartRepository = new CartRepository(database);
        OrderRepository orderRepository = new OrderRepository(database);
        SubscriptionRepository subscriptionRepository = new SubscriptionRepository(database);
        RequestRouter router = new RequestRouter(auth, productRepository, reviewRepository, questionRepository,
                restockRepository, cartRepository, orderRepository, subscriptionRepository);

        Thread admin = new Thread(new AdminConsole(questionRepository, productRepository), "raye-admin-cli");
        admin.setDaemon(true);
        admin.start();

        SocketServer server = new SocketServer(config, router);
        Runtime.getRuntime().addShutdownHook(new Thread(server::close, "raye-shutdown"));
        System.out.println("[RAYE] MySQL connection verified.");
        System.out.println("[RAYE] User accounts are stored in: " + config.usersFile);
        server.start();
    }
}
