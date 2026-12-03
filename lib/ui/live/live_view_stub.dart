import 'package:flutter/widgets.dart';

/// Fallback for platforms without a web view: nothing is shown.
class LiveView extends StatelessWidget {
  const LiveView({super.key, required this.url, this.onCentre});

  final Uri url;
  final ValueChanged<String>? onCentre;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
