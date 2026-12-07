package com.raye.server.admin;

import com.raye.server.repository.QuestionRepository;
import com.raye.server.repository.ProductRepository;
import java.util.List;
import java.util.Map;
import java.util.Scanner;

/** Optional local CLI for the assignment's product Q&A admin feature. */
public final class AdminConsole implements Runnable {
    private final QuestionRepository questions;
    private final ProductRepository products;

    public AdminConsole(QuestionRepository questions, ProductRepository products) {
        this.questions = questions;
        this.products = products;
    }

    @Override public void run() {
        System.out.println("[ADMIN] Commands: help | questions | answer <id> <text> | stock <product-id> <quantity> | exit");
        try (Scanner scanner = new Scanner(System.in)) {
            while (scanner.hasNextLine()) {
                String line = scanner.nextLine().trim();
                if (line.isEmpty()) continue;
                if (line.equalsIgnoreCase("exit")) { System.out.println("[ADMIN] Console closed; socket server remains active."); return; }
                if (line.equalsIgnoreCase("help")) {
                    System.out.println("questions                 List unanswered product questions");
                    System.out.println("answer <id> <text>        Answer a question");
                    System.out.println("stock <product-id> <qty>  Update product stock");
                    System.out.println("exit                      Close this CLI only");
                    continue;
                }
                if (line.equalsIgnoreCase("questions")) {
                    try {
                        List<Map<String, Object>> pending = questions.pending();
                        if (pending.isEmpty()) System.out.println("[ADMIN] No pending questions.");
                        for (Map<String, Object> q : pending) {
                            System.out.printf("#%s | product=%s | user=%s | %s%n",
                                    q.get("id"), q.get("productId"), q.get("user"), q.get("question"));
                        }
                    } catch (Exception ex) { System.err.println("[ADMIN] Could not load questions: " + ex.getMessage()); }
                    continue;
                }
                if (line.toLowerCase().startsWith("answer ")) {
                    String rest = line.substring(7).trim();
                    int split = rest.indexOf(' ');
                    if (split < 1 || split == rest.length() - 1) {
                        System.out.println("Usage: answer <id> <text>"); continue;
                    }
                    try {
                        long id = Long.parseLong(rest.substring(0, split));
                        questions.answer(id, rest.substring(split + 1));
                        System.out.println("[ADMIN] Answer saved.");
                    } catch (Exception ex) { System.err.println("[ADMIN] Could not save answer: " + ex.getMessage()); }
                    continue;
                }
                if (line.toLowerCase().startsWith("stock ")) {
                    String[] parts = line.split("\\s+", 3);
                    if (parts.length != 3) {
                        System.out.println("Usage: stock <product-id> <quantity>");
                        continue;
                    }
                    try {
                        long productId = Long.parseLong(parts[1]);
                        int quantity = Integer.parseInt(parts[2]);
                        products.updateStock(productId, quantity);
                        System.out.println("[ADMIN] Stock updated. If it is now above zero, subscribed users will receive a restock alert on their next app poll.");
                    } catch (Exception ex) {
                        System.err.println("[ADMIN] Could not update stock: " + ex.getMessage());
                    }
                    continue;
                }
                System.out.println("Unknown command. Type help.");
            }
        }
    }
}
