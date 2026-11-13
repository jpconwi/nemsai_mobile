/// common.dart - small shared pieces: scaffold with menu, panels, badges, empty states, messages.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/auth_state.dart';
import '../screens/chat_screen.dart';
import '../screens/faculty_screen.dart';
import '../screens/home_screen.dart';
import '../screens/my_list_screen.dart';
import '../screens/notifications_screen.dart';
import '../screens/profile_screen.dart';
import '../theme.dart';

/// White rounded box with a thin border (the website's .card).
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.color = Colors.white});
  final Widget child;
  final EdgeInsets padding;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: C.line),
        ),
        child: child,
      );
}

class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 48});
  final double size;
  @override
  Widget build(BuildContext context) => Image.asset('assets/logo.png', width: size, height: size);
}

class PageTitle extends StatelessWidget {
  const PageTitle(this.title, {super.key, this.intro});
  final String title;
  final String? intro;
  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(fontFamily: serif, fontSize: 25, fontWeight: FontWeight.w700, color: C.blueDeep)),
          if (intro != null) ...[
            const SizedBox(height: 6),
            Text(intro!, style: const TextStyle(color: C.muted, height: 1.4)),
          ],
          const SizedBox(height: 14),
        ],
      );
}

class Message extends StatelessWidget {
  const Message(this.text, {super.key, this.isError = false, this.isOk = false});
  final String text;
  final bool isError;
  final bool isOk;
  @override
  Widget build(BuildContext context) {
    final color = isError ? C.error : (isOk ? const Color(0xFF2E7D32) : C.blue);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isOk ? C.okBg : Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: C.line),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(width: 4, height: 20, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: TextStyle(color: isError ? C.error : C.ink))),
      ]),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.title, this.text, this.icon = Icons.inbox_outlined, this.action});
  final String title;
  final String? text;
  final IconData icon;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 16),
        child: Column(children: [
          CircleAvatar(radius: 28, backgroundColor: C.blueSoft, child: Icon(icon, color: C.blue, size: 28)),
          const SizedBox(height: 12),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: C.blueDeep)),
          if (text != null) ...[
            const SizedBox(height: 4),
            Text(text!, textAlign: TextAlign.center, style: const TextStyle(color: C.muted)),
          ],
          if (action != null) ...[const SizedBox(height: 14), action!],
        ]),
      );
}

/// Coloured pill for a record status (Pending, Approved, ...).
class StatusBadge extends StatelessWidget {
  const StatusBadge(this.status, {super.key});
  final String status;
  @override
  Widget build(BuildContext context) {
    final s = status.toLowerCase();
    Color bg = C.blueSoft, fg = C.blue;
    if (s.contains('review') || s.contains('progress')) {
      bg = const Color(0xFFE3EDF5);
      fg = const Color(0xFF234F75);
    } else if (s.contains('pending') || s.contains('absent')) {
      bg = const Color(0xFFEDF3F8);
      fg = const Color(0xFF3C5D78);
    } else if (s.contains('approved') || s.contains('resolved') || s.contains('done') ||
        s.contains('complete') || s.contains('available') || s.contains('closed')) {
      bg = const Color(0xFFDFF3E1);
      fg = const Color(0xFF1E6B2A);
    } else if (s.contains('reject') || s.contains('denied') || s.contains('cancel') || s.contains('declin')) {
      bg = const Color(0xFFFBE0E2);
      fg = C.error;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(status, style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 12)),
    );
  }
}

/// Shown on top of every signed-in screen when the (free-tier) server is slow to answer.
class SlowServerBanner extends StatelessWidget {
  const SlowServerBanner({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: api.slow,
        builder: (context, slow, _) => AnimatedSize(
          duration: const Duration(milliseconds: 200),
          child: slow
              ? Container(
                  width: double.infinity,
                  color: const Color(0xFFFFF3CD),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: const Row(children: [
                    SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text('Waking up the server - the first request can take up to a minute.',
                          style: TextStyle(fontSize: 13, color: Color(0xFF5C4400))),
                    ),
                  ]),
                )
              : const SizedBox(width: double.infinity),
        ),
      );
}

typedef _Dest = ({String label, IconData icon, Widget Function() page});

Map<String, _Dest> _destinations() => {
      '/': (label: 'Home', icon: Icons.home_outlined, page: () => const HomeScreen()),
      '/notifications': (label: 'Notifications', icon: Icons.notifications_none, page: () => const NotificationsScreen()),
      '/ai': (label: 'NEMSAI Assistant', icon: Icons.chat_bubble_outline, page: () => const ChatScreen()),
      '/reports': (label: 'My Reports', icon: Icons.description_outlined, page: () => const MyListScreen(kind: 'reports')),
      '/feedback': (label: 'Feedback & Suggestions', icon: Icons.rate_review_outlined, page: () => const MyListScreen(kind: 'feedback')),
      '/reservations': (label: 'Reservations', icon: Icons.event_available_outlined, page: () => const MyListScreen(kind: 'reservations')),
      '/faculty': (label: 'Faculty Availability', icon: Icons.school_outlined, page: () => const FacultyScreen()),
      '/profile': (label: 'Profile', icon: Icons.person_outline, page: () => const ProfileScreen()),
    };

/// Same menu items the website shows for each role (see NAV in backend security.py).
List<String> navFor(String? role) => [
      '/', '/notifications', '/ai', '/reports',
      if (role == 'instructor') '/faculty',
      '/feedback',
      if (role == 'instructor') '/reservations',
      '/profile',
    ];

/// Move to a menu destination while keeping Home at the bottom of the stack.
void goTo(BuildContext context, String path) {
  final dest = _destinations()[path];
  final nav = Navigator.of(context);
  if (dest == null || path == '/') {
    nav.popUntil((r) => r.isFirst);
    return;
  }
  nav.pushAndRemoveUntil(MaterialPageRoute<void>(builder: (_) => dest.page()), (r) => r.isFirst);
}

/// Lets the drawer's "New chat" button reset the chat screen when it is already open.
final ValueNotifier<int> newChatSignal = ValueNotifier<int>(0);

String _initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  final first = parts.first[0];
  final last = parts.length > 1 ? parts.last[0] : '';
  return (first + last).toUpperCase();
}

String _roleLabel(String? role) => (role ?? '').replaceAll('_', ' ').toUpperCase();

/// Chat actions started from the side menu (the open chat screen listens to these).
final ValueNotifier<int?> openChatSignal = ValueNotifier<int?>(null);
final ValueNotifier<int?> deletedChatSignal = ValueNotifier<int?>(null);

/// Side menu, laid out like the website's sidebar: New chat, Menu, My records, Account,
/// Recent chats, then the signed-in user and Logout.
class _AppDrawer extends StatelessWidget {
  const _AppDrawer({required this.current});
  final String current; // path of the open screen, highlighted in the list

  static const _label = Color(0xFFBFD6EE);
  static const _idle = Color(0xFFE6F0FA);

  List<(String, List<String>)> _sections(String? role) {
    final instructor = role == 'instructor';
    return [
      ('Menu', ['/', '/notifications', '/ai']),
      ('My records', ['/reports', if (instructor) '/faculty', '/feedback', if (instructor) '/reservations']),
      ('Account', ['/profile']),
    ];
  }

  Widget _heading(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 4),
        child: Text(text, style: const TextStyle(color: _label, fontSize: 12, fontWeight: FontWeight.w700)),
      );

  Widget _item(BuildContext context, String path, _Dest dest) {
    final active = path == current;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Material(
        color: active ? Colors.white : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            Navigator.of(context).pop(); // close the drawer
            if (path != current) goTo(context, path);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
            child: Row(children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: active ? C.blueSoft : const Color(0x26FFFFFF),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(dest.icon, size: 19, color: active ? C.blueDeep : _idle),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(dest.label,
                    style: TextStyle(
                        color: active ? C.blueDeep : _idle,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                        fontSize: 14.5)),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthState>().user;
    final dests = _destinations();
    return Drawer(
      backgroundColor: C.blueDeep,
      child: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
            child: Row(children: [
              const AppLogo(size: 40),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('NEMSAI',
                      style: TextStyle(color: Colors.white, fontFamily: serif, fontWeight: FontWeight.w700, fontSize: 18)),
                  Text('NEMSU Tandag', style: TextStyle(color: Color(0xFFBFE4FF), fontSize: 12.5)),
                ]),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_left, color: _idle),
                tooltip: 'Close menu',
                onPressed: () => Navigator.of(context).pop(),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF3B7FD0),
                  foregroundColor: Colors.white,
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () {
                  Navigator.of(context).pop();
                  if (current == '/ai') {
                    newChatSignal.value++;
                  } else {
                    goTo(context, '/ai');
                  }
                },
                icon: const Icon(Icons.add, size: 22),
                label: const Text('New chat', style: TextStyle(fontSize: 16)),
              ),
            ),
          ),
          Expanded(
            child: ListView(padding: const EdgeInsets.only(bottom: 8), children: [
              for (final section in _sections(user?.role)) ...[
                _heading(section.$1),
                for (final path in section.$2)
                  if (dests[path] != null) _item(context, path, dests[path]!),
              ],
              const Padding(
                padding: EdgeInsets.fromLTRB(14, 12, 14, 0),
                child: Divider(color: Colors.white24, height: 1),
              ),
              _heading('Recent chats'),
              _RecentChats(current: current, onClose: () => Navigator.of(context).pop()),
            ]),
          ),
          if (user != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 2),
              child: Material(
                color: Colors.white12,
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Row(children: [
                    CircleAvatar(
                      radius: 19,
                      backgroundColor: Colors.white,
                      child: Text(_initials(user.name),
                          style: const TextStyle(color: C.blueDeep, fontWeight: FontWeight.w800, fontSize: 12.5)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(user.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13.5)),
                        Text(user.email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Color(0xFFBFE4FF), fontSize: 11.5)),
                        if (user.role != null)
                          Container(
                            margin: const EdgeInsets.only(top: 4),
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999)),
                            child: Text(_roleLabel(user.role),
                                style: const TextStyle(
                                    color: C.blueDeep, fontWeight: FontWeight.w800, fontSize: 10, letterSpacing: 0.4)),
                          ),
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () async {
                Navigator.of(context).pop();
                await context.read<AuthState>().logout();
              },
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                child: Row(children: [
                  Icon(Icons.logout, size: 20, color: _idle),
                  SizedBox(width: 14),
                  Text('Logout', style: TextStyle(color: _idle, fontWeight: FontWeight.w600, fontSize: 14.5)),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// "Recent chats" box in the side menu (saved chats are deleted automatically after a few days).
class _RecentChats extends StatefulWidget {
  const _RecentChats({required this.current, required this.onClose});
  final String current;
  final VoidCallback onClose;

  @override
  State<_RecentChats> createState() => _RecentChatsState();
}

class _RecentChatsState extends State<_RecentChats> {
  List<Map<String, dynamic>>? _chats;
  bool _failed = false;
  int _keepDays = 3;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await api.get('/api/chats');
      if (!mounted) return;
      setState(() {
        _chats = ((d['chats'] as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _keepDays = (d['keep_days'] as num?)?.toInt() ?? 3;
      });
    } on ApiError {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _delete(int id) async {
    try {
      await api.delete('/api/chats/$id');
    } on ApiError {/* already gone */}
    if (!mounted) return;
    setState(() => _chats?.removeWhere((c) => c['id'] == id));
    deletedChatSignal.value = id;
  }

  void _open(int id) {
    widget.onClose();
    openChatSignal.value = id;
    if (widget.current != '/ai') goTo(context, '/ai');
  }

  @override
  Widget build(BuildContext context) {
    final chats = _chats;
    const idle = _AppDrawer._idle;
    final Widget content;
    if (chats == null && !_failed) {
      content = const Center(
        child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white70)),
      );
    } else if (chats == null || chats.isEmpty) {
      content = Column(children: [
        const Icon(Icons.chat_bubble_outline, size: 16, color: idle),
        const SizedBox(height: 6),
        Text(_failed ? 'Could not load your chats.' : 'No saved chats yet.\nAsk something and it shows up here.',
            textAlign: TextAlign.center, style: const TextStyle(color: idle, fontSize: 13, height: 1.4)),
      ]);
    } else {
      content = Column(children: [
        for (final c in chats.take(8))
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => _open((c['id'] as num).toInt()),
            child: Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Row(children: [
                Expanded(
                  child: Text('${c['title']}',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 13.5)),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 17, color: idle),
                  tooltip: 'Delete chat',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _delete((c['id'] as num).toInt()),
                ),
              ]),
            ),
          ),
      ]);
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(border: Border.all(color: Colors.white24), borderRadius: BorderRadius.circular(12)),
          child: content,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
          child: Text('Chats are deleted automatically after $_keepDays days.',
              style: const TextStyle(color: _AppDrawer._label, fontSize: 12.5)),
        ),
      ]),
    );
  }
}

class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    required this.title,
    required this.body,
    required this.current,
    this.actions,
    this.resizeForKeyboard = true,
  });
  final String title;
  final Widget body;
  final String current; // path of this screen, to highlight it in the menu
  final List<Widget>? actions;
  final bool resizeForKeyboard;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    final user = auth.user;
    return Scaffold(
      resizeToAvoidBottomInset: resizeForKeyboard,
      appBar: AppBar(
        title: Text(title),
        actions: [
          ...?actions,
          if (user != null)
            Padding(
              padding: const EdgeInsets.only(right: 12, left: 4),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => goTo(context, '/profile'),
                child: CircleAvatar(
                  radius: 16,
                  backgroundColor: Colors.white24,
                  child: Text(_initials(user.name),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
                ),
              ),
            ),
        ],
      ),
      drawer: _AppDrawer(current: current),
      body: Column(children: [
        const SlowServerBanner(),
        Expanded(child: body),
      ]),
    );
  }
}

String slug(Object? v) => '$v'.toLowerCase().replaceAll(' ', '-');
String padId(Object? id) => '$id'.padLeft(4, '0');

String two(int n) => n.toString().padLeft(2, '0');
String isoDate(DateTime d) => '${d.year}-${two(d.month)}-${two(d.day)}';
String clock(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '$h:${two(d.minute)} ${d.hour < 12 ? 'AM' : 'PM'}';
}
