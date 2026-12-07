import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../pages/Cart/checkout.dart';
import '../Auth/auth_provider.dart';
import 'package:provider/provider.dart';
import '../../theme/sizes.dart';

class SubscriptionPage extends StatefulWidget {
  const SubscriptionPage({
    super.key,
    required this.onSubscribe,
  });

  final VoidCallback onSubscribe;

  @override
  State<SubscriptionPage> createState() => _SubscriptionPageState();
}

class _SubscriptionPageState extends State<SubscriptionPage> {
  String _selectedPlan = 'Monthly';

  static const Map<String, double> _plans = <String, double>{
    'Monthly': 9.99,
    'Quarterly': 24.99,
    'Yearly': 89.99,
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Upgrade to Premium')),
      body: ListView(
        padding: const EdgeInsets.all(TSizes.md),
        children: [
          Text(
            'Choose Your Premium Plan',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: TSizes.spaceBtSections),
          ..._plans.entries.map((plan) {
            final selected = _selectedPlan == plan.key;
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              clipBehavior: Clip.antiAlias,
              child: RadioListTile<String>(
                value: plan.key,
                groupValue: _selectedPlan,
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _selectedPlan = value);
                  }
                },
                title: Text(
                  plan.key,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '\$${plan.value.toStringAsFixed(2)}',
                ),
                selected: selected,
              ),
            );
          }),
          const SizedBox(height: TSizes.spaceBtSections),
          Builder(
            builder: (context) {
              final user = context.watch<AuthProvider>().currentUser;
              if (user?.isPremium != true) {
                return const Text(
                  'Premium includes free shipping on eligible orders.',
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                  textAlign: TextAlign.center,
                );
              }
              final expiry = DateTime.tryParse(user!.subscriptionExpiresAt ?? '');
              return Text(
                expiry == null
                    ? 'Your Premium subscription is active.'
                    : 'Premium active until ${expiry.toLocal().toString().split('.').first}. '
                      'You can extend it by purchasing another plan.',
                style: const TextStyle(color: Colors.green, fontSize: 12),
                textAlign: TextAlign.center,
              );
            },
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                Get.to(
                  () => CheckoutPage(
                    totalAmount: _plans[_selectedPlan]!,
                    isSubscription: true,
                    subscriptionPlanCode: switch (_selectedPlan) {
                      'Monthly' => 'MONTHLY',
                      'Quarterly' => 'THREE_MONTHS',
                      'Yearly' => 'YEARLY',
                      _ => 'MONTHLY',
                    },
                    onPaymentSuccess: widget.onSubscribe,
                  ),
                );
              },
              child: const Text('Continue to Payment'),
            ),
          ),
        ],
      ),
    );
  }
}
