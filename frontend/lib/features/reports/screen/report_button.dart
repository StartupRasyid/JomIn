import 'package:flutter/material.dart';

import 'report_sheet.dart';

/// Flag icon on the feed. Opens the "Report post" popup.
class ReportButton extends StatelessWidget {
  const ReportButton({super.key, required this.eventId});

  final String eventId;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      visualDensity: VisualDensity.compact,
      tooltip: 'Report post',
      onPressed: () => showReportSheet(context, eventId: eventId),
      icon: const Icon(Icons.flag_outlined, color: Colors.white, size: 24),
    );
  }
}