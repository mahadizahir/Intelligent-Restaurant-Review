import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/app_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_logo_header.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/review_ui.dart';
import '../../widgets/role_toggle.dart';
import 'login_screen.dart';
import '../customer/customer_home_screen.dart';
import '../owner/owner_dashboard_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();
  bool _customer = true;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    _address.dispose();
    _phone.dispose();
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
    final error = await state.register(
      email: _email.text,
      password: _password.text,
      isOwner: !_customer,
      name: _name.text,
      address: _address.text,
      phone: _phone.text,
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
                  const AppLogoHeader(title: 'Create an account'),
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
                                        label: _customer
                                            ? 'Full name'
                                            : 'Restaurant or owner name',
                                        controller: _name,
                                        autofillHints: const [
                                          AutofillHints.name
                                        ],
                                        validator: (value) =>
                                            value!.trim().isEmpty
                                                ? 'Enter a name.'
                                                : null),
                                    const SizedBox(height: 12),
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
                                          AutofillHints.newPassword
                                        ],
                                        validator: (value) => value!.length < 6
                                            ? 'Use at least 6 characters.'
                                            : null,
                                        onSubmitted:
                                            _customer ? _submit : null),
                                    if (!_customer) ...[
                                      const SizedBox(height: 12),
                                      CustomTextField(
                                          label: 'Restaurant address',
                                          controller: _address,
                                          autofillHints: const [
                                            AutofillHints.streetAddressLine1
                                          ]),
                                      const SizedBox(height: 12),
                                      CustomTextField(
                                          label: 'Phone number',
                                          controller: _phone,
                                          keyboardType: TextInputType.phone,
                                          autofillHints: const [
                                            AutofillHints.telephoneNumber
                                          ],
                                          onSubmitted: _submit),
                                    ],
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
                                    : const Text('Create account'),
                              ),
                              const SizedBox(height: 8),
                              TextButton(
                                  onPressed: _saving
                                      ? null
                                      : () => _open(const LoginScreen()),
                                  child: const Text(
                                      'Already have an account? Sign in',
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
