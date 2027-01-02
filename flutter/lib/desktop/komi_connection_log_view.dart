import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/formatter/id_formatter.dart';
import 'package:flutter_hbb/desktop/komi_connection_log.dart';
import 'package:flutter_hbb/desktop/komi_tool_icon.dart';
import 'package:flutter_hbb/models/platform_model.dart';

/// French copy follows the C-final mockup. Shared language files keep the
/// shorter "Journal de connexion", so the mockup wording stays here.
const String kKomiLogTitleFr = 'Journal des connexions';
const String kKomiLogAllFr = 'Toutes';
const String kKomiLogIncomingFr = 'Entrantes';
const String kKomiLogOutgoingFr = 'Sortantes';
const String kKomiLogIncomingOneFr = 'Entrante';
const String kKomiLogOutgoingOneFr = 'Sortante';
const String kKomiLogCollapseFr = 'Réduire';
const String kKomiLogExpandFr = 'Développer';
const String kKomiLogEmptyFr = 'Aucune connexion enregistrée';
const String kKomiLogInProgressFr = 'En cours';
const String kKomiLogInterruptedFr = 'Interrompue';
const String kKomiLogColumnDirectionFr = 'Sens';
const String kKomiLogColumnPeerFr = 'Poste / ID';
const String kKomiLogColumnWhenFr = 'Date et heure';
const String kKomiLogColumnDurationFr = 'Durée';

class KomiLogCopy {
  final String title;
  final String all;
  final String incoming;
  final String outgoing;
  final String incomingOne;
  final String outgoingOne;
  final String collapse;
  final String expand;
  final String empty;
  final String inProgress;
  final String interrupted;
  final String columnDirection;
  final String columnPeer;
  final String columnWhen;
  final String columnDuration;

  const KomiLogCopy({
    required this.title,
    required this.all,
    required this.incoming,
    required this.outgoing,
    required this.incomingOne,
    required this.outgoingOne,
    required this.collapse,
    required this.expand,
    required this.empty,
    required this.inProgress,
    required this.interrupted,
    required this.columnDirection,
    required this.columnPeer,
    required this.columnWhen,
    required this.columnDuration,
  });
}

const KomiLogCopy kKomiLogCopyFr = KomiLogCopy(
  title: kKomiLogTitleFr,
  all: kKomiLogAllFr,
  incoming: kKomiLogIncomingFr,
  outgoing: kKomiLogOutgoingFr,
  incomingOne: kKomiLogIncomingOneFr,
  outgoingOne: kKomiLogOutgoingOneFr,
  collapse: kKomiLogCollapseFr,
  expand: kKomiLogExpandFr,
  empty: kKomiLogEmptyFr,
  inProgress: kKomiLogInProgressFr,
  interrupted: kKomiLogInterruptedFr,
  columnDirection: kKomiLogColumnDirectionFr,
  columnPeer: kKomiLogColumnPeerFr,
  columnWhen: kKomiLogColumnWhenFr,
  columnDuration: kKomiLogColumnDurationFr,
);

const KomiLogCopy kKomiLogCopyEn = KomiLogCopy(
  title: 'Connection log',
  all: 'All',
  incoming: 'Incoming',
  outgoing: 'Outgoing',
  incomingOne: 'Incoming',
  outgoingOne: 'Outgoing',
  collapse: 'Collapse',
  expand: 'Expand',
  empty: 'No connection recorded',
  inProgress: 'In progress',
  interrupted: 'Interrupted',
  columnDirection: 'Direction',
  columnPeer: 'Computer / ID',
  columnWhen: 'Date and time',
  columnDuration: 'Duration',
);

bool komiLocaleIsFrench(String locale) {
  final language = locale.trim().toLowerCase().split(RegExp(r'[_-]')).first;
  return language == 'fr';
}

/// Column headers are not in the shared catalogs. French uses the mockup,
/// every other language uses the English labels unless [translate] already
/// has a real string for that key.
KomiLogCopy komiLogCopyForLocale(
  String locale, {
  String Function(String key)? translate,
}) {
  if (komiLocaleIsFrench(locale)) return kKomiLogCopyFr;
  if (translate == null) return kKomiLogCopyEn;
  String text(String key, String fallback) {
    final value = translate(key).trim();
    if (value.isEmpty || value == key) return fallback;
    return value;
  }

  return KomiLogCopy(
    title: text('komi_connection_log', kKomiLogCopyEn.title),
    all: text('komi_log_all', kKomiLogCopyEn.all),
    incoming: text('komi_log_incoming', kKomiLogCopyEn.incoming),
    outgoing: text('komi_log_outgoing', kKomiLogCopyEn.outgoing),
    incomingOne: text('komi_log_incoming_one', kKomiLogCopyEn.incomingOne),
    outgoingOne: text('komi_log_outgoing_one', kKomiLogCopyEn.outgoingOne),
    collapse: text('komi_log_collapse', kKomiLogCopyEn.collapse),
    expand: text('komi_log_expand', kKomiLogCopyEn.expand),
    empty: text('komi_log_empty', kKomiLogCopyEn.empty),
    inProgress: text('komi_log_in_progress', kKomiLogCopyEn.inProgress),
    interrupted: text('komi_log_interrupted', kKomiLogCopyEn.interrupted),
    columnDirection: kKomiLogCopyEn.columnDirection,
    columnPeer: kKomiLogCopyEn.columnPeer,
    columnWhen: kKomiLogCopyEn.columnWhen,
    columnDuration: kKomiLogCopyEn.columnDuration,
  );
}

class KomiLogPeerParts {
  final String title;
  final String id;

  const KomiLogPeerParts(this.title, this.id);
}

/// Name and grouped ID shown in the Poste / ID column. A numeric ID is
/// grouped by three. An empty name, or a name that repeats the ID, shows
/// the ID once.
KomiLogPeerParts komiLogPeerParts(String peerName, String peerId) {
  final formattedId = _displayId(peerId);
  final name = peerName.trim();
  if (name.isEmpty) return KomiLogPeerParts(formattedId, '');
  final compactName = name.replaceAll(RegExp(r'\s'), '');
  final compactId = peerId.replaceAll(RegExp(r'\s'), '');
  if (compactId.isNotEmpty && compactName == compactId) {
    return KomiLogPeerParts(formattedId, '');
  }
  return KomiLogPeerParts(name, formattedId);
}

String komiLogDurationLabel(KomiConnectionLogEntry entry, KomiLogCopy copy) {
  if (entry.interrupted) return copy.interrupted;
  if (entry.inProgress) return copy.inProgress;
  return komiFormatLogDuration(entry.durationSeconds ?? 0);
}

String _displayId(String peerId) {
  final trimmed = peerId.trim();
  if (trimmed.isEmpty) return '';
  final formatted = formatID(trimmed);
  return formatted.isEmpty ? trimmed : formatted;
}

/// Journal card width of the C-final narrow layout. Under this width the
/// header shows the entry count and a chevron, and the columns are 23, 29,
/// 28 and 20 %. The wide layout (1400) starts here.
const double kKomiLogNarrowCardWidth = 800;

const List<int> kKomiLogColumnFlexNarrow = <int>[23, 29, 28, 20];
const List<int> kKomiLogColumnFlexWide = <int>[18, 36, 26, 20];

/// Gap before the peer id. Narrow uses 6 px, wide uses 7 px.
const double kKomiLogPeerIdGapNarrow = 6;
const double kKomiLogPeerIdGapWide = 7;

bool komiLogCardIsNarrow(double cardWidth) =>
    cardWidth < kKomiLogNarrowCardWidth;

List<int> komiLogColumnFlex(double cardWidth) => komiLogCardIsNarrow(cardWidth)
    ? kKomiLogColumnFlexNarrow
    : kKomiLogColumnFlexWide;

double komiLogPeerIdGap(double cardWidth) => komiLogCardIsNarrow(cardWidth)
    ? kKomiLogPeerIdGapNarrow
    : kKomiLogPeerIdGapWide;

/// Document glyph from the C-final journal header (page, two tabs, lines).
class KomiConnectionLogIcon extends StatelessWidget {
  const KomiConnectionLogIcon({
    super.key,
    required this.color,
    this.size = 18,
  });

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _KomiConnectionLogIconPainter(color),
    );
  }
}

class _KomiConnectionLogIconPainter extends CustomPainter {
  const _KomiConnectionLogIconPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / 24;
    canvas.scale(scale);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawRect(const Rect.fromLTWH(5, 4, 14, 17), paint);
    canvas.drawLine(const Offset(8, 3), const Offset(8, 5), paint);
    canvas.drawLine(const Offset(16, 3), const Offset(16, 5), paint);
    canvas.drawLine(const Offset(8, 9), const Offset(16, 9), paint);
    canvas.drawLine(const Offset(8, 13), const Offset(16, 13), paint);
    canvas.drawLine(const Offset(8, 17), const Offset(13, 17), paint);
  }

  @override
  bool shouldRepaint(covariant _KomiConnectionLogIconPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

/// Collapsible connection journal for the desktop home page (layout C).
class KomiConnectionLogBand extends StatefulWidget {
  const KomiConnectionLogBand({
    super.key,
    this.log,
    this.copy,
    this.poll = true,
  });

  /// Persistent journal. Null uses the shared file in the config directory.
  final KomiConnectionLog? log;

  /// Null resolves the copy from the current locale.
  final KomiLogCopy? copy;

  /// False skips the shared-file poll. The journal still reads [log].
  final bool poll;

  @override
  State<KomiConnectionLogBand> createState() => _KomiConnectionLogBandState();
}

class _KomiConnectionLogBandState extends State<KomiConnectionLogBand> {
  late final KomiConnectionLog _log;
  KomiConnectionLogFilter _filter = KomiConnectionLogFilter.all;
  bool _expanded = true;

  @override
  void initState() {
    super.initState();
    _log = widget.log ?? KomiConnectionLog.instance;
    _log.addListener(_onLog);
    if (widget.poll) _log.startPolling();
  }

  @override
  void dispose() {
    _log.removeListener(_onLog);
    if (widget.poll) _log.stopPolling();
    super.dispose();
  }

  void _onLog() {
    if (mounted) setState(() {});
  }

  KomiLogCopy _copy() {
    return widget.copy ??
        komiLogCopyForLocale(localeName, translate: translate);
  }

  @override
  Widget build(BuildContext context) {
    return KomiConnectionLogTable(
      rows: _log.filtered(_filter),
      filter: _filter,
      expanded: _expanded,
      copy: _copy(),
      onFilter: (filter) => setState(() => _filter = filter),
      onToggle: () => setState(() => _expanded = !_expanded),
    );
  }
}

class KomiConnectionLogTable extends StatelessWidget {
  const KomiConnectionLogTable({
    super.key,
    required this.rows,
    required this.filter,
    required this.expanded,
    required this.copy,
    required this.onFilter,
    required this.onToggle,
  });

  final List<KomiConnectionLogEntry> rows;
  final KomiConnectionLogFilter filter;
  final bool expanded;
  final KomiLogCopy copy;
  final ValueChanged<KomiConnectionLogFilter> onFilter;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final palette = KomiPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.panel,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: palette.border),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(9),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final narrow = komiLogCardIsNarrow(constraints.maxWidth);
              final cellPad = narrow ? 8.0 : 12.0;
              final flex = komiLogColumnFlex(constraints.maxWidth);
              final peerGap = komiLogPeerIdGap(constraints.maxWidth);
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _header(palette, narrow: narrow),
                  if (expanded) _columns(palette, cellPad, flex),
                  if (expanded) _body(palette, cellPad, flex, peerGap),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _header(KomiPalette palette, {required bool narrow}) {
    final title = Text(
      copy.title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: palette.text,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    );
    final titleRow = Row(
      children: [
        Flexible(child: title),
        if (narrow) ...[
          const SizedBox(width: 8),
          Text(
            '${rows.length}',
            key: const Key('komi-log-count'),
            style: TextStyle(
              color: palette.muted,
              fontSize: 11,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ],
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        border:
            expanded ? Border(bottom: BorderSide(color: palette.border)) : null,
      ),
      child: SizedBox(
        height: 41,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13),
          child: Row(
            children: [
              KomiConnectionLogIcon(color: palette.accent),
              const SizedBox(width: 8),
              Expanded(
                child: expanded
                    ? titleRow
                    : InkWell(onTap: onToggle, child: titleRow),
              ),
              if (expanded) ...[
                const SizedBox(width: 8),
                _filters(palette),
              ],
              const SizedBox(width: 10),
              _toggle(palette, showLabel: !narrow),
            ],
          ),
        ),
      ),
    );
  }

  /// Wide layout shows the word. Narrow layout keeps the chevron and exposes
  /// the same word as a tooltip and an accessibility label, for both collapse
  /// and expand.
  Widget _toggle(KomiPalette palette, {required bool showLabel}) {
    final action = expanded ? copy.collapse : copy.expand;
    final button = KomiHoverTone(
      child: InkWell(
        key: const Key('komi-log-toggle'),
        onTap: onToggle,
        child: SizedBox(
          height: 41,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showLabel)
                Text(
                  action,
                  style: TextStyle(
                    color: palette.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              if (showLabel) const SizedBox(width: 5),
              KomiToolIcon(
                icon: expanded
                    ? Icons.keyboard_arrow_down
                    : Icons.keyboard_arrow_up,
                size: 16,
              ),
            ],
          ),
        ),
      ),
    );
    if (showLabel) return button;
    return Semantics(
      button: true,
      label: action,
      child: Tooltip(message: action, child: button),
    );
  }

  Widget _filters(KomiPalette palette) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.bg,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _chip(palette, KomiConnectionLogFilter.all, copy.all),
            const SizedBox(width: 3),
            _chip(palette, KomiConnectionLogFilter.incoming, copy.incoming),
            const SizedBox(width: 3),
            _chip(palette, KomiConnectionLogFilter.outgoing, copy.outgoing),
          ],
        ),
      ),
    );
  }

  Widget _chip(
      KomiPalette palette, KomiConnectionLogFilter value, String label) {
    final selected = filter == value;
    return InkWell(
      borderRadius: BorderRadius.circular(5),
      onTap: () => onFilter(value),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: selected ? palette.card : Colors.transparent,
          borderRadius: BorderRadius.circular(5),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: selected ? palette.text : palette.muted,
            ),
          ),
        ),
      ),
    );
  }

  Widget _columns(KomiPalette palette, double cellPad, List<int> flex) {
    return ColoredBox(
      color: palette.card,
      child: Row(
        children: [
          _columnLabel(palette, copy.columnDirection, flex[0], cellPad),
          _columnLabel(palette, copy.columnPeer, flex[1], cellPad),
          _columnLabel(palette, copy.columnWhen, flex[2], cellPad),
          _columnLabel(palette, copy.columnDuration, flex[3], cellPad),
        ],
      ),
    );
  }

  Widget _columnLabel(
      KomiPalette palette, String label, int flex, double cellPad) {
    return Expanded(
      flex: flex,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: cellPad, vertical: 7),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: palette.muted,
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _body(
      KomiPalette palette, double cellPad, List<int> flex, double peerGap) {
    if (rows.isEmpty) {
      return SizedBox(
        height: 32,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: cellPad),
            child: Text(
              copy.empty,
              style: TextStyle(color: palette.muted, fontSize: 12),
            ),
          ),
        ),
      );
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 32 * 4),
      child: ListView.builder(
        primary: false,
        shrinkWrap: true,
        itemCount: rows.length,
        itemBuilder: (context, index) => _LogRow(
          palette: palette,
          entry: rows[index],
          copy: copy,
          cellPad: cellPad,
          flex: flex,
          peerGap: peerGap,
          isLast: index == rows.length - 1,
        ),
      ),
    );
  }
}

class _LogRow extends StatelessWidget {
  const _LogRow({
    required this.palette,
    required this.entry,
    required this.copy,
    required this.cellPad,
    required this.flex,
    required this.peerGap,
    required this.isLast,
  });

  final KomiPalette palette;
  final KomiConnectionLogEntry entry;
  final KomiLogCopy copy;
  final double cellPad;
  final List<int> flex;
  final double peerGap;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final incoming = entry.direction == KomiConnectionDirection.incoming;
    final color = incoming ? palette.incoming : palette.accent;
    final direction = incoming ? copy.incomingOne : copy.outgoingOne;
    final peer = komiLogPeerParts(entry.peerName, entry.peerId);
    final when = komiFormatLogTime(entry.startedAt);
    final duration = komiLogDurationLabel(entry, copy);
    return DecoratedBox(
      decoration: BoxDecoration(
        border:
            isLast ? null : Border(bottom: BorderSide(color: palette.border)),
      ),
      child: SizedBox(
        height: 32,
        child: Row(
          children: [
            Expanded(
              flex: flex[0],
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: cellPad),
                child: Row(
                  children: [
                    KomiToolIcon(
                      icon: incoming ? Icons.south_west : Icons.north_east,
                      size: 15,
                      color: color,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        direction,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: color,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              flex: flex[1],
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: cellPad),
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        peer.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.text,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (peer.id.isNotEmpty) ...[
                      SizedBox(width: peerGap),
                      Flexible(
                        child: Text(
                          peer.id,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.muted,
                            fontSize: 11,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Expanded(
              flex: flex[2],
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: cellPad),
                child: Text(
                  when,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: palette.muted, fontSize: 12),
                ),
              ),
            ),
            Expanded(
              flex: flex[3],
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: cellPad),
                child: Text(
                  duration,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: palette.text, fontSize: 12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
