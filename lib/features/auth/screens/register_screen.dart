import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/navigation/app_routes.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_page_padding.dart';
import '../../../core/widgets/app_state_widgets.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../data/repositories/auth_provider.dart';
import '../../../data/repositories/auth_error_messages.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/repositories/mock_auth_repository.dart';
import '../auth_validators.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, this.isRegistering = true});

  final bool isRegistering;

  // Keep the preview mode's request feedback visible in the UI.
  static const mockSubmitDelay = Duration(milliseconds: 600);

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  late bool _isRegistering = widget.isRegistering;
  bool _obscurePassword = true;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _nameController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(_isRegistering ? 'Create account' : 'Sign in')),
    body: AppPagePadding(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Form(
            key: _formKey,
            child: AutofillGroup(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      _isRegistering ? 'Join Outspot' : 'Welcome back',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    if (_isRegistering) ...[
                      AppTextField(
                        label: 'Name',
                        controller: _nameController,
                        textInputAction: TextInputAction.next,
                        autofillHints: [AutofillHints.name],
                        validator: AuthValidators.name,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppTextField(
                        label: 'Username',
                        controller: _usernameController,
                        hintText: 'Shown on your public profile',
                        textInputAction: TextInputAction.next,
                        autofillHints: [AutofillHints.newUsername],
                        validator: AuthValidators.username,
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    AppTextField(
                      label: 'Email',
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: [AutofillHints.email],
                      validator: AuthValidators.email,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppTextField(
                      label: 'Password',
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      textInputAction: _isRegistering
                          ? TextInputAction.next
                          : TextInputAction.done,
                      autofillHints: [
                        _isRegistering
                            ? AutofillHints.newPassword
                            : AutofillHints.password,
                      ],
                      validator: _isRegistering
                          ? AuthValidators.newPassword
                          : AuthValidators.signInPassword,
                      // Keeps the keyboard's Next action moving to the next
                      // field instead of focusing the toggle.
                      suffixIcon: ExcludeFocusTraversal(
                        child: IconButton(
                          tooltip: _obscurePassword
                              ? 'Show password'
                              : 'Hide password',
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                          onPressed: () => setState(
                            () => _obscurePassword = !_obscurePassword,
                          ),
                        ),
                      ),
                    ),
                    if (_isRegistering) ...[
                      const SizedBox(height: AppSpacing.md),
                      AppTextField(
                        label: 'Confirm password',
                        controller: _confirmPasswordController,
                        obscureText: _obscurePassword,
                        textInputAction: TextInputAction.done,
                        validator: (value) => AuthValidators.confirmPassword(
                          value,
                          _passwordController.text,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.lg),
                    AppSubmitButton(
                      label: _isRegistering ? 'Create account' : 'Sign in',
                      isSubmitting: _isSubmitting,
                      onPressed: _submit,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextButton(
                      onPressed: _isSubmitting ? null : _toggleMode,
                      child: Text(
                        _isRegistering
                            ? 'Already have an account? Sign in'
                            : 'New to Outspot? Create an account',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  void _toggleMode() => setState(() {
    _isRegistering = !_isRegistering;
    _formKey.currentState?.reset();
    _passwordController.clear();
    _confirmPasswordController.clear();
  });

  Future<void> _submit() async {
    if (_isSubmitting || !validateAndReveal(_formKey.currentState!)) return;
    setState(() => _isSubmitting = true);
    try {
      final auth = context.read<AuthProvider>();
      final repository = context.read<AuthRepository>();
      if (repository is MockAuthRepository) {
        await Future<void>.delayed(RegisterScreen.mockSubmitDelay);
      }
      if (_isRegistering) {
        final result = await auth.signUp(
          displayName: _nameController.text,
          username: _usernameController.text,
          email: _emailController.text,
          password: _passwordController.text,
        );
        if (result.emailConfirmationRequired) {
          _showMessage(
            'Check your email to confirm your account, then sign in.',
          );
          return;
        }
      } else {
        await auth.signIn(
          email: _emailController.text,
          password: _passwordController.text,
        );
      }
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(context, AppRoutes.feed, (_) => false);
    } catch (error) {
      if (mounted) _showMessage(AuthErrorMessages.forError(error));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showMessage(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
