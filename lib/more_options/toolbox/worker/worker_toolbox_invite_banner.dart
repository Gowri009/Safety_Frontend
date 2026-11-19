import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../services/app_toast.dart';
import 'worker_toolbox_service.dart';

/// Shows new toolbox meeting invites on the worker dashboard.
///
/// Checks the server when the dashboard opens and then every minute while the
/// app is open. A pop-up alert is shown once per new invite; the banner stays
/// until the worker opens their meetings list.
class WorkerToolboxInviteBanner extends StatefulWidget {
  final Map<String, dynamic>? user;
  final VoidCallback? onOpen;

  const WorkerToolboxInviteBanner({super.key, this.user, this.onOpen});

  @override
  State<WorkerToolboxInviteBanner> createState() => _WorkerToolboxInviteBannerState();
}

class _WorkerToolboxInviteBannerState extends State<WorkerToolboxInviteBanner> {
  static const Duration _pollEvery = Duration(seconds: 60);

  late final WorkerToolboxService _service = WorkerToolboxService(widget.user);
  final Set<String> _alertedIds = {};
  List<WorkerInvite> _invites = const [];
  Timer? _timer;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    WorkerToolboxService.invitesChanged.addListener(_refresh);
    _refresh();
    _timer = Timer.periodic(_pollEvery, (_) => _refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    WorkerToolboxService.invitesChanged.removeListener(_refresh);
    super.dispose();
  }

  Future<void> _refresh() async {
    if (_loading) return;
    _loading = true;
    try {
      final invites = await _service.fetchUnseenInvites();
      if (!mounted) return;

      final fresh = invites.where((i) => !_alertedIds.contains(i.meetingId)).toList();
      _alertedIds.addAll(fresh.map((i) => i.meetingId));
      setState(() => _invites = invites);

      if (fresh.isNotEmpty) {
        final first = fresh.first;
        AppToast.info(
          context,
          '${first.title} · ${WorkerDateFormat.date(first.meetingDate)}, ${WorkerDateFormat.time(first.meetingTime)}',
          title: fresh.length == 1
              ? 'New toolbox meeting invite'
              : '${fresh.length} new toolbox meeting invites',
          duration: const Duration(seconds: 5),
        );
      }
    } on WorkerToolboxException {
      // Not linked / offline / session expired: keep the dashboard quiet.
    } finally {
      _loading = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_invites.isEmpty) return const SizedBox.shrink();

    final first = _invites.first;
    final count = _invites.length;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: const Color(0xFFFFF1F2),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: widget.onOpen,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFFECDD3)),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(
                    color: Color(0xFFE11D48),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.notifications_active_rounded, color: Colors.white, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        count == 1
                            ? 'New toolbox meeting invite'
                            : '$count new toolbox meeting invites',
                        style: GoogleFonts.outfit(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF9F1239),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${first.title} · ${WorkerDateFormat.date(first.meetingDate)}, '
                        '${WorkerDateFormat.time(first.meetingTime)}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(fontSize: 12.5, color: const Color(0xFF881337)),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: Color(0xFF9F1239)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
