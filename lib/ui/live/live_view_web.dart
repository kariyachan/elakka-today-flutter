import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

/// Shows the live player page in an iframe (web build). The page remembers the centre picked
/// in its own storage, so [onCentre] isn't called here.
class LiveView extends StatelessWidget {
  const LiveView({super.key, required this.url, this.onCentre});

  final Uri url;
  final ValueChanged<String>? onCentre;

  static final Set<String> _registered = {};

  @override
  Widget build(BuildContext context) {
    final viewType = 'elakka-live-${url.toString().hashCode}';
    if (_registered.add(viewType)) {
      ui_web.platformViewRegistry.registerViewFactory(viewType, (int id) {
        return web.HTMLIFrameElement()
          ..src = url.toString()
          ..title = 'Spices Board live e-auction'
          ..allow = 'autoplay; encrypted-media; picture-in-picture; fullscreen'
          ..allowFullscreen = true
          ..style.border = '0'
          ..style.width = '100%'
          ..style.height = '100%';
      });
    }
    return HtmlElementView(viewType: viewType);
  }
}
