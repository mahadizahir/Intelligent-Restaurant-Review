import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/app_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_logo_header.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/review_ui.dart';
import '../../widgets/role_toggle.dart';
import 'register_screen.dart';
import '../customer/customer_home_screen.dart';
import '../owner/owner_dashboard_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _customer = true;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    final state = context.read<AppState>();
    final error = await state.login(
      email: _email.text,
      password: _password.text,
      isOwner: !_customer,
    );
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _saving = false;
        _error = error;
      });
      return;
    }
    _open(state.isOwner
        ? const OwnerDashboardScreen()
        : const CustomerHomeScreen());
  }

  void _open(Widget screen) => Navigator.pushAndRemoveUntil(
      context, MaterialPageRoute(builder: (_) => screen), (_) => false);

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_saving,
        child: Scaffold(
          body: SafeArea(
            child: PageWidth(
              width: 480,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  const AppLogoHeader(title: 'Welcome back'),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: AutofillGroup(
                        child: Form(
                          key: _form,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              RoleToggle(
                                  isCustomer: _customer,
                                  onToggle: _saving
                                      ? null
                                      : (v) => setState(() {
                                            _customer = v;
                                            _error = null;
                                          })),
                              const SizedBox(height: 20),
                              IgnorePointer(
                                ignoring: _saving,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    CustomTextField(
                                        label: 'Email',
                                        controller: _email,
                                        keyboardType:
                                            TextInputType.emailAddress,
                                        autofillHints: const [
                                          AutofillHints.email
                                        ],
                                        validator: (value) =>
                                            !RegExp(r'^[^@\s]+@[^@\s]+$')
                                                    .hasMatch(value!.trim())
                                                ? 'Enter a valid email.'
                                                : null),
                                    const SizedBox(height: 12),
                                    CustomTextField(
                                        label: 'Password',
                                        controller: _password,
                                        password: true,
                                        autofillHints: const [
                                          AutofillHints.password
                                        ],
                                        validator: (value) => value!.isEmpty
                                            ? 'Enter your password.'
                                            : null,
                                        onSubmitted: _submit),
                                  ],
                                ),
                              ),
                              if (_error != null) ...[
                                const SizedBox(height: 12),
                                Semantics(
                                    liveRegion: true,
                                    child: Text(_error!,
                                        style: const TextStyle(
                                            color: AppColors.negative))),
                              ],
                              const SizedBox(height: 18),
                              FilledButton(
                                onPressed: _saving ? null : _submit,
                                child: _saving
                                    ? const SizedBox.square(
                                        dimension: 18,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            semanticsLabel:
                                                'Submitting account details'))
                                    : const Text('Sign in'),
                              ),
                              const SizedBox(height: 8),
                              TextButton(
                                  onPressed: _saving
                                      ? null
                                      : () => _open(const RegisterScreen()),
                                  child: const Text('Create an account',
                                      textAlign: TextAlign.center)),
                              if (_customer)
                                OutlinedButton(
                                    onPressed: _saving
                                        ? null
                                        : () =>
                                            _open(const CustomerHomeScreen()),
                                    child: const Text('Browse as guest')),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
