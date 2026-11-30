import 'package:flutter/material.dart';

class RoleToggle extends StatelessWidget {
  const RoleToggle(
      {super.key, required this.isCustomer, required this.onToggle});
  final bool isCustomer;
  final ValueChanged<bool>? onToggle;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: true, label: Text('Customer')),
            ButtonSegment(value: false, label: Text('Owner')),
          ],
          selected: {isCustomer},
          onSelectionChanged:
              onToggle == null ? null : (roles) => onToggle!(roles.single),
        ),
      );
}
