/// departments.dart - the department list the website offers during registration.
library;

import '../api/api_client.dart';

typedef DepartmentOption = ({String value, String label});

Future<List<DepartmentOption>> fetchDepartments() async {
  try {
    final d = await api.get('/api/auth/department-options');
    return ((d['department_options'] as List?) ?? const [])
        .map((e) {
          final m = Map<String, dynamic>.from(e as Map);
          final value = '${m['value'] ?? ''}';
          return (value: value, label: '${m['label'] ?? value}');
        })
        .where((o) => o.value.isNotEmpty)
        .toList();
  } catch (_) {
    return const [];
  }
}
