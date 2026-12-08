import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:whisper_ggml/whisper_ggml.dart';

import '../../../core/app_info.dart';
import '../../../core/open_link.dart';
import '../../../core/theme/app_theme.dart';
import '../../backup/backup_actions.dart';
import '../../storage/ui/storage_page.dart';
import '../../summarization/summarizer.dart';
import '../../transcription/benchmarks_page.dart';
import '../../transcription/transcription_controller.dart';
import '../settings_providers.dart';

/// True when text is scaled enough (1.5x or more) that side-by-side segments
/// no longer fit; the design swaps them for a vertical radio list.
bool _largeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(14) >= 21;

String _languageLabel(SpikeLanguage l) => switch (l) {
  SpikeLanguage.auto => 'Auto',
  SpikeLanguage.english => 'English',
};

String _themeLabel(ThemeMode m) => switch (m) {
  ThemeMode.system => 'System',
  ThemeMode.light => 'Light',
  ThemeMode.dark => 'Dark',
};

String _summaryLabel(SummaryModel m) => switch (m) {
  SummaryModel.qwen05 => 'Quick (0.5B, ${m.megabytes} MB)',
  SummaryModel.qwen15 => 'Better (1.5B, ${m.megabytes} MB)',
};

String _summaryShortLabel(SummaryModel m) => switch (m) {
  SummaryModel.qwen05 => 'Quick',
  SummaryModel.qwen15 => 'Better',
};

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(settingsProvider);
    final settings = ref.read(settingsProvider.notifier);
    final theme = Theme.of(context);
    final divider = Divider(height: 1, color: theme.colorScheme.outlineVariant);

    void push(Widget page) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => page));

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSpace.maxReadingWidth),
          child: ListView(
            padding: const EdgeInsets.only(bottom: AppSpace.lg),
            children: [
              const _Heading('Appearance'),
              _Choice<ThemeMode>(
                key: const Key('setting-appearance'),
                values: ThemeMode.values,
                selected: prefs.themeMode,
                label: _themeLabel,
                shortLabel: _themeLabel,
                onChanged: settings.setThemeMode,
              ),
              divider,
              const _Heading('Summaries'),
              ListTile(
                title: const Text('Summary quality'),
                subtitle: Text(_summaryLabel(prefs.summaryModel)),
              ),
              _Choice<SummaryModel>(
                key: const Key('setting-summary-model'),
                values: SummaryModel.values,
                selected: prefs.summaryModel,
                label: _summaryLabel,
                shortLabel: _summaryShortLabel,
                onChanged: settings.setSummaryModel,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.pageGutter,
                  AppSpace.xs,
                  AppSpace.pageGutter,
                  AppSpace.sm,
                ),
                child: Text(
                  'Used for new summaries. Notes you already summarized keep '
                  'their text.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              divider,
              const _Heading('Language'),
              ListTile(
                key: const Key('setting-language'),
                title: const Text('Transcription language'),
                subtitle: Text(_languageLabel(prefs.language)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _pickLanguage(context, ref),
              ),
              ListTile(
                key: const Key('setting-whisper-model'),
                title: const Text('Speech model'),
                subtitle: Text(prefs.whisperModel.modelName),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _pickWhisperModel(context, ref),
              ),
              divider,
              const _Heading('Storage'),
              ListTile(
                key: const Key('setting-storage'),
                title: const Text('Storage and models'),
                subtitle: const Text('See what is stored and free up space'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => push(const StoragePage()),
              ),
              divider,
              const _Heading('Backup'),
              ListTile(
                title: const Text('Save backup to file'),
                subtitle: const Text(
                  'Encrypted with a passphrase only you know',
                ),
                onTap: () =>
                    exportBackup(context, ref, BackupDestination.saveToFile),
              ),
              ListTile(
                title: const Text('Share backup'),
                subtitle: const Text(
                  'Encrypted with a passphrase only you know',
                ),
                onTap: () =>
                    exportBackup(context, ref, BackupDestination.share),
              ),
              ListTile(
                title: const Text('Import backup'),
                onTap: () => importBackup(context, ref),
              ),
              divider,
              const _Heading('Benchmarks'),
              ListTile(
                key: const Key('setting-benchmarks'),
                title: const Text('Transcription benchmarks'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => push(const BenchmarksPage()),
              ),
              divider,
              const _Heading('About'),
              const ListTile(
                title: Text('Version'),
                subtitle: Text(kAppVersion),
              ),
              const ListTile(
                title: Text(
                  'Everything stays on this device. Nothing is collected.',
                ),
              ),
              if (kPrivacyPolicyUrl.isNotEmpty)
                ListTile(
                  key: const Key('setting-privacy-policy'),
                  title: const Text('Privacy policy'),
                  subtitle: const Text(kPrivacyPolicyUrl),
                  trailing: const Icon(Icons.open_in_new),
                  onTap: () => _openPolicy(context),
                ),
              ListTile(
                title: const Text('Open source licenses'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: 'Voice Notes',
                  applicationVersion: kAppVersion,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickLanguage(BuildContext context, WidgetRef ref) {
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => Consumer(
        builder: (ctx, ref, _) {
          final current = ref.watch(settingsProvider).language;
          return SafeArea(
            child: SingleChildScrollView(
              child: RadioGroup<SpikeLanguage>(
                groupValue: current,
                onChanged: (v) {
                  if (v == null) return;
                  ref.read(settingsProvider.notifier).setLanguage(v);
                  Navigator.pop(ctx);
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final l in SpikeLanguage.values)
                      RadioListTile<SpikeLanguage>(
                        key: Key('language-${l.name}'),
                        value: l,
                        title: Text(_languageLabel(l)),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// Opens the policy in the browser; if nothing can, copies the address so the
  /// user can paste it somewhere.
  Future<void> _openPolicy(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    if (await openLink(kPrivacyPolicyUrl)) return;
    await Clipboard.setData(const ClipboardData(text: kPrivacyPolicyUrl));
    messenger.showSnackBar(
      const SnackBar(
        content: Text("Couldn't open a browser. The address was copied."),
      ),
    );
  }

  Future<void> _pickWhisperModel(BuildContext context, WidgetRef ref) {
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => Consumer(
        builder: (ctx, ref, _) {
          final current = ref.watch(settingsProvider).whisperModel;
          return SafeArea(
            child: SingleChildScrollView(
              child: RadioGroup<WhisperModel>(
                groupValue: current,
                onChanged: (v) {
                  if (v == null) return;
                  ref.read(settingsProvider.notifier).setWhisperModel(v);
                  Navigator.pop(ctx);
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final m in spikeModels)
                      RadioListTile<WhisperModel>(
                        key: Key('whisper-${m.modelName}'),
                        value: m,
                        title: Text(m.modelName),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.md,
          AppSpace.lg,
          AppSpace.md,
          AppSpace.xs,
        ),
        child: Text(
          text,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
      ),
    );
  }
}

/// A single choice among [values]: segments normally, a vertical radio list at
/// large text sizes.
class _Choice<T extends Enum> extends StatelessWidget {
  const _Choice({
    required this.values,
    required this.selected,
    required this.label,
    required this.shortLabel,
    required this.onChanged,
    super.key,
  });

  final List<T> values;
  final T selected;
  final String Function(T) label;
  final String Function(T) shortLabel;
  final void Function(T) onChanged;

  @override
  Widget build(BuildContext context) {
    if (_largeText(context)) {
      return RadioGroup<T>(
        groupValue: selected,
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
        child: Column(
          children: [
            for (final v in values)
              RadioListTile<T>(value: v, title: Text(label(v))),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.pageGutter),
      child: SizedBox(
        width: double.infinity,
        child: SegmentedButton<T>(
          showSelectedIcon: false,
          style: const ButtonStyle(
            minimumSize: WidgetStatePropertyAll(Size(0, AppSpace.minTarget)),
          ),
          segments: [
            for (final v in values)
              ButtonSegment<T>(value: v, label: Text(shortLabel(v))),
          ],
          selected: {selected},
          onSelectionChanged: (s) => onChanged(s.single),
        ),
      ),
    );
  }
}
