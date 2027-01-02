import 'package:flutter/material.dart';
import 'package:flutter_hbb/common/komi_menu_highlight.dart';

/// Une entrée de menu à pastille, avec ou sans icône.
class KomiMenuChoice {
  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback? onSelected;

  const KomiMenuChoice({
    required this.label,
    this.icon,
    required this.selected,
    this.onSelected,
  });
}

/// Menu Disposition : la vue choisie est en #4FBB85, le survol est une teinte.
List<PopupMenuEntry<int>> komiPeerViewMenuEntries({
  required String title,
  required TextStyle titleStyle,
  required List<KomiMenuChoice> choices,
}) {
  return komiChoiceMenuEntries(
    title: title,
    titleStyle: titleStyle,
    choices: choices,
    strongHover: false,
  );
}

/// Lignes radio d'un [showMenu]. [strongHover] aligne le survol sur #4FBB85.
List<PopupMenuEntry<int>> komiChoiceMenuEntries({
  required String title,
  required TextStyle titleStyle,
  required List<KomiMenuChoice> choices,
  bool strongHover = true,
}) {
  final int selectedIndex = choices.indexWhere((choice) => choice.selected);
  return [
    PopupMenuItem<int>(
      enabled: false,
      height: 36,
      child: Text(title, style: titleStyle),
    ),
    for (var i = 0; i < choices.length; i++)
      PopupMenuItem<int>(
        value: i,
        enabled: choices[i].onSelected != null,
        height: 40,
        padding: EdgeInsets.zero,
        onTap: choices[i].onSelected,
        child: KomiMenuLine(
          selected: choices[i].selected,
          strongHover: strongHover,
          minHeight: 40,
          builder: (context, foreground) {
            final Color ink = foreground ??
                titleStyle.color ??
                Theme.of(context).colorScheme.onSurface;
            return Row(
              children: [
                if (choices[i].icon != null) ...[
                  Icon(choices[i].icon, size: 18, color: ink),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Text(
                    choices[i].label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: ink,
                      fontSize: titleStyle.fontSize,
                      fontWeight: titleStyle.fontWeight,
                    ),
                  ),
                ),
                IgnorePointer(
                  child: Radio<int>(
                    value: i,
                    groupValue: selectedIndex < 0 ? null : selectedIndex,
                    onChanged: choices[i].onSelected == null ? null : (_) {},
                    fillColor: MaterialStatePropertyAll(ink),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ],
            );
          },
        ),
      ),
  ];
}
