import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config.dart';
import '../../i18n/i18n.dart';
import '../../state/app_state.dart';
import '../live/live_view.dart';
import '../theme.dart';
import 'common.dart';

/// "Watch the auction live": the Spices Board's official stream, played from YouTube via
/// the website's player page (which picks the centre streaming today and captions it).
/// The player opens on the centre picked last time (Bodinayakanur or Puttady), kept in the
/// app's settings; until one is picked, on Puttady.
class LiveCard extends StatefulWidget {
  const LiveCard({super.key});

  /// Height of the page's centre tabs (~38px) and caption (~38px) above the player, with room
  /// to spare.
  static const double chromeHeight = 84;

  /// Shortest player worth showing, so a landscape phone still gets a usable picture.
  static const double minPlayerHeight = 180;

  /// Share of the screen height the player may take, so on wide screens it stays in view
  /// with the rest of the page around it.
  static const double maxScreenShare = 0.5;

  /// Height of the box for the player page, [width] wide on a screen [screenHeight] tall: a
  /// full-width 16:9 player, but no taller than half the screen (the page then shows the
  /// largest 16:9 player that fits, centred).
  static double playerBoxHeight(double width, double screenHeight) {
    final full = width * 9 / 16;
    final cap = (screenHeight * maxScreenShare).clamp(minPlayerHeight, double.infinity);
    return (full < cap ? full : cap) + chromeHeight;
  }

  @override
  State<LiveCard> createState() => _LiveCardState();
}

class _LiveCardState extends State<LiveCard> {
  Uri? _url;
  String? _urlKey;

  /// The page's address. Picking a centre must not reload the page, so the saved centre is
  /// read only when the page has to reload anyway (first load, language or theme change).
  Uri _playerUrl(AppState state, bool dark) {
    final key = '${state.lang.name}/$dark';
    if (_url == null || key != _urlKey) {
      _urlKey = key;
      _url = AppConfig.livePlayer(lang: state.lang.name, dark: dark, centre: state.settings.liveCentre ?? AppConfig.defaultLiveCentre);
    }
    return _url!;
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    if (!state.livePlayer) return const SizedBox.shrink();
    final c = context.c;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final url = _playerUrl(state, dark);
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: CardHeader(icon: Icons.smart_display_outlined, title: t('live.title'), subtitle: t('live.subtitle')),
          ),
          Divider(color: c.line),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: LayoutBuilder(
              builder: (context, box) => SizedBox(
                height: LiveCard.playerBoxHeight(box.maxWidth, MediaQuery.sizeOf(context).height),
                child: LiveView(url: url, onCentre: (centre) => state.settings.liveCentre = centre),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Footnote(t('live.note')),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 16,
                  children: [
                    for (final ch in AppConfig.liveChannels)
                      TextButton.icon(
                        style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
                        onPressed: () => launchUrl(Uri.parse(ch.url), mode: LaunchMode.externalApplication),
                        icon: const Icon(Icons.open_in_new, size: 14),
                        label: Text(t('live.openYoutube', {'centre': t(ch.key)}), style: const TextStyle(fontSize: 12)),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
