import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../common/helper/error_message.dart';
import '../Cart/cart_provider.dart';
import '../Cart/order_provider.dart';
import '../Auth/auth_provider.dart';
import '../../services/raye_socket_client.dart';
import '../../common/helper/validation.dart';
import '../../products/product_engagement_provider.dart';
import '../../theme/theme_mode_provider.dart';
import 'wishlist_provider.dart';

import '../../common/widgets/appbar/app_bar.dart';
import '../../common/widgets/navigation_bar.dart';
import '../../theme/sizes.dart';
import '../home.dart';
import '../Auth/signin.dart';
import 'account_provider.dart';
import 'next_purchase_page.dart';
import 'next_purchase_provider.dart';
import 'purchase_history_page.dart';
import 'subscription.dart';
import 'subscription_history_page.dart';
import 'wishlist.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  Future<void> _editProfile(
    BuildContext context,
    AccountProvider account,
  ) async {
    final nameController = TextEditingController(text: account.name);
    final emailController = TextEditingController(text: account.email);
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit Profile'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Name'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Name is required.'
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email'),
                validator: (value) {
                  final email = value?.trim() ?? '';
                  if (!RegExp(r'^[\w.+-]+@([\w-]+\.)+[\w-]{2,}$')
                      .hasMatch(email)) {
                    return 'Enter a valid email.';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState?.validate() != true) return;
              Navigator.pop(dialogContext, true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (saved == true && context.mounted) {
      try {
        final updatedUser = await context.read<AuthProvider>().updateProfile(
              username: nameController.text,
              email: emailController.text,
            );
        if (context.mounted) {
          account.updateProfile(
            name: updatedUser.username,
            email: updatedUser.email,
          );
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Profile updated.')),
          );
        }
      } on RayeApiException catch (error) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                rayeErrorMessage(
                  error,
                  fallback: 'Could not update your profile. Please try again.',
                ),
              ),
            ),
          );
        }
      } on RayeSocketException catch (error) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                rayeErrorMessage(
                  error,
                  fallback: 'Could not update your profile. Please try again.',
                ),
              ),
            ),
          );
        }
      } catch (error) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not update your profile. Please try again.')),
          );
        }
      }
    }
    nameController.dispose();
    emailController.dispose();
  }

  Future<void> _changePassword(BuildContext context) async {
    final currentController = TextEditingController();
    final newController = TextEditingController();
    final confirmController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    var errorMessage = '';
    var obscureCurrent = true;
    var obscureNew = true;
    var obscureConfirm = true;

    final changed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Change Password'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: currentController,
                    obscureText: obscureCurrent,
                    decoration: InputDecoration(
                      labelText: 'Current password',
                      suffixIcon: IconButton(
                        onPressed: () => setDialogState(
                          () => obscureCurrent = !obscureCurrent,
                        ),
                        icon: Icon(
                          obscureCurrent ? Icons.visibility_off : Icons.visibility,
                        ),
                      ),
                    ),
                    validator: (value) => value == null || value.isEmpty
                        ? 'Enter your current password.'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: newController,
                    obscureText: obscureNew,
                    decoration: InputDecoration(
                      labelText: 'New password',
                      suffixIcon: IconButton(
                        onPressed: () => setDialogState(
                          () => obscureNew = !obscureNew,
                        ),
                        icon: Icon(
                          obscureNew ? Icons.visibility_off : Icons.visibility,
                        ),
                      ),
                    ),
                    validator: (value) => TValidator.validatePassword(
                      value,
                      username: context.read<AccountProvider>().name,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: confirmController,
                    obscureText: obscureConfirm,
                    decoration: InputDecoration(
                      labelText: 'Confirm new password',
                      suffixIcon: IconButton(
                        onPressed: () => setDialogState(
                          () => obscureConfirm = !obscureConfirm,
                        ),
                        icon: Icon(
                          obscureConfirm ? Icons.visibility_off : Icons.visibility,
                        ),
                      ),
                    ),
                    validator: (value) => value != newController.text
                        ? 'Passwords do not match.'
                        : null,
                  ),
                  if (errorMessage.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      errorMessage,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (formKey.currentState?.validate() != true) return;
                try {
                  await context.read<AuthProvider>().changePassword(
                        currentPassword: currentController.text,
                        newPassword: newController.text,
                      );
                  if (dialogContext.mounted) {
                    Navigator.pop(dialogContext, true);
                  }
                } on RayeApiException catch (error) {
                  setDialogState(() => errorMessage = error.message);
                } on RayeSocketException catch (error) {
                  setDialogState(() => errorMessage = error.message);
                } catch (error) {
                  setDialogState(
                    () => errorMessage = 'Could not change your password. Please try again.',
                  );
                }
              },
              child: const Text('Update'),
            ),
          ],
        ),
      ),
    );

    currentController.dispose();
    newController.dispose();
    confirmController.dispose();
    if (changed == true && context.mounted) {
      context.read<AccountProvider>().clearSessionState();
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const LoginPage()),
        (route) => false,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password updated. Please sign in again.'),
        ),
      );
    }
  }

  void _openPage(BuildContext context, Widget page) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => page),
    );
  }

  Future<void> _signOut(BuildContext context) async {
    context.read<CartProvider>().clearCart();
    context.read<WishlistProvider>().clear();
    context.read<NextPurchaseProvider>().clear();
    context.read<OrderProvider>().clear();
    context.read<ProductEngagementProvider>().clearSessionState();
    context.read<AccountProvider>().clearSessionState();

    try {
      await context.read<AuthProvider>().signOut();
    } catch (_) {
      // Local sign-out still completes if the server is temporarily offline.
    }
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginPage()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final account = context.watch<AccountProvider>();
    final savedCount = context.watch<NextPurchaseProvider>().products.length;

    return Scaffold(
      appBar: BasicAppbar(
        title: const Text('Profile'),
        custom: const HomePage(),
      ),
      body: ListView(
        padding: const EdgeInsets.all(TSizes.md),
        children: [
          Center(
            child: CircleAvatar(
              radius: 48,
              backgroundColor: Theme.of(context).cardColor,
              child: ClipOval(
                child: Image.asset(
                  'assets/icon/app_icon.png',
                  width: 96,
                  height: 96,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => const Icon(
                    Icons.person_outline,
                    size: 48,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            account.name,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
            account.email,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.grey,
                ),
          ),
          const SizedBox(height: 24),
          _ProfileOption(
            title: 'Edit Profile',
            icon: Icons.edit_outlined,
            color: Colors.blue,
            onTap: () => _editProfile(context, account),
          ),
          _ProfileOption(
            title: 'Change Password',
            icon: Icons.lock_outline,
            color: Colors.orange,
            onTap: () => _changePassword(context),
          ),
          _ProfileOption(
            title: 'Manage Addresses',
            icon: Icons.location_on_outlined,
            color: Colors.teal,
            onTap: () => _openPage(context, const AddressBookPage()),
          ),
          _ProfileOption(
            title: 'Wishlist',
            icon: Icons.favorite_border,
            color: Colors.red,
            onTap: () => _openPage(context, const WishlistPage()),
          ),
          _ProfileOption(
            title: account.isPremium ? 'Premium Active' : 'Upgrade to Premium',
            icon: Icons.workspace_premium_outlined,
            color: Colors.amber,
            subtitle: account.isPremium
                ? 'Free shipping is enabled. Tap to extend your plan.'
                : 'Choose a subscription plan.',
            onTap: () => _openPage(
              context,
              SubscriptionPage(
                onSubscribe: account.activatePremium,
              ),
            ),
          ),
          _ProfileOption(
            title: 'Subscription History',
            icon: Icons.receipt_long_outlined,
            color: Colors.indigo,
            onTap: () => _openPage(context, const SubscriptionHistoryPage()),
          ),
          _ProfileOption(
            title: 'Purchase History',
            icon: Icons.history,
            color: Colors.blue,
            onTap: () =>
                _openPage(context, const PurchaseHistoryPage()),
          ),
          _ProfileOption(
            title: 'Save for Later ($savedCount)',
            icon: Icons.bookmark_border,
            color: Colors.deepOrange,
            onTap: () => _openPage(context, const NextPurchasePage()),
          ),
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: Consumer<ThemeModeProvider>(
              builder: (context, themeProvider, _) => SwitchListTile(
                secondary: const Icon(
                  Icons.dark_mode_outlined,
                  color: Colors.indigo,
                ),
                title: const Text('Dark Mode'),
                value: Theme.of(context).brightness == Brightness.dark,
                onChanged: themeProvider.setDarkMode,
              ),
            ),
          ),
          _ProfileOption(
            title: 'Sign Out',
            icon: Icons.logout,
            color: Colors.red,
            onTap: () => _signOut(context),
          ),
        ],
      ),
      bottomNavigationBar: CustomBottomNavigationBar(
        currentIndex: 3,
        onTap: (index) {
          if (index == 3) return;
          const routes = <String>[
            '/home',
            '/categories',
            '/cart',
            '/profile',
          ];
          Navigator.pushReplacementNamed(context, routes[index]);
        },
      ),
    );
  }
}

class _ProfileOption extends StatelessWidget {
  const _ProfileOption({
    required this.title,
    required this.icon,
    required this.color,
    required this.onTap,
    this.subtitle,
  });

  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        onTap: onTap,
        leading: Icon(icon, color: color),
        title: Text(title),
        subtitle: subtitle == null ? null : Text(subtitle!),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}

class AddressBookPage extends StatelessWidget {
  const AddressBookPage({super.key});

  Future<void> _addAddress(
    BuildContext context,
    AccountProvider account,
  ) async {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final address = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Add Address'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            minLines: 2,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Delivery address',
              border: OutlineInputBorder(),
            ),
            validator: (value) => value == null || value.trim().length < 8
                ? 'Enter a complete address.'
                : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState?.validate() != true) return;
              Navigator.pop(dialogContext, controller.text.trim());
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );

    if (address != null) {
      final saved = await account.addAddress(address);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              saved
                  ? 'Address saved to your account.'
                  : (account.lastError ?? 'Could not save address.'),
            ),
        ),
      );
    }
    controller.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final account = context.watch<AccountProvider>();
    final addresses = account.addresses;

    return Scaffold(
      appBar: AppBar(title: const Text('Manage Addresses')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addAddress(context, account),
        icon: const Icon(Icons.add),
        label: const Text('Add Address'),
      ),
      body: addresses.isEmpty
          ? const Center(child: Text('No saved addresses yet.'))
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
              itemCount: addresses.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final address = addresses[index];
                final isDefault = account.defaultAddress == address;
                return Card(
                  child: ListTile(
                    leading: Icon(
                      isDefault
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                      color: isDefault ? Colors.green : null,
                    ),
                    title: Text(address),
                    subtitle: isDefault ? const Text('Default address') : null,
                    onTap: () async {
                      final saved = await account.setDefaultAddress(address);
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            saved
                                ? 'Default address updated.'
                                : (account.lastError ?? 'Could not update address.'),
                          ),
                        ),
                      );
                    },
                    trailing: IconButton(
                      tooltip: 'Remove address',
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                      onPressed: () async {
                        final removed = await account.removeAddress(address);
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                          content: Text(
                            removed
                                ? 'Address removed.'
                                : (account.lastError ?? 'Could not remove address.'),
                          ),
                        ),
                        );
                      },
                    ),
                  ),
                );
              },
            ),
    );
  }
}
