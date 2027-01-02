import 'package:flutter/material.dart';
import 'package:flutter_hbb/desktop/komi_about_logic.dart';
import 'package:flutter_hbb/desktop/komi_about_palette.dart';
import 'package:flutter_hbb/desktop/komi_branding.dart';
import 'package:flutter_hbb/desktop/komi_settings_layout.dart';
import 'package:flutter_hbb/desktop/komi_update.dart';
import 'package:flutter_hbb/desktop/komi_update_logic.dart';
import 'package:flutter_hbb/desktop/widgets/komi_version_badge.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:url_launcher/url_launcher_string.dart';

/// Loads the real version, build date, platform and executable fingerprint.
Future<KomiAboutSnapshot> komiLoadAboutSnapshot() async {
  var version = '';
  var buildDate = '';
  var fingerprint = '';
  try {
    version = await bind.mainGetVersion();
  } catch (_) {}
  try {
    buildDate = await bind.mainGetBuildDate();
  } catch (_) {}
  try {
    fingerprint = await buildExecutableSha256();
  } catch (_) {}
  return KomiAboutSnapshot(
    version: version,
    buildDate: buildDate,
    fingerprint: fingerprint,
    platformLabel: komiAboutPlatformLabel(komiHostPlatform(), komiHostArch()),
  );
}

class KomiAboutPage extends StatefulWidget {
  final KomiAboutSnapshot? snapshot;
  final Future<KomiAboutSnapshot> Function()? loadSnapshot;
  final Future<KomiManualUpdateResult> Function()? checkForUpdate;

  const KomiAboutPage({
    Key? key,
    this.snapshot,
    this.loadSnapshot,
    this.checkForUpdate,
  }) : super(key: key);

  @override
  State<KomiAboutPage> createState() => _KomiAboutPageState();
}

class _KomiAboutPageState extends State<KomiAboutPage> {
  KomiAboutSnapshot? _snapshot;
  bool _checking = false;
  KomiManualUpdateResult? _result;

  @override
  void initState() {
    super.initState();
    _snapshot = widget.snapshot;
    if (_snapshot == null) {
      _load();
    }
  }

  Future<void> _load() async {
    final load = widget.loadSnapshot ?? komiLoadAboutSnapshot;
    try {
      final snapshot = await load();
      if (!mounted) return;
      setState(() => _snapshot = snapshot);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _snapshot = const KomiAboutSnapshot(
          version: '',
          buildDate: '',
          fingerprint: '',
          platformLabel: '',
        );
      });
    }
  }

  Future<void> _check() async {
    if (_checking) return;
    setState(() {
      _checking = true;
      _result = null;
    });
    final check = widget.checkForUpdate ?? komiCheckForUpdateNow;
    final result = await check();
    if (!mounted) return;
    setState(() {
      _checking = false;
      _result = result;
    });
  }

  String? get _statusText {
    if (_checking) return kKomiUpdateCheckingMessage;
    final result = _result;
    if (result == null) return null;
    return komiManualUpdateMessage(
      result.kind,
      version: result.info?.version ?? '',
    );
  }

  KomiUpdateInfo? get _openInfo {
    final result = _result;
    final raw = result?.info;
    if (result?.kind == KomiManualUpdateKind.available &&
        raw != null &&
        komiIsAllowedUpdateUri(raw.url)) {
      return raw;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final palette = KomiAboutPalette.of(Theme.of(context).brightness);
    return LayoutBuilder(
      builder: (context, constraints) {
        final inset = constraints.maxWidth < 480 ? 12.0 : 28.0;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(inset, 20, inset, 24),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints:
                  const BoxConstraints(maxWidth: kKomiAboutCardMaxWidth),
              child: _card(palette),
            ),
          ),
        );
      },
    );
  }

  Widget _card(KomiAboutPalette palette) {
    return Container(
      key: const Key('komi-about-card'),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.cardBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _hero(palette),
          if (_snapshot == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: palette.accent,
                  ),
                ),
              ),
            )
          else
            _table(palette, _snapshot!),
          _links(palette),
          _footer(palette),
        ],
      ),
    );
  }

  Widget _hero(KomiAboutPalette palette) {
    final version = _snapshot?.version ?? '';
    final identity = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Image.asset(
          'assets/icon.png',
          width: 76,
          height: 76,
          key: const Key('komi-about-logo'),
        ),
        const SizedBox(width: 22),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text.rich(
                        TextSpan(
                          style: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w600,
                            color: palette.text,
                            height: 1.1,
                          ),
                          children: [
                            const TextSpan(text: kKomiAboutProductNameLead),
                            const TextSpan(text: ' '),
                            TextSpan(
                              text: kKomiAboutProductNameAccent,
                              style: TextStyle(color: palette.accent),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  KomiVersionBadge(
                    version:
                        version.trim().isEmpty ? kKomiCurrentVersion : version,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                kKomiAboutTagline,
                style: TextStyle(color: palette.muted, fontSize: 14),
              ),
            ],
          ),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 640;
        final action = _updateAction(palette, alignEnd: !narrow);
        final horizontal = constraints.maxWidth < 480 ? 16.0 : 32.0;
        final vertical = constraints.maxWidth < 480 ? 20.0 : 30.0;
        final body = narrow
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  identity,
                  const SizedBox(height: 16),
                  Align(alignment: Alignment.centerLeft, child: action),
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(child: identity),
                  const SizedBox(width: 16),
                  action,
                ],
              );
        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: palette.heroGradient,
            border: Border(bottom: BorderSide(color: palette.cardBorder)),
          ),
          child: Padding(
            padding:
                EdgeInsets.fromLTRB(horizontal, vertical, horizontal, vertical),
            child: body,
          ),
        );
      },
    );
  }

  Widget _updateAction(KomiAboutPalette palette, {required bool alignEnd}) {
    final status = _statusText;
    final info = _openInfo;
    final notes = info?.notes.trim() ?? '';
    final align = alignEnd ? TextAlign.end : TextAlign.start;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 280),
      child: Column(
        crossAxisAlignment:
            alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _updateButton(palette),
          if (status != null) ...[
            const SizedBox(height: 8),
            Text(
              status,
              key: const Key('komi-about-update-status'),
              textAlign: align,
              style: TextStyle(color: palette.text, fontSize: 12, height: 1.3),
            ),
          ],
          if (info != null)
            TextButton(
              onPressed: () => komiOpenUpdate(info),
              style: TextButton.styleFrom(
                foregroundColor: palette.accent,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text(kKomiUpdateOpenLabel),
            ),
          if (notes.isNotEmpty)
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 72),
              child: SingleChildScrollView(
                child: SelectableText(
                  notes,
                  textAlign: align,
                  style: TextStyle(
                      color: palette.muted, fontSize: 12, height: 1.3),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _updateButton(KomiAboutPalette palette) {
    return Material(
      color: palette.buttonBackground,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        key: const Key('komi-about-update'),
        borderRadius: BorderRadius.circular(8),
        onTap: _check,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: Text(
            kKomiAboutUpdateLabel,
            style: TextStyle(
              color: palette.buttonForeground,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  double _insetFor(double width) => width < 480 ? 16 : 32;

  Widget _table(KomiAboutPalette palette, KomiAboutSnapshot data) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final inset = _insetFor(constraints.maxWidth);
        return Padding(
          padding: EdgeInsets.fromLTRB(inset, 24, inset, 12),
          child: Column(
            children: [
              _row(
                palette,
                kKomiAboutVersionLabel,
                komiAboutVersionValue(data.version, data.platformLabel),
              ),
              _row(
                palette,
                kKomiAboutBuildDateLabel,
                komiAboutBuildDate(data.buildDate),
              ),
              _row(
                palette,
                kKomiAboutEngineLabel,
                komiAboutEngineValue(data.engineVersion),
              ),
              _row(
                palette,
                kKomiAboutFingerprintLabel,
                komiAboutFingerprintValue(data.fingerprint),
                mono: true,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _row(
    KomiAboutPalette palette,
    String label,
    String value, {
    bool mono = false,
  }) {
    // The mockup uses an inline block: the background hugs the text and
    // still wraps when the window is too narrow for one line.
    final valueWidget = mono
        ? Align(
            alignment: Alignment.centerLeft,
            child: Container(
              key: const Key('komi-about-fingerprint'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: palette.monoBackground,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: palette.monoBorder),
              ),
              child: SelectableText(
                value,
                textWidthBasis: TextWidthBasis.longestLine,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12.5,
                  height: 1.35,
                  color: palette.text,
                ),
              ),
            ),
          )
        : SelectableText(
            value,
            style: TextStyle(color: palette.text, fontSize: 14, height: 1.35),
          );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stacked = constraints.maxWidth < 520;
          final key = Text(
            label,
            style: TextStyle(color: palette.muted, fontSize: 14, height: 1.35),
          );
          if (stacked) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                key,
                const SizedBox(height: 4),
                valueWidget,
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 200, child: key),
              const SizedBox(width: 20),
              Expanded(child: valueWidget),
            ],
          );
        },
      ),
    );
  }

  Widget _links(KomiAboutPalette palette) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final inset = _insetFor(constraints.maxWidth);
        return Padding(
          padding: EdgeInsets.fromLTRB(inset, 0, inset, 24),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final link in komiAboutLinks()) _linkButton(palette, link),
            ],
          ),
        );
      },
    );
  }

  Widget _linkButton(KomiAboutPalette palette, KomiAboutLink link) {
    return Material(
      color: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: palette.linkBorder),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => launchUrlString(link.url),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Text(
            link.label,
            style: TextStyle(fontSize: 13, color: palette.linkForeground),
          ),
        ),
      ),
    );
  }

  Widget _footer(KomiAboutPalette palette) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final inset = _insetFor(constraints.maxWidth);
        return Container(
          width: double.infinity,
          padding: EdgeInsets.fromLTRB(inset, 18, inset, 18),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: palette.cardBorder)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                kKomiAboutFooterPrimary,
                style:
                    TextStyle(fontSize: 13, height: 1.35, color: palette.text),
              ),
              const SizedBox(height: 6),
              Text(
                kKomiAboutFooterSecondary,
                style: TextStyle(
                    fontSize: 12, height: 1.35, color: palette.footerMuted),
              ),
            ],
          ),
        );
      },
    );
  }
}
