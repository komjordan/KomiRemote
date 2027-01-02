import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/desktop/komi_branding.dart';
import 'package:flutter_hbb/desktop/pages/desktop_home_page.dart';
import 'package:flutter_hbb/desktop/pages/desktop_setting_page.dart';
import 'package:flutter_hbb/desktop/widgets/komi_top_bar.dart';
import 'package:flutter_hbb/desktop/widgets/tabbar_widget.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/state_model.dart';
import 'package:get/get.dart';
import 'package:window_manager/window_manager.dart';
// import 'package:flutter/services.dart';

import '../../common/shared_state.dart';

class DesktopTabPage extends StatefulWidget {
  const DesktopTabPage({Key? key}) : super(key: key);

  @override
  State<DesktopTabPage> createState() => _DesktopTabPageState();

  static void openKomiSettings(SettingsTabKey page) {
    DesktopSettingPage.switch2page(page);
    // The settings page may register its controller only after the next frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      DesktopSettingPage.switch2page(page);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        DesktopSettingPage.switch2page(page);
      });
    });
  }

  static void onAddSetting(
      {SettingsTabKey initialPage = SettingsTabKey.general}) {
    try {
      DesktopTabController tabController = Get.find<DesktopTabController>();
      tabController.add(TabInfo(
          key: kTabLabelSettingPage,
          label: kTabLabelSettingPage,
          selectedIcon: Icons.build_sharp,
          unselectedIcon: Icons.build_outlined,
          page: DesktopSettingPage(
            key: const ValueKey(kTabLabelSettingPage),
            initialTabkey: initialPage,
          )));
    } catch (e) {
      debugPrintStack(label: '$e');
    }
  }
}

class _DesktopTabPageState extends State<DesktopTabPage> {
  final tabController = DesktopTabController(tabType: DesktopTabType.main);

  _DesktopTabPageState() {
    RemoteCountState.init();
    Get.put<DesktopTabController>(tabController);
    tabController.add(TabInfo(
        key: kTabLabelHomePage,
        label: kTabLabelHomePage,
        selectedIcon: Icons.home_sharp,
        unselectedIcon: Icons.home_outlined,
        closable: false,
        page: DesktopHomePage(
          key: const ValueKey(kTabLabelHomePage),
        )));
    if (isKomiRemote &&
        !bind.isIncomingOnly() &&
        !bind.isDisableSettings() &&
        DesktopSettingPage.tabKeys.isNotEmpty) {
      final initial = DesktopSettingPage.tabKeys.contains(SettingsTabKey.general)
          ? SettingsTabKey.general
          : DesktopSettingPage.tabKeys.first;
      tabController.add(
          TabInfo(
              key: kTabLabelSettingPage,
              label: kTabLabelSettingPage,
              selectedIcon: Icons.settings_outlined,
              unselectedIcon: Icons.settings_outlined,
              closable: false,
              page: DesktopSettingPage(
                key: const ValueKey(kTabLabelSettingPage),
                initialTabkey: initial,
              )),
          select: false);
    }
    if (bind.isIncomingOnly()) {
      tabController.onSelected = (key) {
        if (key == kTabLabelHomePage) {
          windowManager.setSize(getIncomingOnlyHomeSize());
          setResizable(false);
        } else {
          windowManager.setSize(getIncomingOnlySettingsSize());
          setResizable(true);
        }
      };
    }
  }

  @override
  void initState() {
    super.initState();
    // HardwareKeyboard.instance.addHandler(_handleKeyEvent);
  }

  /*
  bool _handleKeyEvent(KeyEvent event) {
    if (!mouseIn && event is KeyDownEvent) {
      print('key down: ${event.logicalKey}');
      shouldBeBlocked(_block, canBeBlocked);
    }
    return false; // allow it to propagate
  }
  */

  @override
  void dispose() {
    // HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    Get.delete<DesktopTabController>();

    super.dispose();
  }

  List<KomiMainMenuAction> _komiMenuActions() {
    final keys = DesktopSettingPage.tabKeys;
    final settingsOk = !bind.isIncomingOnly() && !bind.isDisableSettings();
    return komiMainMenuActions(
      settingsEnabled:
          settingsOk && keys.contains(SettingsTabKey.general),
      safetyEnabled: settingsOk && keys.contains(SettingsTabKey.safety),
      networkEnabled: settingsOk && keys.contains(SettingsTabKey.network),
      aboutEnabled: keys.contains(SettingsTabKey.about),
      settingsLabel: translate('Settings'),
      customNameLabel: translate('komi_home_device_name'),
      relayLabel: translate('ID/Relay Server'),
      aboutLabel: translate('About'),
    );
  }

  void _onKomiMenu(String id) {
    switch (id) {
      case KomiMainMenuAction.settings:
        DesktopTabPage.openKomiSettings(SettingsTabKey.general);
        break;
      case KomiMainMenuAction.customName:
        DesktopTabPage.openKomiSettings(SettingsTabKey.safety);
        break;
      case KomiMainMenuAction.relay:
        DesktopTabPage.openKomiSettings(SettingsTabKey.network);
        break;
      case KomiMainMenuAction.about:
        DesktopTabPage.openKomiSettings(SettingsTabKey.about);
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tabWidget = Container(
        child: Scaffold(
            backgroundColor: Theme.of(context).colorScheme.background,
            body: DesktopTab(
              controller: tabController,
              komiMenuActions: isKomiRemote ? _komiMenuActions() : const [],
              onKomiMenuAction: isKomiRemote ? _onKomiMenu : null,
              tail: isKomiRemote
                  ? null
                  : Offstage(
                      offstage:
                          bind.isIncomingOnly() || bind.isDisableSettings(),
                      child: ActionIcon(
                        message: 'Settings',
                        icon: IconFont.menu,
                        onTap: DesktopTabPage.onAddSetting,
                        isClose: false,
                      ),
                    ),
            )));
    return isMacOS || kUseCompatibleUiMode
        ? tabWidget
        : Obx(
            () => DragToResizeArea(
              resizeEdgeSize: stateGlobal.resizeEdgeSize.value,
              enableResizeEdges: windowManagerEnableResizeEdges,
              child: tabWidget,
            ),
          );
  }
}
