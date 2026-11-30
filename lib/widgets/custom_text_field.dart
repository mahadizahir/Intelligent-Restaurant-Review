import 'package:flutter/material.dart';

class CustomTextField extends StatefulWidget {
  const CustomTextField({
    super.key,
    required this.label,
    required this.controller,
    this.keyboardType = TextInputType.text,
    this.password = false,
    this.autofillHints,
    this.validator,
    this.onSubmitted,
  });

  final String label;
  final TextEditingController controller;
  final TextInputType keyboardType;
  final bool password;
  final Iterable<String>? autofillHints;
  final String? Function(String?)? validator;
  final VoidCallback? onSubmitted;

  @override
  State<CustomTextField> createState() => _CustomTextFieldState();
}

class _CustomTextFieldState extends State<CustomTextField> {
  bool _showPassword = false;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: widget.controller,
        keyboardType: widget.keyboardType,
        obscureText: widget.password && !_showPassword,
        autocorrect: !widget.password,
        autofillHints: widget.autofillHints,
        validator: widget.validator,
        textInputAction: widget.onSubmitted == null
            ? TextInputAction.next
            : TextInputAction.done,
        onFieldSubmitted: (_) => widget.onSubmitted?.call(),
        decoration: InputDecoration(
          labelText: widget.label,
          suffixIcon: widget.password
              ? IconButton(
                  tooltip: _showPassword ? 'Hide password' : 'Show password',
                  onPressed: () =>
                      setState(() => _showPassword = !_showPassword),
                  icon: Icon(_showPassword
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined),
                )
              : null,
        ),
      );
}
