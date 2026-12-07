import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../common/helper/error_message.dart';
import '../../common/helper/helper_functions.dart';
import '../../common/helper/validation.dart';
import '../../services/raye_socket_client.dart';
import '../../theme/app_colors.dart';
import '../../theme/sizes.dart';
import 'auth_provider.dart';
import 'signin.dart';

class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key});

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirmation = true;
  bool _isSubmitting = false;
  String? _authError;

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _signUp() async {
    if (_isSubmitting || _formKey.currentState?.validate() != true) return;

    setState(() {
      _isSubmitting = true;
      _authError = null;
    });

    try {
      await context.read<AuthProvider>().register(
            username: _usernameController.text,
            email: _emailController.text,
            password: _passwordController.text,
          );

      if (!mounted) return;
      Get.offAll(
        () => LoginPage(initialIdentifier: _emailController.text.trim()),
      );
      Get.snackbar(
        'Account Created',
        'Your RAYE account has been created. Please sign in.',
        snackPosition: SnackPosition.BOTTOM,
      );
    } on RayeApiException catch (error) {
      if (mounted) {
        setState(() => _authError = rayeErrorMessage(
              error,
              fallback: 'Could not create the account. Please try again.',
            ));
      }
    } on RayeSocketException catch (error) {
      if (mounted) {
        setState(() => _authError = rayeErrorMessage(
              error,
              fallback: 'Could not create the account. Please try again.',
            ));
      }
    } catch (error) {
      if (mounted) {
        setState(() => _authError = 'Could not create the account. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = HelperFunctions.isDarkMode(context);

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: TSizes.defaultSpace,
            vertical: 20,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Image.asset(
                      'assets/images/signup.png',
                      height: 190,
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) =>
                          const SizedBox(
                        height: 120,
                        child: Icon(Icons.person_add_alt_1, size: 72),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Create Your Account',
                      style: GoogleFonts.notoSerif(
                        fontSize: 23,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: _usernameController,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Iconsax.user),
                        labelText: 'Username',
                      ),
                      validator: (value) {
                        if (value == null || value.trim().length < 2) {
                          return 'Enter a name with at least 2 characters.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: TSizes.spaceBtInputFields),
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Iconsax.direct_right_copy),
                        labelText: 'Email',
                      ),
                      validator: TValidator.validateEmail,
                    ),
                    const SizedBox(height: TSizes.spaceBtInputFields),
                    TextFormField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        border: const OutlineInputBorder(),
                        prefixIcon: const Icon(Iconsax.password_check_copy),
                        labelText: 'Password',
                        suffixIcon: IconButton(
                          onPressed: () => setState(
                            () => _obscurePassword = !_obscurePassword,
                          ),
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_off
                                : Icons.visibility,
                          ),
                        ),
                      ),
                      validator: (value) => TValidator.validatePassword(
                        value,
                        username: _usernameController.text,
                      ),
                    ),
                    const SizedBox(height: TSizes.spaceBtInputFields),
                    TextFormField(
                      controller: _confirmPasswordController,
                      obscureText: _obscureConfirmation,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _signUp(),
                      decoration: InputDecoration(
                        border: const OutlineInputBorder(),
                        prefixIcon: const Icon(Iconsax.password_check),
                        labelText: 'Confirm Password',
                        suffixIcon: IconButton(
                          onPressed: () => setState(
                            () => _obscureConfirmation = !_obscureConfirmation,
                          ),
                          icon: Icon(
                            _obscureConfirmation
                                ? Icons.visibility_off
                                : Icons.visibility,
                          ),
                        ),
                      ),
                      validator: (value) {
                        if (value != _passwordController.text) {
                          return 'Passwords do not match.';
                        }
                        return null;
                      },
                    ),
                    if (_authError != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        _authError!,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ],
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: TColors.primary,
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(48),
                        ),
                        onPressed: _isSubmitting ? null : _signUp,
                        child: _isSubmitting
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Sign Up'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor:
                              dark ? Colors.white : TColors.primary,
                          minimumSize: const Size.fromHeight(48),
                        ),
                        onPressed: _isSubmitting ? null : () => Get.back(),
                        child: const Text('Already have an account? Sign In'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
