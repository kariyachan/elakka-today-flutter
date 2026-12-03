import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

/// Shows the live player page in a WebView. Links that leave the page (e.g. YouTube's own
/// "Watch on YouTube") open in the YouTube app or browser instead.
class LiveView extends StatefulWidget {
  const LiveView({super.key, required this.url, this.onCentre});

  final Uri url;

  /// Called with the centre id when the viewer picks a centre in the page.
  final ValueChanged<String>? onCentre;

  @override
  State<LiveView> createState() => _LiveViewState();
}

class _LiveViewState extends State<LiveView> {
  late final WebViewController _controller = _create();

  WebViewController _create() {
    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      // The page reports the centre the viewer picks, so the app can open on it next time.
      ..addJavaScriptChannel('ElakkaLive', onMessageReceived: (message) => widget.onCentre?.call(message.message))
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (request) {
          final uri = Uri.tryParse(request.url);
          // Keep the player page and YouTube's embedded player inside the view.
          final inside = uri != null &&
              (uri.host == widget.url.host || (uri.host.endsWith('youtube.com') && uri.path.startsWith('/embed')));
          if (inside || !request.isMainFrame) return NavigationDecision.navigate;
          if (uri != null) launchUrl(uri, mode: LaunchMode.externalApplication);
          return NavigationDecision.prevent;
        },
      ));
    final platform = controller.platform;
    if (platform is AndroidWebViewController) {
      // Muted autoplay, as on the website.
      platform.setMediaPlaybackRequiresUserGesture(false);
    }
    controller.loadRequest(widget.url);
    return controller;
  }

  @override
  void didUpdateWidget(LiveView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) _controller.loadRequest(widget.url);
  }

  @override
  Widget build(BuildContext context) {
    if (defaultTargetPlatform != TargetPlatform.android) return const SizedBox.shrink();
    return WebViewWidget(controller: _controller);
  }
}
