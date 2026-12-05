import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:una/una.dart';

import '../bench/runner.dart';
import '../bench/stats.dart';
import '../bench/subject.dart';

final _theme = UnaThemeData(
  liquidGlass: const LiquidGlassTheme(mode: LiquidGlassMode.never),
);

/// The screen between runs: what to run, and the last results.
class ControlApp extends StatelessWidget {
  const ControlApp({super.key});

  @override
  Widget build(BuildContext context) {
    return UnaApp(
      title: 'Una Performance',
      theme: _theme,
      darkTheme: _theme,
      themeMode: UnaThemeMode.light,
      home: const _ControlScreen(),
    );
  }
}

class _ControlScreen extends StatelessWidget {
  const _ControlScreen();

  @override
  Widget build(BuildContext context) {
    final runner = BenchRunner.instance;
    final theme = UnaTheme.of(context);
    return UnaScaffold(
      appBar: const UnaAppBar(title: Text('Una vs Material')),
      body: ListenableBuilder(
        listenable: runner,
        builder: (context, _) => UnaPageContainer(
          scrollable: true,
          maxWidth: 760,
          child: UnaColumn(
            gap: GapSize.lg,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'The same feed, built three ways: with Flutter’s Material '
                'widgets, with Una and its frosted glass, and with Una on '
                'Liquid Glass. Each scenario plays the same script in every '
                'mode while the engine’s frame timings are recorded.',
                style: theme.textTheme.muted,
              ),
              if (!kReleaseMode && !kProfileMode)
                const UnaAlert.destructive(
                  icon: PhosphorIcon(PhosphorIconsRegular.warning),
                  title: Text('Debug build'),
                  description: Text(
                    'Frame times in a debug build say nothing about '
                    'performance. Run with --profile or --release on a '
                    'device for real numbers.',
                  ),
                ),
              UnaListSection(
                header: const Text('Modes'),
                children: [
                  for (final mode in SubjectMode.values)
                    UnaSwitchListTile(
                      title: Text(mode.label),
                      subtitle: Text(mode.description),
                      value: runner.modes.contains(mode),
                      onChanged: runner.running
                          ? null
                          : (_) => runner.toggleMode(mode),
                    ),
                ],
              ),
              UnaListSection(
                header: const Text('Scenarios'),
                children: [
                  for (final scenario in Scenario.values)
                    UnaSwitchListTile(
                      title: Text(scenario.label),
                      subtitle: Text(scenario.description),
                      value: runner.scenarios.contains(scenario),
                      onChanged: runner.running
                          ? null
                          : (_) => runner.toggleScenario(scenario),
                    ),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Rounds per mode',
                      style: theme.textTheme.small.copyWith(
                        color: theme.colorScheme.foreground,
                      ),
                    ),
                  ),
                  UnaSegmentedControl<int>(
                    value: runner.rounds,
                    onChanged: runner.running ? null : runner.setRounds,
                    segments: const [
                      UnaSegment(value: 1, label: Text('1')),
                      UnaSegment(value: 3, label: Text('3')),
                      UnaSegment(value: 5, label: Text('5')),
                    ],
                  ),
                ],
              ),
              UnaButton(
                onPressed:
                    runner.running ||
                        runner.modes.isEmpty ||
                        runner.scenarios.isEmpty
                    ? null
                    : runner.run,
                leading: const PhosphorIcon(PhosphorIconsFill.play),
                child: const Text('Run benchmark'),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (final mode in SubjectMode.values)
                    UnaButton.outline(
                      size: UnaButtonSize.sm,
                      onPressed: runner.running
                          ? null
                          : () => runner.preview(mode),
                      child: Text('Try ${mode.label}'),
                    ),
                ],
              ),
              if (runner.results.isNotEmpty) _Results(runner),
            ],
          ),
        ),
      ),
    );
  }
}

class _Results extends StatelessWidget {
  const _Results(this.runner);

  final BenchRunner runner;

  @override
  Widget build(BuildContext context) {
    final theme = UnaTheme.of(context);
    final json = runner.toJson();
    final results = runner.results;
    return UnaColumn(
      gap: GapSize.md,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Results', style: theme.textTheme.h4),
        Text(
          '${json['platform']} · ${json['buildMode']} · '
          '${(json['refreshRate'] as double?)?.round() ?? '?'} Hz · '
          '${json['screen']} · budget '
          '${results.first.budgetMs.toStringAsFixed(1)} ms per frame',
          style: theme.textTheme.muted,
        ),
        for (final scenario in Scenario.values)
          if (results.any((r) => r.scenario == scenario))
            _ScenarioCard(
              scenario: scenario,
              results: [
                for (final r in results)
                  if (r.scenario == scenario) r,
              ],
            ),
        UnaButton.outline(
          onPressed: () {
            Clipboard.setData(
              ClipboardData(
                text: const JsonEncoder.withIndent('  ').convert(json),
              ),
            );
            UnaToaster.of(context).show(
              const UnaToast(title: Text('Results copied as JSON')),
            );
          },
          leading: const PhosphorIcon(PhosphorIconsRegular.copy),
          child: const Text('Copy JSON'),
        ),
      ],
    );
  }
}

class _ScenarioCard extends StatelessWidget {
  const _ScenarioCard({required this.scenario, required this.results});

  final Scenario scenario;
  final List<RunResult> results;

  @override
  Widget build(BuildContext context) {
    final theme = UnaTheme.of(context);
    final scheme = theme.colorScheme;
    final head = theme.textTheme.caption.copyWith(fontWeight: FontWeight.w600);
    final cell = theme.textTheme.small.copyWith(
      color: scheme.foreground,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final delta = theme.textTheme.caption.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final baseline = results
        .where((r) => r.mode == SubjectMode.material)
        .firstOrNull;

    String ms(double v) => v.toStringAsFixed(1);

    // One row per metric, one column per mode: three narrow columns fit a
    // phone. Lower is better in every row but FPS.
    final rows =
        <(String, String Function(RunResult), double Function(RunResult)?)>[
          if (scenario == Scenario.scroll)
            ('FPS', (r) => r.fps.toStringAsFixed(0), null),
          (
            'Missed frames',
            (r) => '${r.missedPercent.toStringAsFixed(1)}%',
            null,
          ),
          ('Build p50', (r) => ms(r.build.p50), (r) => r.build.p50),
          ('Build p90', (r) => ms(r.build.p90), (r) => r.build.p90),
          ('Raster p50', (r) => ms(r.raster.p50), (r) => r.raster.p50),
          ('Raster p90', (r) => ms(r.raster.p90), (r) => r.raster.p90),
          ('Worst frame', (r) => ms(r.worst), (r) => r.worst),
        ];

    Widget pad(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: child,
    );

    return UnaCard(
      title: Text(scenario.label),
      description: Text(
        'Milliseconds per frame on the UI thread (build) and the raster '
        'thread. A missed frame took longer than one refresh '
        '(${results.first.budgetMs.toStringAsFixed(1)} ms) for either. '
        'Percentages compare with Material.',
      ),
      child: Table(
        columnWidths: const {0: FlexColumnWidth(1.4)},
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: [
          TableRow(
            children: [
              const SizedBox.shrink(),
              for (final r in results)
                pad(
                  Text(
                    r.mode.shortLabel,
                    textAlign: TextAlign.end,
                    style: head,
                  ),
                ),
            ],
          ),
          for (final (name, format, value) in rows)
            TableRow(
              children: [
                pad(Text(name, style: head)),
                for (final r in results)
                  pad(
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          format(r),
                          style: name == 'Missed frames' && r.missedPercent > 5
                              ? cell.copyWith(color: scheme.destructive)
                              : cell,
                        ),
                        if (value != null &&
                            baseline != null &&
                            r.mode != SubjectMode.material)
                          Text(_delta(value(r), value(baseline)), style: delta),
                      ],
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  static String _delta(double value, double baseline) {
    final d = relative(value, baseline);
    return '${d >= 0 ? '+' : ''}${d.toStringAsFixed(0)}%';
  }
}
