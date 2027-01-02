import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/desktop/komi_about_logic.dart';
import 'package:flutter_hbb/desktop/komi_about_palette.dart';
import 'package:flutter_hbb/desktop/komi_update_logic.dart'
    show kKomiCurrentVersion;
import 'package:flutter_hbb/desktop/komi_tool_icon.dart';
import 'package:flutter_hbb/desktop/widgets/komi_version_badge.dart';
import 'package:flutter_hbb/mobile/komi_mobile_chrome.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:url_launcher/url_launcher_string.dart';

class KomiMobileAboutData {
  final KomiAboutSnapshot snapshot;
  final String id;

  const KomiMobileAboutData({
    required this.snapshot,
    this.id = '',
  });
}

String komiMobilePlatformLabel() {
  final marker = Platform.version.toLowerCase();
  final arch =
      marker.contains('arm64') || marker.contains('aarch64') ? 'arm64' : 'x64';
  return komiAboutPlatformLabel(Platform.operatingSystem, arch);
}

Future<KomiMobileAboutData> komiLoadMobileAbout() async {
  var version = '';
  var buildDate = '';
  var fingerprint = '';
  var id = '';
  try {
    version = await bind.mainGetVersion();
  } catch (_) {}
  try {
    buildDate = await bind.mainGetBuildDate();
  } catch (_) {}
  try {
    fingerprint = await bind.mainGetFingerprint();
  } catch (_) {}
  try {
    id = await bind.mainGetMyId();
  } catch (_) {}
  return KomiMobileAboutData(
    id: id,
    snapshot: KomiAboutSnapshot(
      version: version,
      buildDate: buildDate,
      fingerprint: fingerprint,
      platformLabel: komiMobilePlatformLabel(),
    ),
  );
}

/// À propos adapté au téléphone, avec les mêmes textes que la maquette.
class KomiMobileAboutPage extends StatefulWidget {
  final KomiAboutSnapshot? snapshot;
  final String id;
  final Future<KomiMobileAboutData> Function()? load;
  final void Function(String value)? onCopy;

  const KomiMobileAboutPage({
    super.key,
    this.snapshot,
    this.id = '',
    this.load,
    this.onCopy,
  });

  @override
  State<KomiMobileAboutPage> createState() => _KomiMobileAboutPageState();
}

class _KomiMobileAboutPageState extends State<KomiMobileAboutPage> {
  KomiAboutSnapshot? _snapshot;
  String _id = '';

  @override
  void initState() {
    super.initState();
    _snapshot = widget.snapshot;
    _id = widget.id;
    if (_snapshot == null) {
      _load();
    }
  }

  Future<void> _load() async {
    final load = widget.load ?? komiLoadMobileAbout;
    try {
      final data = await load();
      if (!mounted) return;
      setState(() {
        _snapshot = data.snapshot;
        _id = data.id;
      });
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

  void _copy(String value) {
    final shown = value.trim();
    if (shown.isEmpty || shown == kKomiAboutUnavailable) return;
    final copy = widget.onCopy;
    if (copy != null) {
      copy(shown);
      return;
    }
    Clipboard.setData(ClipboardData(text: shown));
    onCopyFingerprint(shown);
  }

  @override
  Widget build(BuildContext context) {
    final palette = KomiAboutPalette.of(Theme.of(context).brightness);
    return Scaffold(
      appBar: AppBar(
        title: const KomiBrandTitle(fontSize: 18),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          _card(palette),
        ],
      ),
    );
  }

  Widget _card(KomiAboutPalette palette) {
    final data = _snapshot;
    return Container(
      key: const Key('komi-mobile-about-card'),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _hero(palette, data?.version ?? ''),
          if (data == null)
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
            _facts(palette, data),
          _links(palette),
          _footer(palette),
        ],
      ),
    );
  }

  Widget _hero(KomiAboutPalette palette, String version) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: palette.heroGradient,
        border: Border(bottom: BorderSide(color: palette.cardBorder)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
        child: Row(
          children: [
            Image.asset(
              'assets/icon.png',
              width: 64,
              height: 64,
              key: const Key('komi-mobile-about-logo'),
              errorBuilder: (context, error, stackTrace) => KomiToolIcon(
                icon: Icons.desktop_windows_outlined,
                size: 64,
                color: palette.accent,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      const KomiBrandTitle(fontSize: 26),
                      KomiVersionBadge(
                        version: version.trim().isEmpty
                            ? kKomiCurrentVersion
                            : version,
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
        ),
      ),
    );
  }

  Widget _facts(KomiAboutPalette palette, KomiAboutSnapshot data) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
      child: Column(
        children: [
          _fact(
            palette,
            kKomiAboutVersionLabel,
            komiAboutVersionValue(data.version, data.platformLabel),
          ),
          _fact(
            palette,
            kKomiAboutBuildDateLabel,
            komiAboutBuildDate(data.buildDate),
          ),
          _fact(
            palette,
            kKomiAboutEngineLabel,
            komiAboutEngineValue(data.engineVersion),
          ),
          _fact(
            palette,
            kKomiAboutFingerprintLabel,
            komiAboutFingerprintValue(data.fingerprint),
            mono: true,
            onCopy: () => _copy(komiAboutFingerprintValue(data.fingerprint)),
          ),
          if (_id.trim().isNotEmpty)
            _fact(
              palette,
              'ID',
              _id.trim(),
              onCopy: () => _copy(_id.trim()),
            ),
        ],
      ),
    );
  }

  Widget _fact(
    KomiAboutPalette palette,
    String label,
    String value, {
    bool mono = false,
    VoidCallback? onCopy,
  }) {
    final valueStyle = TextStyle(
      color: palette.text,
      fontSize: mono ? 12.5 : 14,
      height: 1.35,
      fontFamily: mono ? 'monospace' : null,
    );
    final valueBox = mono
        ? Container(
            key: const Key('komi-mobile-about-fingerprint'),
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: palette.monoBackground,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: palette.monoBorder),
            ),
            child: SelectableText(value, style: valueStyle),
          )
        : SelectableText(value, style: valueStyle);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(color: palette.muted, fontSize: 13, height: 1.3),
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: valueBox),
              if (onCopy != null)
                IconButton(
                  key: Key(mono
                      ? 'komi-mobile-about-copy-fingerprint'
                      : 'komi-mobile-about-copy-id'),
                  visualDensity: VisualDensity.compact,
                  onPressed: onCopy,
                  icon: KomiToolIcon(
                    icon: Icons.copy_outlined,
                    size: 18,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _links(KomiAboutPalette palette) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final link in komiAboutLinks())
            Material(
              color: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
                side: BorderSide(color: palette.linkBorder),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => launchUrlString(link.url),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Text(
                    link.label,
                    style:
                        TextStyle(fontSize: 13, color: palette.linkForeground),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _footer(KomiAboutPalette palette) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: palette.cardBorder)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            kKomiAboutFooterPrimary,
            style: TextStyle(fontSize: 13, height: 1.35, color: palette.text),
          ),
          const SizedBox(height: 6),
          Text(
            kKomiAboutFooterSecondary,
            style: TextStyle(
              fontSize: 12,
              height: 1.35,
              color: palette.footerMuted,
            ),
          ),
        ],
      ),
    );
  }
}
