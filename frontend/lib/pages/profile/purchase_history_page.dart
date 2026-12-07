import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../pages/Cart/order_provider.dart';
import '../../products/product_model.dart';
import '../../theme/sizes.dart';

class PurchaseHistoryPage extends StatefulWidget {
  const PurchaseHistoryPage({super.key});

  @override
  State<PurchaseHistoryPage> createState() => _PurchaseHistoryPageState();
}

class _PurchaseHistoryPageState extends State<PurchaseHistoryPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<OrderProvider>().loadOrders();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OrderProvider>();
    final orders = provider.orders;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Purchase History'),
        actions: [
          IconButton(
            tooltip: 'Refresh orders',
            onPressed: provider.isLoading ? null : provider.loadOrders,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: provider.loadOrders,
        child: provider.isLoading && orders.isEmpty
            ? ListView(
                children: const [
                  SizedBox(height: 220),
                  Center(child: CircularProgressIndicator()),
                ],
              )
            : orders.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(TSizes.md),
                    children: [
                      const SizedBox(height: 110),
                      const Icon(Icons.receipt_long_outlined, size: 56, color: Colors.grey),
                      const SizedBox(height: 12),
                      const Center(child: Text('You have not placed any orders yet.')),
                      if (provider.lastError != null) ...[
                        const SizedBox(height: 12),
                        Center(
                          child: Text(
                            provider.lastError!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.red, fontSize: 12),
                          ),
                        ),
                      ],
                    ],
                  )
                : ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(TSizes.md),
                    itemCount: orders.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final order = orders[index];
                      final date = order.createdAt.toLocal().toString().split('.').first;
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(TSizes.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      order.id,
                                      style: const TextStyle(fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                  Chip(label: Text(order.status)),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(date, style: const TextStyle(color: Colors.grey)),
                              const Divider(height: 20),
                              ...order.items.map((product) => _OrderProductRow(product: product)),
                              const Divider(height: 20),
                              Text(
                                'Delivery: ${order.shippingAddress}',
                                style: const TextStyle(fontSize: 13),
                              ),
                              const SizedBox(height: 8),
                              _SummaryLine(label: 'Subtotal', value: order.subtotal),
                              _SummaryLine(label: 'Shipping', value: order.shippingFee),
                              const Divider(height: 16),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('${order.itemCount} item(s)'),
                                  Text(
                                    '\$${order.total.toStringAsFixed(2)}',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}

class _SummaryLine extends StatelessWidget {
  const _SummaryLine({required this.label, required this.value});
  final String label;
  final double value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [Text(label), Text('\$${value.toStringAsFixed(2)}')],
        ),
      );
}

class _OrderProductRow extends StatelessWidget {
  const _OrderProductRow({required this.product});
  final Product product;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(child: Text(product.name, maxLines: 1, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 8),
          Text('x${product.quantity}'),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              '\$${(product.effectivePrice * product.quantity).toStringAsFixed(2)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }
}
