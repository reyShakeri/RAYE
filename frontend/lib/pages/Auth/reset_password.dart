import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../common/helper/error_message.dart';
import '../../common/helper/validation.dart';
import '../../common/widgets/appbar/app_bar.dart';
import '../../services/raye_socket_client.dart';
import '../../theme/sizes.dart';
import 'auth_provider.dart';

class ResetPassword extends StatefulWidget {
  const ResetPassword({
    super.key,
    required this.email,
    required this.resetCode,
  });

  final String email;
  final String resetCode;

  @override
  State<ResetPassword> createState() => _ResetPasswordState();
}

class _ResetPasswordState extends State<ResetPassword> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirmation = true;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _codeController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _resetPassword() async {
    if (_isSubmitting || _formKey.currentState?.validate() != true) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      await context.read<AuthProvider>().resetPassword(
            email: widget.email,
            resetCode: _codeController.text,
            newPassword: _passwordController.text,
          );

      if (!mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Password Updated'),
          content: const Text(
            'Your password has been updated. Sign in with your new password.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                Navigator.of(context).popUntil((route) => route.isFirst);
              },
              child: const Text('Back to Sign In'),
            ),
          ],
        ),
      );
    } on RayeApiException catch (error) {
      if (mounted) {
        setState(() => _errorMessage = rayeErrorMessage(
              error,
              fallback: 'Could not update the password. Please try again.',
            ));
      }
    } on RayeSocketException catch (error) {
      if (mounted) {
        setState(() => _errorMessage = rayeErrorMessage(
              error,
              fallback: 'Could not update the password. Please try again.',
            ));
      }
    } catch (error) {
      if (mounted) {
        setState(() => _errorMessage = 'Could not update the password. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const BasicAppbar(title: Text('Password Reset')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(TSizes.defaultSpace),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.mark_email_read_outlined, size: 76),
              const SizedBox(height: TSizes.spaceBtSections),
              Text(
                'Reset password for ${widget.email}',
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: TSizes.spaceBtItems),
              const Text(
                'Your reset code',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              SelectableText(
                widget.resetCode,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: Colors.blue,
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: TSizes.spaceBtSections),
              TextFormField(
                controller: _codeController,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                decoration: const InputDecoration(
                  labelText: 'Reset code',
                  border: OutlineInputBorder(),
                ),
                validator: (value) => value == null ||
                        !RegExp(r'^\d{6}$').hasMatch(value.trim())
                    ? 'Enter the 6-digit reset code.'
                    : null,
              ),
              const SizedBox(height: TSizes.spaceBtInputFields),
              TextFormField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                decoration: InputDecoration(
                  labelText: 'New password',
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    onPressed: () => setState(
                      () => _obscurePassword = !_obscurePassword,
                    ),
                    icon: Icon(
                      _obscurePassword ? Icons.visibility_off : Icons.visibility,
                    ),
                  ),
                ),
                validator: TValidator.validatePassword,
              ),
              const SizedBox(height: TSizes.spaceBtInputFields),
              TextFormField(
                controller: _confirmController,
                obscureText: _obscureConfirmation,
                decoration: InputDecoration(
                  labelText: 'Confirm new password',
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    onPressed: () => setState(
                      () => _obscureConfirmation = !_obscureConfirmation,
                    ),
                    icon: Icon(
                      _obscureConfirmation ? Icons.visibility_off : Icons.visibility,
                    ),
                  ),
                ),
                validator: (value) => value != _passwordController.text
                    ? 'Passwords do not match.'
                    : null,
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 10),
                Text(_errorMessage!, style: const TextStyle(color: Colors.red)),
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _resetPassword,
                  child: _isSubmitting
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Update Password'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
