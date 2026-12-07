# RAYE — Java Socket Backend

The RAYE backend is implemented with plain Java, TCP Socket, threads, a JSON line protocol, a text file for user accounts, and MySQL for shop data. It does not use Spring Boot or an HTTP framework.

## Implemented features

- Multi-client TCP server using a worker thread pool
- UTF-8 newline-delimited JSON (NDJSON) request/response protocol
- Registration, login, logout, profile update, password change, and password reset
- PBKDF2 hashing for account passwords, reset codes, and payment PINs
- JSON text-file persistence for user accounts
- Payment PIN verification endpoint (`auth.verifyPaymentPin`)
- MySQL-backed product listing, search, categories, top-selling products, and deals
- Product reviews, persistent review voting (including vote removal), product questions, and restock subscriptions
- One-time polling endpoint for restock alerts after products return to stock
- Admin CLI for answering product questions
- MySQL-backed per-user cart with stock checks on add/update
- Transactional checkout: server-side discounted-price calculation, stock row locks, PIN verification, order/item/transaction inserts, stock decrement, and cart clear
- Idempotent checkout retries using a client-generated checkout reference
- Persistent order history
- Premium subscription purchase and renewal with server-side plan pricing and payment validation
- Subscription transaction history and extension of an existing active plan
- User-file persistence for addresses, default address, wishlist, and save-for-later product IDs
- Background push notifications are not implemented; restock alerts are delivered by polling

## Prerequisites

- JDK 17 or newer
- Apache Maven 3.9 or newer
- MySQL 8 or newer

## 1. Start MySQL and create the database

Make sure the MySQL 8 service is running. In MySQL Workbench, open and execute these files in this exact order:

1. `database/schema.sql` — creates `raye_db` and all tables, including `cart_items`.
2. If the database was created before Stage 5, run `database/migrations/001_cart_items.sql` once.
3. If the database was created from an older schema without subscriptions, run `database/migrations/002_subscriptions.sql` once.
4. `database/seed_products.sql` — inserts the sample product catalogue.

Alternatively, from a terminal opened in the `server` directory:

```bash
mysql -u root -p < database/schema.sql
mysql -u root -p raye_db < database/seed_products.sql
```

The seed script uses `INSERT IGNORE`, so it can be run again without overwriting existing product rows.

## 2. Configure the database connection

Open a terminal in the `server` directory (the same directory that contains `pom.xml`). Create your local configuration file.

**Windows PowerShell:**

```powershell
Copy-Item .\config\server.properties.example .\config\server.properties
notepad .\config\server.properties
```

**macOS / Linux:**

```bash
cp config/server.properties.example config/server.properties
nano config/server.properties
```

Set the password for your local MySQL account in `db.password`. The default configuration is:

```properties
server.host=0.0.0.0
server.port=5050
server.threads=32
server.maxConnections=100

db.url=jdbc:mysql://127.0.0.1:3306/raye_db?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=UTF-8
db.user=root
db.password=YOUR_MYSQL_PASSWORD

users.file=data/users.json
reset.codeTtlMinutes=10
reset.exposeCode=true
```

Do not commit `config/server.properties`. It is ignored by Git because it contains local credentials. The server creates `data/users.json` automatically on first startup; user accounts are stored there as required by the assignment.

## 3. Build and start the Java server

Run these commands from the `server` directory:

```bash
mvn clean package
java -jar target/raye-server.jar
```

On Windows PowerShell, the second command can also be written as:

```powershell
java -jar .\target\raye-server.jar
```

The server checks its MySQL connection before opening the TCP port. A successful startup prints messages similar to:

```text
[RAYE] MySQL connection verified.
[RAYE] User accounts are stored in: ...
[RAYE] Socket server listening on 0.0.0.0:5050 (32 worker threads).
```

Keep this terminal open while using the app. Press `Ctrl+C` to stop the server. If startup reports a MySQL connection error, check that the MySQL service is running, the database scripts were executed, and the credentials in `config/server.properties` are correct.

## 4. Connect Flutter to the running server

The Flutter TCP client is located at `frontend/lib/services/raye_socket_client.dart`. It uses port `5050` by default.

Use the correct host for the device running Flutter:

| Flutter target | `RAYE_SERVER_HOST` |
|---|---|
| Android Emulator | `10.0.2.2` |
| iOS Simulator | `127.0.0.1` |
| Windows / macOS / Linux desktop | `127.0.0.1` |
| Physical phone | The computer's LAN IP address, e.g. `192.168.1.20` |

Example for Android Emulator:

```bash
flutter run --dart-define=RAYE_SERVER_HOST=10.0.2.2 --dart-define=RAYE_SERVER_PORT=5050
```

For desktop, use `127.0.0.1`. For a physical phone, replace the example IP with the local IP of the computer running Java. Both devices must be on the same network, and the computer firewall must allow inbound TCP connections on port `5050`. Android must declare `android.permission.INTERNET` in its app manifest.

The server binds to `0.0.0.0` to accept connections from emulators and devices on the local network. Do not expose this course-project server directly to the public internet.

## 5. Protocol

The protocol is implemented in `RequestRouter.java` and uses newline-delimited JSON. Each request is one JSON object terminated by a newline. Each response is one JSON object terminated by a newline. The connection can remain open for multiple requests.

Example health check:

```json
{"requestId":"ping-1","action":"health.ping","payload":{}}
```

Example authenticated login response fields:

```json
{"requestId":"login-1","success":true,"data":{"sessionToken":"...","user":{"userId":"...","username":"...","email":"..."}},"error":null}
```

Flutter currently calls these authentication and catalogue actions:

- `health.ping`
- `auth.register`
- `auth.login`
- `auth.logout`
- `auth.requestPasswordReset`
- `auth.resetPassword`
- `auth.changePassword`
- `auth.verifyPaymentPin`
- `account.update`
- `products.list`
- `products.search`
- `products.get`
- `products.topSelling`
- `products.deals`
- `products.categories`
- `reviews.list`, `reviews.add`, `reviews.vote`
- `questions.list`, `questions.ask`
- `restock.status`, `restock.subscribe`, `restock.unsubscribe`, `restock.notifications`

## 6. Admin CLI

While the server is running, use the same terminal for:

```text
help
questions
answer <question-id> <answer text>
stock <product-id> <quantity>
exit
```

The `questions` command lists unanswered product questions. Use `answer` with the question ID to save an answer; the app can display it after refreshing the Questions & Answers section. Use `stock` to update an active product's stock. If a subscribed product's stock becomes positive, the app receives a one-time restock alert the next time it polls. `exit` closes only the admin CLI. The TCP server remains active. Use `Ctrl+C` to stop the server.

## 7. Reviews and restock alerts

Reviews and ratings are written to `product_reviews`; the product's aggregate rating is updated in the same database transaction. Review votes are unique per user and review in `review_votes`; sending `NONE` removes the current vote. Questions are saved in `product_questions` and can be answered through the admin CLI.

When a user subscribes to an out-of-stock item, a row is stored in `restock_alerts`. After an administrator or database update increases the product stock above zero, the next authenticated `restock.notifications` request returns the product once and marks the alert delivered. This is polling-based delivery while the app is active, not an operating-system push notification.

## 8. Self-tests

From this directory:

```bash
bash scripts/self-test.sh
```

The tests compile and run with `javac`; they do not require MySQL. They cover JSON parsing, file-based user storage, registration/login/password reset, and payment PIN hashing/verification.

## 9. Storage and security notes

- User records are stored in `data/users.json`, as required by the assignment.
- Account passwords, reset codes, and payment PINs are stored as PBKDF2 hashes.
- Session tokens are held in memory and become invalid when the server restarts.
- `reset.exposeCode=true` is required for the assignment's local reset flow because the backend does not send email. Do not expose reset codes in a public deployment.
- Product images are referenced by local asset paths; image bytes are not sent through the socket.
- This server is intended for a local/course project. TLS, production-grade rate limiting, and hardened secret management are outside the current scope.
