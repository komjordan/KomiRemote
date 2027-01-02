import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/formatter/id_formatter.dart' show trimID;
import 'package:flutter_hbb/desktop/komi_device_name.dart';
import 'package:flutter_hbb/desktop/komi_public_names.dart';
import 'package:flutter_hbb/desktop/komi_tool_icon.dart';
import 'package:flutter_hbb/desktop/widgets/komi_left_panel_logic.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/server_model.dart';
import 'package:provider/provider.dart';

export 'komi_left_panel_logic.dart';

/// Left column of the desktop home screen, matched to mockup C-final.
///
/// The ID gear inherited from RustDesk is intentionally absent. ID and name
/// settings stay on the Paramètres page (Sécurité). Without a reserved custom
/// name, the card shows the live machine name above an empty creation field.
class KomiLeftPanel extends StatefulWidget {
  final bool showIdentity;
  final VoidCallback? onEditPassword;

  const KomiLeftPanel({
    super.key,
    required this.showIdentity,
    this.onEditPassword,
  });

  @override
  State<KomiLeftPanel> createState() => _KomiLeftPanelState();
}

class _KomiLeftPanelState extends State<KomiLeftPanel> {
  final TextEditingController _name = TextEditingController();
  Timer? _debounce;
  int _generation = 0;
  bool _applyingConfirmed = false;
  bool _nameEdited = false;
  bool _checking = false;
  bool _submitting = false;
  bool _revealPassword = false;
  String? _checkingAlias;
  String? _checkedAlias;
  bool? _available;
  String? _errorText;

  bool get _french => komiLeftUsesFrench(localeName);

  @override
  void initState() {
    super.initState();
    _name.addListener(_onNameChanged);
    komiActivePublicName.addListener(_onConfirmedName);
    _applyConfirmedName();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _generation++;
    komiActivePublicName.removeListener(_onConfirmedName);
    _name.removeListener(_onNameChanged);
    _name.dispose();
    super.dispose();
  }

  String? get _confirmedAlias {
    final value = komiActivePublicName.value;
    if (value != null && validKomiAlias(value)) return value;
    return null;
  }

  /// Live hostname, the same fallback the home screen showed before.
  /// The legacy local alias is not read, and this value stays out of the
  /// creation field and the name registry.
  String get _machineName {
    var hostname = '';
    try {
      hostname = Platform.localHostname;
    } catch (_) {
      hostname = '';
    }
    return komiVisibleMachineName(hostname: hostname);
  }

  void _onConfirmedName() {
    _applyConfirmedName();
    if (mounted) setState(() {});
  }

  void _applyConfirmedName() {
    if (_nameEdited) return;
    final confirmed = _confirmedAlias;
    if (confirmed == null || _name.text == confirmed) return;
    _applyingConfirmed = true;
    _name.value = TextEditingValue(
      text: confirmed,
      selection: TextSelection.collapsed(offset: confirmed.length),
    );
    _applyingConfirmed = false;
  }

  void _onNameChanged() {
    if (_applyingConfirmed) return;
    _nameEdited = true;
    _scheduleAvailability();
    if (mounted) setState(() {});
  }

  void _scheduleAvailability() {
    _debounce?.cancel();
    _generation++;
    final generation = _generation;
    final alias = normalizeKomiHomeAlias(_name.text);
    if (_checkedAlias != alias) {
      _checkedAlias = null;
      _available = null;
      _errorText = null;
    }
    _checking = false;
    _checkingAlias = null;
    if (!validKomiAlias(alias) || alias == _confirmedAlias) return;
    if (isChangeIdDisabled() || KomiNameManagement.configured() == null) {
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (!mounted || generation != _generation) return;
      _requestAvailability(alias, generation);
    });
  }

  Future<void> _requestAvailability(String alias, int generation) async {
    final management = KomiNameManagement.configured();
    if (management == null) return;
    setState(() {
      _checking = true;
      _checkingAlias = alias;
      _available = null;
      _errorText = null;
    });
    try {
      final available = await management.availability(alias);
      if (!mounted || generation != _generation) return;
      if (normalizeKomiHomeAlias(_name.text) != alias) return;
      setState(() {
        _checking = false;
        _checkingAlias = null;
        _checkedAlias = alias;
        _available = available;
        _errorText = null;
      });
    } on PublicNameException catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _checking = false;
        _checkingAlias = null;
        _checkedAlias = alias;
        _available = null;
        _errorText = _visibleNameError(error.message);
      });
    }
  }

  String _visibleNameError(String message) {
    final trimmed = message.trim();
    if (trimmed.isEmpty) return komiLeftCopy('error', french: _french);
    return trimmed;
  }

  KomiLeftNameView _viewFor(ServerModel model) {
    return komiLeftNameView(
      raw: _name.text,
      confirmedAlias: _confirmedAlias,
      serviceReady: KomiNameManagement.configured() != null,
      changeDisabled: isChangeIdDisabled(),
      serverReady: model.connectStatus > 0,
      checking: _checking,
      checkingAlias: _checkingAlias,
      checkedAlias: _checkedAlias,
      available: _available,
      errorText: _errorText,
      french: _french,
    );
  }

  Future<bool> _unlockNameChange() async {
    if (isChangeIdDisabled()) return false;
    if (!bind.mainIsInstalled()) return true;
    final pin = bind.mainGetUnlockPin();
    if (pin.isEmpty || isUnlockPinDisabled()) {
      return callMainCheckSuperUserPermission();
    }
    if (!mounted) return false;
    final unlocked = await showDialog<bool>(
      context: context,
      builder: (context) => const _KomiUnlockPinDialog(),
    );
    return unlocked == true;
  }

  Future<void> _createName(ServerModel model) async {
    if (_submitting) return;
    final preview = _viewFor(model);
    if (!preview.canCreate || preview.operation == null) return;
    setState(() => _submitting = true);
    final alias = normalizeKomiHomeAlias(_name.text);
    try {
      if (!await _unlockNameChange()) return;
      if (!mounted) return;
      final management = KomiNameManagement.configured();
      final id = trimID(model.serverId.text);
      if (management == null || !validKomiId(id) || model.connectStatus <= 0) {
        setState(() {
          _checkedAlias = alias;
          _available = null;
          _errorText = management == null || !validKomiId(id)
              ? komiLeftCopy('service', french: _french)
              : komiLeftCopy('offline', french: _french);
        });
        return;
      }
      final current = _confirmedAlias;
      final operation = komiNameDialogOperation(current, alias);
      if (operation == null) {
        setState(() {
          _available = null;
          _errorText = null;
        });
        return;
      }
      final available = await management.availability(alias);
      if (!mounted) return;
      if (!available) {
        setState(() {
          _checking = false;
          _checkedAlias = alias;
          _available = false;
          _errorText = null;
        });
        return;
      }
      await management.change(
        operation,
        operation == 'register' ? alias : current!,
        id,
        newAlias: operation == 'rename' ? alias : null,
      );
      if (!mounted) return;
      _nameEdited = false;
      komiActivePublicName.value = alias;
      setState(() {
        _checking = false;
        _checkedAlias = null;
        _available = null;
        _errorText = null;
      });
    } on PublicNameException catch (error) {
      if (!mounted) return;
      setState(() {
        _checking = false;
        _checkedAlias = alias;
        _available = null;
        _errorText = _visibleNameError(error.message);
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _copyId(String value) {
    final id = value.trim();
    if (id.isEmpty) return;
    Clipboard.setData(ClipboardData(text: id));
    showToast(komiLeftCopy('copied', french: _french));
  }

  void _copyPassword(KomiLeftPasswordView view) {
    final secret = view.secret;
    if (!view.canCopy || secret == null || secret.isEmpty) return;
    Clipboard.setData(ClipboardData(text: secret));
    showToast(translate('Copied'));
  }

  double _textWidth(BuildContext context, String text, TextStyle style) {
    if (text.isEmpty) return 0;
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.size.width;
    painter.dispose();
    return width;
  }

  Future<void> _toggleTheme() async {
    final next = MyTheme.currentThemeMode() == ThemeMode.light
        ? ThemeMode.dark
        : ThemeMode.light;
    await MyTheme.changeDarkMode(next);
  }

  @override
  Widget build(BuildContext context) {
    final colors = KomiLeftPalette.of(Theme.of(context).brightness);
    final french = _french;
    return SizedBox(
      width: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const KomiLogoZoneBackdrop(
            child: Padding(
              padding: EdgeInsets.fromLTRB(18, 18, 18, 23),
              child: _KomiBrand(),
            ),
          ),
          if (widget.showIdentity)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Consumer<ServerModel>(
                builder: (context, model, child) {
                  final view = _viewFor(model);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _addressCard(colors, french, model, view),
                      const SizedBox(height: 12),
                      _passwordCard(colors, model),
                    ],
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _addressCard(
    KomiLeftPalette colors,
    bool french,
    ServerModel model,
    KomiLeftNameView view,
  ) {
    final id = model.serverId.text;
    return _KomiCard(
      colors: colors,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  komiLeftCopy('address', french: french),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: colors.muted,
                  ),
                ),
              ),
              KomiHoverTone(
                child: IconButton(
                  tooltip: komiLeftCopy('theme', french: french),
                  onPressed: _toggleTheme,
                  icon: const KomiToolIcon(
                    icon: Icons.wb_sunny_outlined,
                    size: 16,
                  ),
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints.tightFor(width: 30, height: 30),
                  splashRadius: 16,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onDoubleTap: () => _copyId(id),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      id,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 21,
                        height: 1.2,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.8,
                        color: colors.text,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _KomiBorderIcon(
                colors: colors,
                icon: Icons.content_copy_outlined,
                tooltip: komiLeftCopy('copy', french: french),
                onPressed: () => _copyId(id),
              ),
            ],
          ),
          Container(
            margin: const EdgeInsets.only(top: 17),
            padding: const EdgeInsets.only(top: 16),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: colors.line)),
            ),
            child: _nameSection(colors, french, model, view),
          ),
        ],
      ),
    );
  }

  Widget _nameSection(
    KomiLeftPalette colors,
    bool french,
    ServerModel model,
    KomiLeftNameView view,
  ) {
    final locked = isChangeIdDisabled();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          translate('komi_home_device_name'),
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: colors.text,
          ),
        ),
        const SizedBox(height: 7),
        Text(
          komiLeftCopy('help', french: french),
          style: TextStyle(
            fontSize: 12,
            height: 1.5,
            color: colors.muted,
          ),
        ),
        const SizedBox(height: 12),
        if (_confirmedAlias == null) ...[
          KomiCurrentMachineNameLine(
            name: _machineName,
            french: french,
            labelColor: colors.muted,
            nameColor: colors.text,
          ),
          const SizedBox(height: 12),
        ],
        Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: colors.field,
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: colors.line),
          ),
          child: Row(
            children: [
              const KomiToolIcon(icon: Icons.alternate_email, size: 16),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _name,
                  enabled: !locked,
                  autocorrect: false,
                  enableSuggestions: false,
                  inputFormatters: const [_KomiAliasFormatter()],
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: colors.text,
                  ),
                  decoration: komiLeftFlatFieldDecoration,
                ).workaroundFreezeLinuxMint(),
              ),
              const SizedBox(width: 8),
              Text(
                '${_name.text.length}/$kKomiLeftNameMaxLength',
                style: TextStyle(fontSize: 11, color: colors.muted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 11),
        _nameActions(colors, french, model, view),
      ],
    );
  }

  Widget _nameActions(
    KomiLeftPalette colors,
    bool french,
    ServerModel model,
    KomiLeftNameView view,
  ) {
    final statusStyle = TextStyle(
      fontSize: 11,
      height: 1.25,
      color: colors.muted,
    );
    const buttonStyle = TextStyle(fontSize: 12, fontWeight: FontWeight.w600);
    final label = komiLeftCopy('create', french: french);
    return LayoutBuilder(
      builder: (context, constraints) {
        final iconWidth =
            view.phase == KomiLeftNamePhase.available && view.status.isNotEmpty
                ? 19.0
                : 0.0;
        final sideBySide = komiLeftStatusFitsBesideButton(
          maxWidth: constraints.maxWidth,
          statusWidth:
              _textWidth(context, view.status, statusStyle) + iconWidth,
          // Horizontal padding, border, and a small safety margin.
          buttonWidth: _textWidth(context, label, buttonStyle) + 28,
        );
        final status = _nameStatus(
          view,
          statusStyle,
          maxLines: sideBySide ? 1 : 2,
        );
        final button = _createButton(colors, french, model, view);
        if (sideBySide) {
          return Row(
            children: [
              Expanded(child: status),
              const SizedBox(width: 5),
              button,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            status,
            const SizedBox(height: 6),
            Align(alignment: Alignment.centerRight, child: button),
          ],
        );
      },
    );
  }

  Widget _nameStatus(
    KomiLeftNameView view,
    TextStyle statusStyle, {
    required int maxLines,
  }) {
    if (view.status.isEmpty) return const SizedBox(height: 16);
    final available = view.phase == KomiLeftNamePhase.available;
    return Row(
      children: [
        if (available) ...[
          const KomiToolIcon(icon: Icons.check, size: 14, active: true),
          const SizedBox(width: 5),
        ],
        Flexible(
          child: Text(
            view.status,
            maxLines: maxLines,
            softWrap: maxLines > 1,
            overflow: TextOverflow.ellipsis,
            style: statusStyle,
          ),
        ),
      ],
    );
  }

  Widget _createButton(
    KomiLeftPalette colors,
    bool french,
    ServerModel model,
    KomiLeftNameView view,
  ) {
    final enabled = view.canCreate && !_submitting;
    return SizedBox(
      height: 31,
      child: OutlinedButton(
        onPressed: enabled ? () => _createName(model) : null,
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.text,
          backgroundColor: colors.panel,
          disabledForegroundColor: colors.muted,
          side: BorderSide(color: colors.line),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          minimumSize: const Size(0, 31),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
          textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
        child: Text(komiLeftCopy('create', french: french)),
      ),
    );
  }

  Widget _passwordCard(KomiLeftPalette colors, ServerModel model) {
    final view = komiLeftPasswordView(
      raw: model.serverPasswd.text,
      approveMode: model.approveMode,
      verificationMethod: model.verificationMethod,
      french: _french,
    );
    final revealed = view.canReveal && _revealPassword;
    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _KomiBorderIcon(
          colors: colors,
          icon: revealed
              ? Icons.visibility_off_outlined
              : Icons.visibility_outlined,
          tooltip: revealed
              ? translate('komi_hide_password')
              : translate('komi_show_password'),
          onPressed: view.canReveal
              ? () => setState(() => _revealPassword = !revealed)
              : null,
        ),
        const SizedBox(width: 6),
        _KomiBorderIcon(
          colors: colors,
          icon: Icons.refresh,
          tooltip: translate('Refresh Password'),
          onPressed:
              view.canRefresh ? () => bind.mainUpdateTemporaryPassword() : null,
        ),
        const SizedBox(width: 6),
        _KomiBorderIcon(
          colors: colors,
          icon: Icons.edit_outlined,
          tooltip: translate('Change Password'),
          onPressed: widget.onEditPassword,
        ),
      ],
    );
    return _KomiCard(
      colors: colors,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            translate('One-time Password'),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: colors.muted,
            ),
          ),
          const SizedBox(height: 13),
          if (view.hasSecret)
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onDoubleTap: () => _copyPassword(view),
                    child: Text(
                      revealed
                          ? view.secret!
                          : komiLeftMaskedPassword(view.secret!),
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.fade,
                      style: TextStyle(
                        fontSize: 17,
                        height: 1,
                        letterSpacing: revealed ? 0.4 : 4,
                        fontWeight: FontWeight.w500,
                        color: colors.text,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                actions,
              ],
            )
          else
            KomiLeftPasswordStatus(
              status: view.status,
              actionsWidth: kKomiLeftPasswordActionsWidth,
              style: TextStyle(
                fontSize: 12,
                height: 1.35,
                fontWeight: FontWeight.w500,
                color: colors.muted,
              ),
              actions: actions,
            ),
        ],
      ),
    );
  }
}

class _KomiBrand extends StatelessWidget {
  const _KomiBrand();

  @override
  Widget build(BuildContext context) {
    final colors = KomiLeftPalette.of(Theme.of(context).brightness);
    final word = TextStyle(
      fontSize: 29,
      height: 1,
      letterSpacing: -1,
      color: colors.text,
      fontWeight: FontWeight.w600,
    );
    return Row(
      children: [
        Image.asset(
          'assets/icon.png',
          width: 43,
          height: 43,
          filterQuality: FilterQuality.medium,
          errorBuilder: (context, error, stackTrace) => SvgPicture.asset(
            'assets/icon.svg',
            width: 43,
            height: 43,
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text.rich(
            TextSpan(
              style: word,
              children: [
                const TextSpan(text: 'Komi '),
                TextSpan(
                  text: 'Remote',
                  style: word.copyWith(
                    color: colors.accent,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.fade,
            softWrap: false,
          ),
        ),
      ],
    );
  }
}

class _KomiCard extends StatelessWidget {
  final KomiLeftPalette colors;
  final Widget child;

  const _KomiCard({required this.colors, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 15, 12, 15),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.line),
      ),
      child: child,
    );
  }
}

class _KomiBorderIcon extends StatelessWidget {
  final KomiLeftPalette colors;
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  const _KomiBorderIcon({
    required this.colors,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Tooltip(
      message: tooltip,
      child: KomiHoverTone(
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(7),
          child: Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(7),
              border: Border.all(color: colors.line),
            ),
            child: KomiToolIcon(
              icon: icon,
              size: 16,
              enabled: enabled,
            ),
          ),
        ),
      ),
    );
  }
}

class _KomiAliasFormatter extends TextInputFormatter {
  const _KomiAliasFormatter();

  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    final cleaned =
        newValue.text.toLowerCase().replaceAll(RegExp(r'[^a-z0-9_-]'), '');
    final text = cleaned.length > kKomiLeftNameMaxLength
        ? cleaned.substring(0, kKomiLeftNameMaxLength)
        : cleaned;
    if (text == newValue.text) return newValue;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

/// Same install lock as Paramètres > Sécurité: empty PIN asks for the system
/// privilege, otherwise the stored PIN must match. The PIN is never logged.
class _KomiUnlockPinDialog extends StatefulWidget {
  const _KomiUnlockPinDialog();

  @override
  State<_KomiUnlockPinDialog> createState() => _KomiUnlockPinDialogState();
}

class _KomiUnlockPinDialogState extends State<_KomiUnlockPinDialog> {
  final TextEditingController _pin = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  void _submit() {
    final expected = bind.mainGetUnlockPin();
    if (_pin.text.trim() != expected) {
      setState(() => _error = translate('Wrong PIN'));
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(translate('Unlock Security Settings')),
      content: TextField(
        controller: _pin,
        autofocus: true,
        obscureText: true,
        autocorrect: false,
        enableSuggestions: false,
        decoration: InputDecoration(
          labelText: translate('PIN'),
          errorText: _error,
        ),
        onSubmitted: (_) => _submit(),
      ).workaroundFreezeLinuxMint(),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(translate('Cancel')),
        ),
        TextButton(
          onPressed: _submit,
          child: Text(translate('OK')),
        ),
      ],
    );
  }
}
