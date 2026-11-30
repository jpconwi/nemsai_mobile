/// department_field.dart - "Department" dropdown filled from the server (a text box if the list cannot load).
library;

import 'package:flutter/material.dart';

import '../util/departments.dart';

class DepartmentField extends StatefulWidget {
  const DepartmentField({super.key, required this.value, required this.onChanged, this.disabled = false});
  final String value;
  final ValueChanged<String> onChanged;
  final bool disabled;

  @override
  State<DepartmentField> createState() => _DepartmentFieldState();
}

class _DepartmentFieldState extends State<DepartmentField> {
  List<DepartmentOption>? _options; // null = still loading

  @override
  void initState() {
    super.initState();
    fetchDepartments().then((o) {
      if (mounted) setState(() => _options = o);
    });
  }

  @override
  Widget build(BuildContext context) {
    final options = _options;
    if (options != null && options.isEmpty) {
      return TextField(
        enabled: !widget.disabled,
        maxLength: 120,
        decoration: const InputDecoration(labelText: 'Department', counterText: ''),
        onChanged: widget.onChanged,
      );
    }
    final list = options ?? const <DepartmentOption>[];
    return DropdownButtonFormField<String>(
      value: list.any((o) => o.value == widget.value) ? widget.value : null,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: 'Department',
        hintText: options == null ? 'Loading departments...' : 'Select department',
      ),
      items: [
        for (final o in list) DropdownMenuItem(value: o.value, child: Text(o.label, overflow: TextOverflow.ellipsis)),
      ],
      onChanged: (widget.disabled || options == null) ? null : (v) => widget.onChanged(v ?? ''),
    );
  }
}
