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
import '../home.dart';
import '../profile/account_provider.dart';
import 'auth_provider.dart';
import 'forgot.dart';
import 'sign_up.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, this.initialIdentifier = ''});

  final String initialIdentifier;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _isSubmitting = false;
  String? _authError;

  @override
  void initState() {
    super.initState();
    _emailController.text = widget.initialIdentifier;
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (_isSubmitting || _formKey.currentState?.validate() != true) return;

    setState(() {
      _isSubmitting = true;
      _authError = null;
    });

    try {
      final user = await context.read<AuthProvider>().signIn(
            identifier: _emailController.text,
            password: _passwordController.text,
          );

      if (!mounted) return;
      context.read<AccountProvider>().updateProfile(
            name: user.username,
            email: user.email,
          );

      Get.offAll(() => const HomePage());
    } on RayeApiException catch (error) {
      if (mounted) {
        setState(() => _authError = rayeErrorMessage(
              error,
              fallback: 'Sign in failed. Please try again.',
            ));
      }
    } on RayeSocketException catch (error) {
      if (mounted) {
        setState(() => _authError = rayeErrorMessage(
              error,
              fallback: 'Sign in failed. Please try again.',
            ));
      }
    } catch (error) {
      if (mounted) {
        setState(() => _authError = 'Sign in failed. Please try again.');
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
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: TSizes.defaultSpace,
              vertical: 20,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Image.asset(
                      'assets/images/login.png',
                      height: 190,
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) =>
                          const SizedBox(
                        height: 120,
                        child: Icon(Icons.shopping_bag_outlined, size: 72),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Welcome Back',
                      style: GoogleFonts.notoSerif(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Sign in to your RAYE account.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 24),
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.text,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Iconsax.direct_right_copy),
                        labelText: 'Username or Email',
                      ),
                      validator: (value) {
                        final identifier = value?.trim() ?? '';
                        if (identifier.isEmpty) {
                          return 'Username or email is required.';
                        }
                        if (identifier.contains('@')) {
                          return TValidator.validateEmail(identifier);
                        }
                        if (identifier.length < 2) {
                          return 'Enter a valid username.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: TSizes.spaceBtInputFields),
                    TextFormField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _signIn(),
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
                                ? Iconsax.eye_slash_copy
                                : Iconsax.eye_copy,
                          ),
                        ),
                      ),
                      validator: (value) => value == null || value.isEmpty
                          ? 'Password is required.'
                          : null,
                    ),
                    if (_authError != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        _authError!,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _isSubmitting
                            ? null
                            : () => Get.to(() => const ForgotPasswordPage()),
                        child: const Text('Forgot Password?'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: TColors.primary,
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(48),
                        ),
                        onPressed: _isSubmitting ? null : _signIn,
                        child: _isSubmitting
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Sign In'),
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
                        onPressed: _isSubmitting
                            ? null
                            : () => Get.to(() => const SignUpPage()),
                        child: const Text('Create Account'),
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
