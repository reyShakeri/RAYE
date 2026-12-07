import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../common/helper/error_message.dart';
import '../../common/helper/validation.dart';
import '../../common/widgets/appbar/app_bar.dart';
import '../../services/raye_socket_client.dart';
import '../../theme/sizes.dart';
import 'auth_provider.dart';
import 'reset_password.dart';

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting || _formKey.currentState?.validate() != true) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final email = _emailController.text.trim().toLowerCase();
    try {
      final resetCode =
          await context.read<AuthProvider>().requestPasswordReset(email);
      if (!mounted) return;
      Get.to(
        () => ResetPassword(
          email: email,
          resetCode: resetCode,
        ),
      );
    } on RayeApiException catch (error) {
      if (mounted) {
        setState(() => _errorMessage = rayeErrorMessage(
              error,
              fallback: 'Could not request a reset code. Please try again.',
            ));
      }
    } on RayeSocketException catch (error) {
      if (mounted) {
        setState(() => _errorMessage = rayeErrorMessage(
              error,
              fallback: 'Could not request a reset code. Please try again.',
            ));
      }
    } catch (error) {
      if (mounted) {
        setState(() => _errorMessage = 'Could not request a reset code. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const BasicAppbar(title: Text('Forgot Password')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(TSizes.defaultSpace),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Forgot Password',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: TSizes.spaceBtItems),
              Text(
                'Enter the email used when creating your RAYE account.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: TSizes.spaceBtItems * 2),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  labelText: 'Email',
                  prefixIcon: Icon(Iconsax.direct_right_copy),
                ),
                validator: TValidator.validateEmail,
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 10),
                Text(
                  _errorMessage!,
                  style: const TextStyle(color: Colors.red),
                ),
              ],
              const SizedBox(height: TSizes.spaceBtItems),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _submit,
                  child: _isSubmitting
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Continue'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
