// Startup update notification for KomiRemote (desktop only). Checks the
// latest GitHub release at most once per 24h, never blocks startup, stays
// silent on any error and never downloads or runs anything: "Installer"
// only opens the verified asset or release page in the browser.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/desktop/komi_branding.dart';
import 'package:flutter_hbb/desktop/komi_update_logic.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

const String kKomiUpdateLastCheckOption = 'komi-update-last-check';

bool _komiUpdateCheckStarted = false;

void komiScheduleUpdateCheck() {
  if (!isKomiRemote || !isDesktop || _komiUpdateCheckStarted) return;
  _komiUpdateCheckStarted = true;
  Future.delayed(const Duration(seconds: 5), () {
    unawaited(_komiCheckForUpdate().catchError((_) {}));
  });
}

String komiHostPlatform() {
  if (Platform.isWindows) return 'windows';
  if (Platform.isMacOS) return 'macos';
  if (Platform.isLinux) return 'linux';
  return Platform.operatingSystem;
}

String komiHostArch() {
  final marker = Platform.version.toLowerCase();
  if (marker.contains('arm64') || marker.contains('aarch64')) return 'arm64';
  return 'x64';
}

class KomiReleaseFetch {
  final int? statusCode;
  final String? body;
  final bool transportError;

  const KomiReleaseFetch({
    this.statusCode,
    this.body,
    this.transportError = false,
  });
}

Future<KomiReleaseFetch> komiFetchLatestRelease() async {
  final manifestUri = Uri.parse(kKomiUpdateManifestUrl);
  if (!komiIsAllowedUpdateUri(manifestUri)) {
    return const KomiReleaseFetch(transportError: true);
  }
  final client = http.Client();
  try {
    final request = http.Request('GET', manifestUri)
      ..followRedirects = false
      ..headers['Accept'] = 'application/vnd.github+json'
      ..headers['User-Agent'] = 'KomiRemote';
    final response = await client.send(request).timeout(kKomiUpdateTimeout);
    final bytes = await response.stream.toBytes().timeout(kKomiUpdateTimeout);
    if (bytes.length > kKomiUpdateMaxBytes) {
      return KomiReleaseFetch(
        statusCode: response.statusCode,
        transportError: true,
      );
    }
    return KomiReleaseFetch(
      statusCode: response.statusCode,
      body: utf8.decode(bytes, allowMalformed: true),
    );
  } catch (_) {
    return const KomiReleaseFetch(transportError: true);
  } finally {
    client.close();
  }
}

Future<void> _komiCheckForUpdate() async {
  try {
    final now = DateTime.now().millisecondsSinceEpoch;
    final last =
        int.tryParse(bind.mainGetLocalOption(key: kKomiUpdateLastCheckOption));
    if (!komiUpdateCheckDue(last, now)) return;
    await bind.mainSetLocalOption(
        key: kKomiUpdateLastCheckOption, value: now.toString());

    final fetch = await komiFetchLatestRelease();
    if (fetch.transportError ||
        fetch.statusCode != 200 ||
        fetch.body == null) {
      return;
    }
    final info = komiNewerUpdate(
      fetch.body!,
      platform: komiHostPlatform(),
      arch: komiHostArch(),
    );
    if (info == null) return;
    _komiShowUpdateDialog(info);
  } catch (_) {
    // Silent by design: no network, timeout, bad JSON, etc.
  }
}

Future<KomiManualUpdateResult> komiCheckForUpdateNow() async {
  try {
    if (!isKomiRemote || !isDesktop) {
      return const KomiManualUpdateResult(KomiManualUpdateKind.networkError);
    }
    final fetch = await komiFetchLatestRelease();
    return komiClassifyManualUpdate(
      statusCode: fetch.statusCode,
      body: fetch.body,
      transportError: fetch.transportError,
      platform: komiHostPlatform(),
      arch: komiHostArch(),
    );
  } catch (_) {
    return const KomiManualUpdateResult(KomiManualUpdateKind.networkError);
  }
}

void komiOpenUpdate(KomiUpdateInfo info) {
  if (komiIsAllowedUpdateUri(info.url)) {
    launchUrl(info.url, mode: LaunchMode.externalApplication);
  }
}

void _komiShowUpdateDialog(KomiUpdateInfo info) {
  gFFI.dialogManager.show(
    (setState, close, context) => CustomAlertDialog(
      title: Text(translate('komi_update_available')
          .replaceAll('{}', info.version)),
      content: info.notes.isEmpty
          ? const SizedBox.shrink()
          : SelectableText(info.notes),
      actions: [
        dialogButton('komi_update_later', isOutline: true, onPressed: close),
        dialogButton('Install', onPressed: () {
          close();
          komiOpenUpdate(info);
        }),
      ],
      onSubmit: close,
      onCancel: close,
    ),
    tag: 'komi-update-available',
  );
}

class KomiUpdatePanel extends StatefulWidget {
  const KomiUpdatePanel({Key? key}) : super(key: key);

  @override
  State<KomiUpdatePanel> createState() => _KomiUpdatePanelState();
}

class _KomiUpdatePanelState extends State<KomiUpdatePanel> {
  bool _checking = false;
  KomiManualUpdateResult? _result;

  Widget _openButton(KomiUpdateInfo info) {
    return ElevatedButton(
      onPressed: () => komiOpenUpdate(info),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 15),
        child: Text(kKomiUpdateOpenLabel),
      ),
    );
  }

  Future<void> _check() async {
    if (_checking) return;
    setState(() {
      _checking = true;
      _result = null;
    });
    final result = await komiCheckForUpdateNow();
    if (!mounted) return;
    setState(() {
      _checking = false;
      _result = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    final rawInfo = result?.info;
    final KomiUpdateInfo? info =
        result?.kind == KomiManualUpdateKind.available &&
                rawInfo != null &&
                komiIsAllowedUpdateUri(rawInfo.url)
            ? rawInfo
            : null;
    String? message;
    if (_checking) {
      message = kKomiUpdateCheckingMessage;
    } else if (result != null) {
      message = komiManualUpdateMessage(
        result.kind,
        version: rawInfo?.version ?? '',
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            kKomiUpdateSectionTitle,
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          if (message != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(message),
            ),
          if (info != null && info.notes.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: SelectableText(info.notes),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton(
                  onPressed: _checking ? null : _check,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 15),
                    child: Text(kKomiUpdateCheckLabel),
                  ),
                ),
                if (info != null) _openButton(info),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
