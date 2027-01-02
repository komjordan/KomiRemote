import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/desktop/komi_connection_log.dart';

/// Collapsible connection journal for the desktop home page (layout C).
class KomiConnectionLogBand extends StatefulWidget {
  const KomiConnectionLogBand({super.key});

  @override
  State<KomiConnectionLogBand> createState() => _KomiConnectionLogBandState();
}

class _KomiConnectionLogBandState extends State<KomiConnectionLogBand> {
  final KomiConnectionLog _log = KomiConnectionLog.instance;
  KomiConnectionLogFilter _filter = KomiConnectionLogFilter.all;
  bool _expanded = true;

  @override
  void initState() {
    super.initState();
    _log.startPolling();
    _log.addListener(_onLog);
  }

  @override
  void dispose() {
    _log.removeListener(_onLog);
    _log.stopPolling();
    super.dispose();
  }

  void _onLog() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final palette = KomiPalette.of(context);
    final rows = _log.filtered(_filter);
    return Material(
      color: palette.panel,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: palette.border)),
              ),
              child: Row(
                children: [
                  Icon(
                    _expanded ? Icons.expand_more : Icons.chevron_right,
                    size: 18,
                    color: palette.muted,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    translate('komi_connection_log'),
                    style: TextStyle(
                      color: palette.text,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    _expanded
                        ? translate('komi_log_collapse')
                        : translate('komi_log_expand'),
                    style: TextStyle(color: palette.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
          if (_expanded) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
              child: Row(
                children: [
                  _filterChip(palette, KomiConnectionLogFilter.all,
                      translate('komi_log_all')),
                  const SizedBox(width: 6),
                  _filterChip(palette, KomiConnectionLogFilter.incoming,
                      translate('komi_log_incoming')),
                  const SizedBox(width: 6),
                  _filterChip(palette, KomiConnectionLogFilter.outgoing,
                      translate('komi_log_outgoing')),
                ],
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 168),
              child: rows.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          translate('komi_log_empty'),
                          style: TextStyle(color: palette.muted, fontSize: 12),
                        ),
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: rows.length,
                      itemBuilder: (context, index) =>
                          _row(palette, rows[index]),
                    ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _filterChip(
      KomiPalette palette, KomiConnectionLogFilter filter, String label) {
    final selected = _filter == filter;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => setState(() => _filter = filter),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? palette.accentSoft : palette.card,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: selected ? palette.button : palette.border),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: selected ? palette.button : palette.muted,
            fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  Widget _row(KomiPalette palette, KomiConnectionLogEntry entry) {
    final incoming = entry.direction == KomiConnectionDirection.incoming;
    final color = incoming ? palette.incoming : palette.button;
    final label = incoming
        ? translate('komi_log_incoming_one')
        : translate('komi_log_outgoing_one');
    final title =
        entry.peerName.isEmpty ? entry.peerId : '${entry.peerName} (${entry.peerId})';
    final duration = entry.inProgress
        ? translate('komi_log_in_progress')
        : komiFormatLogDuration(entry.durationSeconds ?? 0);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        children: [
          Icon(
            incoming ? Icons.call_received : Icons.call_made,
            size: 16,
            color: color,
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 78,
            child: Text(label,
                style: TextStyle(color: color, fontSize: 12)),
          ),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: palette.text, fontSize: 12),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            komiFormatLogTime(entry.startedAt),
            style: TextStyle(color: palette.muted, fontSize: 12),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 88,
            child: Text(
              duration,
              textAlign: TextAlign.right,
              style: TextStyle(color: palette.muted, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
