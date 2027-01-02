import 'package:flutter/material.dart';
import 'package:percent_indicator/linear_percent_indicator.dart';

/// File name shown for a transfer. A stored basename wins. A full path,
/// in either field, is reduced to its last segment.
String transferJobDisplayName(String fileName, String jobName) {
  final name = fileName.trim();
  if (name.isNotEmpty && !transferPathHasSeparator(name)) return name;
  final source = name.isNotEmpty ? name : jobName.trim();
  if (source.isEmpty) return '';
  return transferPathBasename(source);
}

/// Full path for a tooltip, when it says more than the visible name.
String? transferJobTooltip(String fileName, String jobName) {
  final label = transferJobDisplayName(fileName, jobName);
  final job = jobName.trim();
  if (job.isNotEmpty && job != label) return job;
  final file = fileName.trim();
  if (file.isNotEmpty && file != label) return file;
  return null;
}

bool transferPathHasSeparator(String value) =>
    value.contains('/') || value.contains(r'\');

String transferPathBasename(String value) {
  var text = value.trim();
  while ((text.endsWith('/') || text.endsWith(r'\')) && text.length > 1) {
    text = text.substring(0, text.length - 1);
  }
  final slash = text.lastIndexOf('/');
  final back = text.lastIndexOf(r'\');
  final cut = slash > back ? slash : back;
  if (cut < 0 || cut + 1 >= text.length) return text;
  return text.substring(cut + 1);
}

class TransferJobTitle extends StatelessWidget {
  final String fileName;
  final String jobName;

  const TransferJobTitle({
    Key? key,
    required this.fileName,
    required this.jobName,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final label = transferJobDisplayName(fileName, jobName);
    final text = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      softWrap: false,
    );
    final tip = transferJobTooltip(fileName, jobName);
    if (tip == null) return text;
    return Tooltip(
      waitDuration: const Duration(milliseconds: 500),
      message: tip,
      child: text,
    );
  }
}

/// Percent and speed sit on opposite sides, above the bar, so they stay
/// readable when the transfer column is narrow.
class TransferProgressReadout extends StatelessWidget {
  final String percentText;
  final String? speedText;
  final double percent;
  final Color progressColor;
  final Color backgroundColor;

  const TransferProgressReadout({
    Key? key,
    required this.percentText,
    required this.percent,
    required this.progressColor,
    required this.backgroundColor,
    this.speedText,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).textTheme.bodyMedium?.color;
    final fraction = percent.isFinite ? percent.clamp(0.0, 1.0) : 0.0;
    final speed = speedText?.trim() ?? '';
    final showSpeed = speed.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: showSpeed ? 6 : 0),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      percentText,
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: color,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (showSpeed)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        speed,
                        maxLines: 1,
                        softWrap: false,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                          color: color,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        LinearPercentIndicator(
          padding: EdgeInsets.zero,
          animateFromLastPercent: true,
          animation: false,
          barRadius: const Radius.circular(8),
          percent: fraction,
          progressColor: progressColor,
          backgroundColor: backgroundColor,
          lineHeight: 8,
        ),
      ],
    );
  }
}
