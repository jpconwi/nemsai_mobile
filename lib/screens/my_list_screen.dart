/// my_list_screen.dart - My Reports (concerns + problems together) / Feedback / Reservations.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'package:url_launcher/url_launcher.dart';

import '../api/api_client.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/record_form.dart';
import '../widgets/skeleton.dart';

const _longText = ['description', 'message', 'purpose', 'additional_info', 'admin_response'];
const _scopeLabels = {'campus': 'Campus services', 'system': 'NEMSAI / application', 'technical': 'Technical issue'};

String _cellText(String key, Object? value) {
  final text = '${value ?? ''}';
  return key == 'feedback_scope' ? (_scopeLabels[text] ?? text) : text;
}

String _roomLabel(Map<String, dynamic> room) {
  final name = '${room['name'] ?? ''}'.trim();
  final id = '${room['room_id'] ?? ''}';
  return name.isEmpty ? id : '$name ($id)';
}

class MyListScreen extends StatefulWidget {
  const MyListScreen({super.key, required this.kind});
  final String kind; // reports (concerns + problems) | feedback | reservations

  @override
  State<MyListScreen> createState() => _MyListScreenState();
}

class _MyListScreenState extends State<MyListScreen> {
  Map<String, dynamic>? _data;
  String _error = '';
  bool _open = false;
  Map<String, dynamic>? _result;
  String _q = '';
  String _recordFilter = 'all'; // all | concern | problem (My Reports only)
  String _formKind = 'report'; // concern | report (My Reports only)

  Map<String, dynamic>? _selectedRoom; // reservations: room chosen from the directory
  final ScrollController _scroll = ScrollController();
  Timer? _timer;

  bool get _combined => widget.kind == 'reports';

  @override
  void initState() {
    super.initState();
    _load();
    // My Reports and Feedback refresh by themselves so admin updates show up (like the website)
    if (_combined || widget.kind == 'feedback') {
      _timer = Timer.periodic(const Duration(seconds: 30), (_) => _load());
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  void _reserveRoom(Map<String, dynamic> room) {
    setState(() {
      _selectedRoom = room;
      _open = true;
      _result = null;
    });
    if (_scroll.hasClients) {
      _scroll.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    }
  }

  Future<void> _load() async {
    try {
      final Map<String, dynamic> d;
      if (_combined) {
        final results = await Future.wait([api.get('/api/me/records/concerns'), api.get('/api/me/records/reports')]);
        d = _merge(Map<String, dynamic>.from(results[0] as Map), Map<String, dynamic>.from(results[1] as Map));
      } else {
        d = await api.get('/api/me/records/${widget.kind}');
      }
      if (mounted) {
        setState(() {
          _data = d;
          _error = '';
        });
      }
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  /// Concerns and problems in one list, newest first (same as the website's My Reports).
  Map<String, dynamic> _merge(Map<String, dynamic> concerns, Map<String, dynamic> reports) {
    List<Map<String, dynamic>> tag(Map<String, dynamic> src, String type) =>
        ((src['rows'] as List?) ?? const []).map((e) {
          final row = Map<String, dynamic>.from(e as Map);
          row['record_kind'] = type;
          row['record_category'] = '${row['concern_type'] ?? row['report_type'] ?? ''}';
          return row;
        }).toList();
    final rows = [...tag(concerns, 'concern'), ...tag(reports, 'problem')]
      ..sort((a, b) => '${b['created_at'] ?? ''}'.compareTo('${a['created_at'] ?? ''}'));
    return {
      'spec': {
        'title': 'My Reports',
        'intro': 'Submit and track campus concerns or problems.',
        'form': 'report',
        'image': true,
      },
      'rows': rows,
      'columns': [
        ['ID', 'id'],
        ['Submitted', 'created_at'],
        ['Type', 'record_category'],
        ['Location', 'location'],
        ['Description', 'description'],
        ['Status', 'status'],
      ],
      'image': true,
      'pdf': true,
    };
  }

  bool _matches(Map<String, dynamic> row) {
    if (_combined && _recordFilter != 'all' && row['record_kind'] != _recordFilter) return false;
    final words = _q.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    if (words.isEmpty) return true;
    final text = row.values.where((v) => v is String || v is num).join(' ').toLowerCase();
    return words.every(text.contains);
  }

  void _done(Map<String, dynamic> res) {
    setState(() => _result = res);
    Future.delayed(const Duration(milliseconds: 1600), () {
      if (!mounted) return;
      _load();
      setState(() {
        _open = false;
        _result = null;
        _selectedRoom = null;
      });
    });
  }

  Future<void> _showPhoto(String filename) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final Uint8List bytes = await api.bytes('/api/uploads/$filename');
      if (!mounted) return;
      showDialog<void>(
        context: context,
        builder: (_) => Dialog(
          backgroundColor: Colors.black,
          insetPadding: const EdgeInsets.all(12),
          child: InteractiveViewer(child: Image.memory(bytes, fit: BoxFit.contain)),
        ),
      );
    } on ApiError catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _openPdf(Object? id, String kind) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await api.openPdf('/api/pdf/$kind/$id', '$kind-$id');
    } on ApiError catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final spec = d == null ? null : Map<String, dynamic>.from(d['spec'] as Map);
    final title = widget.kind == 'feedback' ? 'Feedback & Suggestions' : (spec?['title'] as String? ?? _fallbackTitle(widget.kind));

    Widget body;
    if (_error.isNotEmpty && d == null) {
      body = ListView(padding: const EdgeInsets.all(16), children: [
        EmptyState(
          title: 'Could not load this page',
          text: _error,
          icon: Icons.cloud_off_outlined,
          action: FilledButton(
            onPressed: () {
              setState(() => _error = '');
              _load();
            },
            child: const Text('Try again'),
          ),
        ),
      ]);
    } else if (d == null) {
      body = const FormSkeleton();
    } else {
      body = _content(d, spec!);
    }

    return AppScaffold(
      title: title,
      current: '/${widget.kind}',
      body: body,
    );
  }

  String _fallbackTitle(String kind) => switch (kind) {
        'reports' => 'My Reports',
        'feedback' => 'Feedback',
        _ => 'Reservations',
      };

  Widget _content(Map<String, dynamic> d, Map<String, dynamic> spec) {
    final all = ((d['rows'] as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final columns = ((d['columns'] as List?) ?? const [])
        .map((c) => (c as List).map((e) => '$e').toList())
        .toList();
    final rows = all.where(_matches).toList();
    final form = _combined ? _formKind : spec['form'] as String;
    final hasImage = _combined ? d['image'] == true : spec['image'] == true;
    final hasPdf = d['pdf'] == true;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          PageTitle(widget.kind == 'feedback' ? 'Feedback & Suggestions' : '${spec['title']}',
              intro: widget.kind == 'feedback'
                  ? 'Share campus feedback, suggest improvements, or report an issue with NEMSAI or the app.'
                  : '${spec['intro']}'),
          FilledButton.icon(
            onPressed: () => setState(() => _open = !_open),
            icon: Icon(_open ? Icons.close : Icons.add),
            label: Text(_open ? 'Close form' : (_combined ? 'New report' : (widget.kind == 'feedback' ? 'New feedback or suggestion' : 'New $form'))),
          ),
          if (_open) ...[
            const SizedBox(height: 14),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (_combined) ...[
                  DropdownButtonFormField<String>(
                    value: _formKind,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Submit as'),
                    items: const [
                      DropdownMenuItem(
                          value: 'concern',
                          child: Text('Concern - facility or service problem', overflow: TextOverflow.ellipsis)),
                      DropdownMenuItem(
                          value: 'report',
                          child: Text('Problem - incident or safety/security issue', overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: (v) => setState(() => _formKind = v ?? 'report'),
                  ),
                  const SizedBox(height: 14),
                ],
                if (_selectedRoom != null && widget.kind == 'reservations')
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text.rich(TextSpan(
                      text: 'Selected room: ',
                      style: const TextStyle(color: C.muted, fontSize: 13),
                      children: [
                        TextSpan(
                            text: _roomLabel(_selectedRoom!),
                            style: const TextStyle(fontWeight: FontWeight.w700, color: C.ink)),
                      ],
                    )),
                  ),
                RecordForm(
                  key: ValueKey('$form-${_selectedRoom?['id'] ?? 'none'}'),
                  kind: form,
                  prefill: (widget.kind == 'reservations' && _selectedRoom != null)
                      ? {'facility': _roomLabel(_selectedRoom!)}
                      : null,
                  onSuccess: _done,
                ),
                if (_result != null) ...[
                  const SizedBox(height: 12),
                  SuccessCard(result: _result!),
                  const SizedBox(height: 4),
                  const Text('Reloading your list...', style: TextStyle(color: C.muted, fontSize: 13)),
                ],
              ]),
            ),
          ],
          if (widget.kind == 'reservations') ...[
            const SizedBox(height: 14),
            _RoomDirectory(onReserve: _reserveRoom),
          ],
          const SizedBox(height: 22),
          const Text('Your submissions',
              style: TextStyle(fontFamily: serif, fontSize: 19, fontWeight: FontWeight.w700, color: C.blueDeep)),
          const SizedBox(height: 8),
          if (_combined) ...[
            DropdownButtonFormField<String>(
              value: _recordFilter,
              decoration: const InputDecoration(labelText: 'Filter by type'),
              items: const [
                DropdownMenuItem(value: 'all', child: Text('All records')),
                DropdownMenuItem(value: 'concern', child: Text('Concerns')),
                DropdownMenuItem(value: 'problem', child: Text('Problems')),
              ],
              onChanged: (v) => setState(() => _recordFilter = v ?? 'all'),
            ),
            const SizedBox(height: 10),
          ],
          if (all.length > 4 || _q.isNotEmpty) ...[
            TextField(
              decoration: InputDecoration(
                hintText: 'Search your submissions...',
                prefixIcon: const Icon(Icons.search),
                suffixText: _q.isEmpty ? '${all.length} items' : '${rows.length} of ${all.length}',
              ),
              onChanged: (v) => setState(() => _q = v),
            ),
            const SizedBox(height: 10),
          ],
          if (rows.isNotEmpty)
            for (final r in rows) ...[
              _recordCard(r, columns, hasImage, hasPdf),
              const SizedBox(height: 10),
            ]
          else if ((_q.isNotEmpty || (_combined && _recordFilter != 'all')) && all.isNotEmpty)
            EmptyState(
                title: 'No matches',
                text: _q.isNotEmpty ? 'Nothing matches "$_q".' : 'You have no records of this type yet.')
          else
            EmptyState(
              title: 'Nothing yet',
              text: 'You have not submitted anything here yet.',
              action: FilledButton(onPressed: () => setState(() => _open = true), child: Text(_combined ? 'New report' : 'New $form')),
            ),
        ],
      ),
    );
  }

  /// Pending -> Under review -> In progress -> Resolved (or Rejected), like the website.
  Widget _progress(String status) {
    final s = status.trim().toLowerCase();
    if (s == 'rejected') {
      return const Row(children: [
        Icon(Icons.cancel_outlined, color: C.error, size: 18),
        SizedBox(width: 6),
        Text('Rejected', style: TextStyle(color: C.error, fontWeight: FontWeight.w700)),
      ]);
    }
    const steps = ['Pending', 'Under review', 'In progress', 'Resolved'];
    final current = s == 'resolved' ? 3 : (s == 'in progress' ? 2 : (s == 'under review' ? 1 : 0));
    return Row(children: [
      for (var i = 0; i < steps.length; i++)
        Expanded(
          child: Column(children: [
            Row(children: [
              Expanded(
                  child: Container(
                      height: 3, color: i == 0 ? Colors.transparent : (i <= current ? C.blue : C.line))),
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i <= current ? C.blue : Colors.white,
                  border: Border.all(color: i <= current ? C.blue : C.line, width: 2),
                ),
              ),
              Expanded(
                  child: Container(
                      height: 3,
                      color: i == steps.length - 1 ? Colors.transparent : (i < current ? C.blue : C.line))),
            ]),
            const SizedBox(height: 4),
            Text(steps[i],
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 10.5,
                    color: i <= current ? C.blueDeep : C.muted,
                    fontWeight: i == current ? FontWeight.w700 : FontWeight.w500)),
          ]),
        ),
    ]);
  }

  Widget _recordCard(Map<String, dynamic> r, List<List<String>> columns, bool hasImage, bool hasPdf) {
    final status = columns.where((c) => c.length > 1 && c[1] == 'status').isEmpty ? null : '${r['status'] ?? ''}';
    final image = '${r['image_filename'] ?? ''}';
    return Panel(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('#${padId(r['id'])}', style: const TextStyle(fontWeight: FontWeight.w800, color: C.blueDeep)),
          if (r['record_kind'] != null) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: r['record_kind'] == 'concern' ? const Color(0xFFEDF3F8) : const Color(0xFFE3EDF5),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(r['record_kind'] == 'concern' ? 'Concern' : 'Problem',
                  style: TextStyle(
                      color: r['record_kind'] == 'concern' ? const Color(0xFF3C5D78) : const Color(0xFF234F75),
                      fontWeight: FontWeight.w700,
                      fontSize: 12)),
            ),
          ],
          const Spacer(),
          if (status != null && status.isNotEmpty) StatusBadge(status),
        ]),
        const SizedBox(height: 8),
        for (final c in columns)
          if (c.length > 1 && c[1] != 'status' && c[1] != 'id' && '${r[c[1]] ?? ''}'.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 104, child: Text(c[0], style: const TextStyle(color: C.muted, fontSize: 13))),
                Expanded(
                  child: Text(_cellText(c[1], r[c[1]]),
                      style: TextStyle(fontSize: _longText.contains(c[1]) ? 13.5 : 14.5, height: 1.35)),
                ),
              ]),
            ),
        if (r['latitude'] != null && r['longitude'] != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => launchUrl(Uri.parse('https://www.google.com/maps?q=${r['latitude']},${r['longitude']}'),
                  mode: LaunchMode.externalApplication),
              icon: const Icon(Icons.place_outlined, size: 18),
              label: const Text('Open map pin'),
            ),
          ),
        if (r['record_kind'] != null) ...[
          const SizedBox(height: 8),
          _progress(status ?? 'Pending'),
        ],
        if ('${r['admin_feedback'] ?? ''}'.trim().isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: '${r['status']}'.toLowerCase() == 'rejected' ? const Color(0xFFFBE0E2) : const Color(0xFFEDF4FA),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text.rich(TextSpan(
              text: 'Admin update: ',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              children: [TextSpan(text: '${r['admin_feedback']}', style: const TextStyle(fontWeight: FontWeight.w400))],
            )),
          ),
        ],
        if ((hasImage && image.isNotEmpty) || hasPdf || ('${r['status']}' == 'Resolved' && '${r['resolution_image_filename'] ?? ''}'.isNotEmpty)) ...[
          const SizedBox(height: 6),
          Wrap(spacing: 8, children: [
            if (hasImage && image.isNotEmpty)
              TextButton.icon(
                onPressed: () => _showPhoto(image),
                icon: const Icon(Icons.image_outlined, size: 18),
                label: const Text('View photo'),
              ),
            if ('${r['status']}' == 'Resolved' && '${r['resolution_image_filename'] ?? ''}'.isNotEmpty)
              TextButton.icon(
                onPressed: () => _showPhoto('${r['resolution_image_filename']}'),
                icon: const Icon(Icons.build_circle_outlined, size: 18),
                label: const Text('Completion photo'),
              ),
            if (hasPdf)
              TextButton.icon(
                onPressed: () => _openPdf(r['id'], r['record_kind'] == null ? widget.kind : (r['record_kind'] == 'concern' ? 'concerns' : 'reports')),
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                label: const Text('PDF'),
              ),
          ]),
        ],
      ]),
    );
  }
}


/// Instructors: browse the campus rooms and pick one for a reservation (port of RoomDirectory in MyList.jsx).
String _normalizeBuilding(String value) => value
    .trim()
    .replaceFirst(RegExp(r'\s+(?:building|department)(?=\s*\d*$)', caseSensitive: false), '')
    .replaceAllMapped(RegExp(r'(\D)\s+(\d)'), (m) => '${m[1]}${m[2]}')
    .toLowerCase();

class _RoomDirectory extends StatefulWidget {
  const _RoomDirectory({required this.onReserve});
  final void Function(Map<String, dynamic> room) onReserve;

  @override
  State<_RoomDirectory> createState() => _RoomDirectoryState();
}

class _RoomDirectoryState extends State<_RoomDirectory> {
  List<Map<String, dynamic>>? _rooms;
  List<Map<String, String>> _buildings = const [];
  String _error = '';
  String _building = '';
  String _availability = '';
  int _limit = 15;

  @override
  void initState() {
    super.initState();
    _load();
  }

  List<Map<String, String>> _options(Object? raw) => ((raw as List?) ?? const []).map((e) {
        final m = Map<String, dynamic>.from(e as Map);
        return {'value': '${m['value'] ?? ''}', 'label': '${m['label'] ?? m['value'] ?? ''}'};
      }).toList();

  Future<void> _load() async {
    try {
      final d = await api.get('/api/rooms');
      if (!mounted) return;
      setState(() {
        _rooms = ((d['rows'] as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _buildings = _options(d['building_options']);
        _error = '';
      });
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  ({Color bg, Color fg}) _statusColors(String status) {
    final s = status.trim().toLowerCase();
    if (s == 'available') return (bg: const Color(0xFFDFF3E1), fg: const Color(0xFF1E6B2A));
    if (s == 'not available') return (bg: const Color(0xFFFBE0E2), fg: C.error);
    if (s == 'in use') return (bg: const Color(0xFFE3EDF5), fg: const Color(0xFF234F75));
    return (bg: const Color(0xFFEDF3F8), fg: const Color(0xFF3C5D78));
  }

  @override
  Widget build(BuildContext context) {
    final rooms = _rooms;
    final wanted = _normalizeBuilding(_building);
    final visible = (rooms ?? const <Map<String, dynamic>>[])
        .where((r) =>
            (_building.isEmpty || _normalizeBuilding('${r['building'] ?? ''}') == wanted) &&
            (_availability.isEmpty || r['status'] == _availability))
        .toList();

    Widget dropdown(String label, String value, List<DropdownMenuItem<String>> items, void Function(String) onChanged) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: DropdownButtonFormField<String>(
            value: value,
            isExpanded: true,
            decoration: InputDecoration(labelText: label),
            items: items,
            onChanged: (v) => setState(() {
              onChanged(v ?? '');
              _limit = 15;
            }),
          ),
        );

    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Browse rooms',
            style: TextStyle(fontFamily: serif, fontSize: 19, fontWeight: FontWeight.w700, color: C.blueDeep)),
        const SizedBox(height: 2),
        const Text('View room details and choose a room to include in your reservation request.',
            style: TextStyle(color: C.muted, fontSize: 13)),
        const SizedBox(height: 12),
        dropdown('Building', _building, [
          const DropdownMenuItem(value: '', child: Text('All buildings')),
          for (final o in _buildings)
            DropdownMenuItem(value: o['value']!, child: Text(o['label']!, overflow: TextOverflow.ellipsis)),
        ], (v) => _building = v),
        dropdown('Availability', _availability, const [
          DropdownMenuItem(value: '', child: Text('All statuses')),
          DropdownMenuItem(value: 'Available', child: Text('Available')),
          DropdownMenuItem(value: 'In Use', child: Text('In Use')),
          DropdownMenuItem(value: 'Under Maintenance', child: Text('Under Maintenance')),
          DropdownMenuItem(value: 'Not Available', child: Text('Not Available')),
        ], (v) => _availability = v),
        if (rooms != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('${visible.length} of ${rooms.length} rooms', style: const TextStyle(color: C.muted, fontSize: 13)),
          ),
        if (_error.isNotEmpty)
          Message(_error, isError: true)
        else if (rooms == null)
          const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator()))
        else if (visible.isEmpty)
          const Text('No rooms match those filters.', style: TextStyle(color: C.muted))
        else ...[
          for (final room in visible.take(_limit)) ...[
            _roomCard(room),
            const SizedBox(height: 8),
          ],
          if (visible.length > _limit)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(() => _limit += 15),
                child: Text('Show more (${visible.length - _limit} left)'),
              ),
            ),
        ],
      ]),
    );
  }

  Widget _roomCard(Map<String, dynamic> room) {
    final status = '${room['status'] ?? ''}';
    final colors = _statusColors(status);
    final name = '${room['name'] ?? ''}'.trim().isEmpty ? '${room['room_id'] ?? ''}' : '${room['name']}';
    final place = [room['building'], room['floor']].where((e) => '${e ?? ''}'.isNotEmpty).join(' · ');
    final upcoming = ((room['upcoming_reservations'] as List?) ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final details = <MapEntry<String, String>>[
      if ('${room['room_type'] ?? ''}'.isNotEmpty) MapEntry('Type', '${room['room_type']}'),
      if ('${room['floor'] ?? ''}'.isNotEmpty) MapEntry('Floor', '${room['floor']}'),
      if ('${room['capacity'] ?? ''}'.isNotEmpty) MapEntry('Capacity', '${room['capacity']}'),
      if ('${room['equipment'] ?? ''}'.isNotEmpty) MapEntry('Equipment', '${room['equipment']}'),
      if (status.isNotEmpty) MapEntry('Availability', status),
      if (status == 'Available') ...[
        MapEntry('Days available', '${room['available_days'] ?? ''}'.isEmpty ? 'Schedule not set' : '${room['available_days']}'),
        MapEntry('Available time', '${room['available_time'] ?? ''}'.isEmpty ? 'Schedule not set' : '${room['available_time']}'),
      ],
    ];
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: C.blueSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: C.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Text(name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: C.blueDeep)),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(color: colors.bg, borderRadius: BorderRadius.circular(999)),
            child: Text(status.isEmpty ? 'Availability not set' : status,
                style: TextStyle(color: colors.fg, fontWeight: FontWeight.w700, fontSize: 12)),
          ),
        ]),
        const SizedBox(height: 4),
        Text(place.isEmpty ? 'Location not listed' : place, style: const TextStyle(fontSize: 13.5)),
        for (final u in upcoming)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: u['status'] == 'Approved' ? const Color(0xFFFBE0E2) : const Color(0xFFEDF3F8),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '${u['status'] == 'Approved' ? 'Already reserved' : 'Reservation pending'}'
                ' · ${u['date']} · ${u['start_time']}–${u['end_time']}',
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: u['status'] == 'Approved' ? C.error : const Color(0xFF3C5D78)),
              ),
            ),
          ),
        if (details.isNotEmpty)
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: EdgeInsets.zero,
              dense: true,
              title: const Text('View room details',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: C.blue)),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final e in details)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Text.rich(TextSpan(
                      text: '${e.key}: ',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                      children: [TextSpan(text: e.value, style: const TextStyle(fontWeight: FontWeight.w400))],
                    )),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 4),
        FilledButton.tonal(onPressed: () => widget.onReserve(room), child: const Text('Reserve this room')),
      ]),
    );
  }
}
