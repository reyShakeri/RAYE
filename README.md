# RAYE

RAYE is a shopping app I made as a university project. The mobile app is built with Flutter, and it connects to a Java socket server and a MySQL database.

## Features

- Create an account, sign in, and manage a profile
- Browse products, search, and view categories
- View product details, ratings, reviews, and questions
- Add products to the cart and complete checkout
- View purchase history
- Use a wishlist and a Save for Later list
- Save delivery addresses
- Choose a Premium subscription plan
- Receive restock alerts for subscribed products

## Screenshots

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/welcome_page.png" width="210" alt="Welcome page"><br>Welcome</td>
    <td align="center"><img src="docs/screenshots/sign_up_page.png" width="210" alt="Sign up page"><br>Sign up</td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/home_page.png" width="210" alt="Home page"><br>Home</td>
    <td align="center"><img src="docs/screenshots/categories_page.png" width="210" alt="Categories page"><br>Categories</td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/beauty_personal_care.png" width="210" alt="Product category"><br>Product category</td>
    <td align="center"><img src="docs/screenshots/product_card.png" width="210" alt="Product details"><br>Product details</td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/cart.png" width="210" alt="Shopping cart"><br>Cart</td>
    <td align="center"><img src="docs/screenshots/checkout.png" width="210" alt="Checkout page"><br>Checkout</td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/wishlist_page.png" width="210" alt="Wishlist"><br>Wishlist</td>
    <td align="center"><img src="docs/screenshots/user_profile.png" width="210" alt="User profile"><br>Profile</td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/subscription_page.png" width="210" alt="Subscription page"><br>Premium subscription</td>
    <td align="center"><img src="docs/screenshots/purchase_history.png" width="210" alt="Purchase history"><br>Purchase history</td>
  </tr>
</table>

## Technologies

- Flutter and Dart
- Java 17
- MySQL 8
- TCP sockets with a newline-delimited JSON protocol

## Run the project

### Requirements

- Flutter SDK (use a version compatible with `frontend/pubspec.yaml`)
- JDK 17 or newer
- Apache Maven
- MySQL 8 or newer

### 1. Set up the database

From the project root, run the schema and sample product scripts:

```bash
mysql -u root -p < server/database/schema.sql
mysql -u root -p raye_db < server/database/seed_products.sql
```

### 2. Configure and start the Java server

Copy the example configuration file:

**Windows PowerShell**

```powershell
Copy-Item server/config/server.properties.example server/config/server.properties
```

**macOS / Linux**

```bash
cp server/config/server.properties.example server/config/server.properties
```

Open `server/config/server.properties` and set the password for your local MySQL account in `db.password`.

Then start the server:

```bash
cd server
mvn clean package
java -jar target/raye-server.jar
```

Keep this terminal open while using the app.

### 3. Run the Flutter app

Open another terminal:

```bash
cd frontend
flutter pub get
flutter run
```

The socket client uses `10.0.2.2` by default on the Android Emulator and `127.0.0.1` on other targets. For a physical Android phone, use the computer's local network IP address:

```bash
flutter run --dart-define=RAYE_SERVER_HOST=192.168.1.20
```

Replace the example IP with the address of the computer running the Java server. Both devices must be on the same network, and the firewall must allow connections on port `5050`.

## Notes

- Payments are simulated for this university project. No real card payment is processed.
- Password reset uses a code from the local server; it does not send an email.
- User accounts are stored in `server/data/users.json`. The file is created automatically and is excluded from Git. Product, cart, order, review, transaction, and subscription data are stored in MySQL.
- Do not expose the local server directly to the public internet.

## Course project

**Course:** Advanced Programming (Fall 2024)  
**University:** Shahid Beheshti University  
**Instructor:** Dr. Motjaba Vahidi-Asl

More backend details are available in [`server/README.md`](server/README.md).
