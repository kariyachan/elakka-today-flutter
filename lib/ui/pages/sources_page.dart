import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config.dart';
import '../../i18n/i18n.dart';
import '../../logic/analytics.dart';
import '../../logic/format.dart';
import '../../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/controls.dart';

// Sources: where the figures come from, how fresh they are, how they're calculated, the
// sync log and the records excluded or cleaned. Ported from the website's DataStatus page.

class SourcesPage extends StatefulWidget {
  const SourcesPage({super.key});

  @override
  State<SourcesPage> createState() => _SourcesPageState();
}

class _SourcesPageState extends State<SourcesPage> {
  bool _showCleaned = false;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = context.c;
    final data = state.data!;
    final status = data.status;
    final health = healthOf(status);
    final counts = data.counts;
    final used = counts.ok + counts.cleaned;
    final flagged = counts.cleaned + counts.invalid + counts.duplicate;
    final dates = data.all.map((r) => r.date).toList()..sort();
    final checkHint = switch (status?.result) {
      'failed' => t('src.checkFailed', {'n': status?.consecutiveFailures ?? 1}),
      'updated' => t('src.checkUpdated'),
      'unchanged' => status?.mode == 'quick' ? t('src.checkQuick') : t('src.checkFull'),
      _ => t('src.checkUnknown'),
    };
    final (healthColor, healthLabel) = switch (health) {
      Health.ok => (c.up, t('src.healthOk')),
      Health.stale => (const Color(0xFFD69E2E), t('src.healthStale')),
      Health.failed => (c.down, t('src.healthFailed')),
      Health.unknown => (c.muted, t('src.healthUnknown')),
    };
    final flaggedRows = data.all.where((r) => r.status == 'invalid' || r.status == 'duplicate' || (_showCleaned && r.status == 'cleaned')).toList();
    final unpublished = data.valid.where((r) => r.isUnpublished).toList();
    final todaysLog = syncLogForToday(data.syncLog);

    Widget fact(String label, String value) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: TextStyle(fontSize: 11.5, color: c.muted)),
            Text(value, style: TextStyle(fontSize: 13.5, color: c.ink)),
          ]),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageTitle(t('src.title'), subtitle: Text(t('src.subtitle'), style: TextStyle(fontSize: 13, color: c.muted))),
        // Health
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t('src.health'), style: TextStyle(fontSize: 12, color: c.muted)),
            const SizedBox(height: 6),
            Row(children: [
              Container(width: 10, height: 10, decoration: BoxDecoration(color: healthColor, shape: BoxShape.circle)),
              const SizedBox(width: 8),
              Expanded(child: Text(healthLabel, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: c.ink))),
            ]),
            const SizedBox(height: 6),
            Text('${t('src.lastChecked')}: ${formatDateTimeIst(status?.checkedAt ?? data.fetchedAt)} · $checkHint', style: TextStyle(fontSize: 13, color: c.body)),
            const SizedBox(height: 10),
            fact(t('src.newResults'), formatDateTimeIst(data.lastChangedAt)),
            fact(t('src.fullArchive'), status?.lastFullFetchAt == null ? t('common.unavailable') : formatDateTimeIst(status!.lastFullFetchAt)),
            if (unpublished.isNotEmpty)
              Text(
                t('time.note'),
                style: TextStyle(fontSize: 12, color: c.muted),
              ),
            Footnote(t('src.checkedValue')),
          ]),
        ),
        const SizedBox(height: 12),
        TileGrid(children: [
          StatTile(
            icon: Icons.storage_outlined,
            label: t('src.records'),
            value: formatNumber(counts.total),
            footnote: dates.isEmpty ? null : t('src.recordsHint', {'from': formatDate(dates.first), 'to': formatDate(dates.last)}),
          ),
          StatTile(
            icon: Icons.check_circle_outline,
            label: t('src.used'),
            value: formatNumber(used),
            footnote: counts.total == 0 ? null : t('src.usedShare', {'pct': (used / counts.total * 100).toStringAsFixed(1)}),
            child: counts.total == 0 ? null : Padding(padding: const EdgeInsets.only(top: 6), child: MeterBar(pct: used / counts.total * 100, width: double.infinity)),
          ),
          StatTile(
            icon: Icons.flag_outlined,
            label: t('src.flaggedCount'),
            value: formatNumber(flagged),
            footnote: t('src.flaggedHint', {'cleaned': counts.cleaned, 'invalid': counts.invalid, 'duplicate': counts.duplicate}),
          ),
        ]),
        const SizedBox(height: 12),
        SectionCard(
          title: t('src.source'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            fact(t('src.publisher'), t('src.publisherValue', {'name': data.sourceName})),
            fact(t('src.dataset'), data.sourcePage),
            Text(t('src.url'), style: TextStyle(fontSize: 11.5, color: c.muted)),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                style: TextButton.styleFrom(padding: EdgeInsets.zero, alignment: Alignment.centerLeft),
                onPressed: () => launchUrl(Uri.parse(data.sourceUrl.isEmpty ? AppConfig.sourceUrl : data.sourceUrl), mode: LaunchMode.externalApplication),
                child: Text(data.sourceUrl.isEmpty ? AppConfig.sourceUrl : data.sourceUrl, style: const TextStyle(fontSize: 12.5)),
              ),
            ),
            const SizedBox(height: 4),
            fact(t('src.type'), t('src.typeValue')),
            fact(t('src.coverage'), t('src.coverageValue')),
          ]),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: t('src.how'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 1; i <= 7; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(Icons.check, size: 16, color: c.up),
                  const SizedBox(width: 6),
                  Expanded(child: Text(t('src.how$i'), style: TextStyle(fontSize: 13, color: c.body, height: 1.4))),
                ]),
              ),
          ]),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: t('src.logToday'),
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
          child: todaysLog.isEmpty
              ? Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Text(t('src.logTodayEmpty'), textAlign: TextAlign.center, style: TextStyle(color: c.muted)))
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (final e in todaysLog)
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(child: Text(formatDateTimeIst(e.at), style: TextStyle(fontSize: 12.5, color: c.ink))),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(color: e.success ? c.upSoft : c.downSoft, borderRadius: BorderRadius.circular(3)),
                            child: Text(e.success ? t('log.success') : t('log.failed'), style: TextStyle(fontSize: 10.5, color: e.success ? c.up : c.down)),
                          ),
                        ]),
                        Text(
                          [
                            if (e.sourceRows != null) '${t('col.sourceRows')} ${formatNumber(e.sourceRows!)}',
                            if (e.added != null) '${t('col.added')} ${e.added}',
                            if (e.updated != null) '${t('col.corrected')} ${e.updated}',
                            '${t('col.latestAuction')} ${e.latestAuctionDate == null ? '—' : formatDate(e.latestAuctionDate)}',
                          ].join(' · '),
                          style: TextStyle(fontSize: 11.5, color: c.muted),
                        ),
                        if ((e.error ?? e.reason) != null) Text(e.error ?? e.reason!, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: c.body)),
                      ]),
                    ),
                ]),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: t('src.flagged'),
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              value: _showCleaned,
              onChanged: (v) => setState(() => _showCleaned = v),
              title: Text(t('src.includeCleaned', {'n': counts.cleaned}), style: TextStyle(fontSize: 13, color: c.body)),
            ),
            if (flaggedRows.isEmpty)
              Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Text(t('src.flaggedEmpty'), textAlign: TextAlign.center, style: TextStyle(color: c.muted)))
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 420),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: flaggedRows.length,
                  itemBuilder: (context, i) {
                    final r = flaggedRows[i];
                    return Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Text('#${r.id} · ${formatDate(r.date)}', style: TextStyle(fontSize: 12, color: c.muted)),
                          const Spacer(),
                          StatusPill(r.status),
                        ]),
                        Text(r.auctioneer, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: c.ink)),
                        Text('${t('col.avg')} ${formatPrice(r.avg)}', style: TextStyle(fontSize: 12, color: c.body)),
                        if (r.issues.isNotEmpty) Text(r.issues.join('; '), style: TextStyle(fontSize: 11.5, color: c.muted)),
                      ]),
                    );
                  },
                ),
              ),
            const SizedBox(height: 6),
            Footnote(t('src.issuesNote')),
          ]),
        ),
        const SizedBox(height: 12),
        Footnote(t('src.usage')),
      ],
    );
  }
}
