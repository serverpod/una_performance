import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:una/una.dart';

import '../bench/device.dart';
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
                'The same feed, built five ways: with Flutter’s Material '
                'widgets, with Una and its frosted glass, with Una on Liquid '
                'Glass, with the blur behind overlays put back, and with no '
                'glass at all. Each scenario plays the same script in every '
                'mode while the engine’s frame timings are recorded; in a '
                'browser each run starts on a fresh page.',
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

/// The device probe in a line: what one screen's blur cost the GPU, and
/// what the browser says the device is.
String _probeLine(DeviceProbe device) {
  final gpu = device.signals['gpuRenderer'];
  final cores = device.signals['hardwareConcurrency'];
  return [
    'One screen blurred at sigma ${DeviceProbe.sigma.round()}: '
        '${device.blurCostMs.toStringAsFixed(1)} ms of GPU time '
        '(${device.blurMs.toStringAsFixed(1)} ms with the blur, '
        '${device.plainMs.toStringAsFixed(1)} without)',
    if (gpu is String) gpu,
    if (cores is num) '${cores.round()} cores',
  ].join(' · ');
}

class _Results extends StatelessWidget {
  const _Results(this.runner);

  final BenchRunner runner;

  @override
  Widget build(BuildContext context) {
    final theme = UnaTheme.of(context);
    final json = runner.toJson();
    final results = runner.results;
    final refresh = runner.refresh;
    final reported = refresh?.reportedHz;
    return UnaColumn(
      gap: GapSize.md,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Results', style: theme.textTheme.h4),
        Text(
          '${json['platform']} · ${json['buildMode']} · '
          '${refresh == null ? '?' : refresh.hz.toStringAsFixed(0)} Hz measured'
          '${reported == null ? '' : ' (${reported.round()} reported)'} · '
          '${json['screen']} · budget '
          '${results.first.budgetMs.toStringAsFixed(1)} ms per frame',
          style: theme.textTheme.muted,
        ),
        if (runner.device case final device?)
          Text(_probeLine(device), style: theme.textTheme.muted),
        for (final scenario in Scenario.values)
          if (results.any((r) => r.scenario == scenario)) ...[
            _ScenarioCard(
              scenario: scenario,
              results: [
                for (final r in results)
                  if (r.scenario == scenario) r,
              ],
            ),
            if (results.any(
              (r) => r.scenario == scenario && r.steps.isNotEmpty,
            ))
              _StepsCard(
                results: [
                  for (final r in results)
                    if (r.scenario == scenario) r,
                ],
              ),
          ],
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

/// Text styles shared by the result tables.
class _TableStyles {
  _TableStyles(UnaThemeData theme)
    : head = theme.textTheme.caption.copyWith(fontWeight: FontWeight.w600),
      cell = theme.textTheme.small.copyWith(
        color: theme.colorScheme.foreground,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      note = theme.textTheme.caption.copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      bad = theme.colorScheme.destructive;

  final TextStyle head;
  final TextStyle cell;
  final TextStyle note;
  final Color bad;
}

Widget _pad(Widget child) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 6),
  child: child,
);

TableRow _modeHeader(List<RunResult> results, _TableStyles styles) => TableRow(
  children: [
    const SizedBox.shrink(),
    for (final r in results)
      _pad(
        Text(r.mode.shortLabel, textAlign: TextAlign.end, style: styles.head),
      ),
  ],
);

class _ScenarioCard extends StatelessWidget {
  const _ScenarioCard({required this.scenario, required this.results});

  final Scenario scenario;
  final List<RunResult> results;

  @override
  Widget build(BuildContext context) {
    final styles = _TableStyles(UnaTheme.of(context));
    final baseline = results
        .where((r) => r.mode == SubjectMode.material)
        .firstOrNull;

    String ms(double v) => v.toStringAsFixed(1);
    String pct(double v) => '${v.toStringAsFixed(1)}%';

    // One row per metric, one column per mode: three narrow columns fit a
    // phone. Lower is better in every row but FPS. The third field, when
    // there is one, is compared with Material; the fourth marks a bad cell.
    final rows =
        <
          (
            String,
            String Function(RunResult),
            double Function(RunResult)?,
            bool Function(RunResult)?,
          )
        >[
          ('FPS', (r) => r.cadence.fps.toStringAsFixed(0), null, null),
          (
            'Dropped',
            (r) => pct(r.cadence.droppedPercent),
            null,
            (r) => r.cadence.droppedPercent > 5,
          ),
          (
            'Missed (CPU)',
            (r) => pct(r.missedPercent),
            null,
            (r) => r.missedPercent > 5,
          ),
          ('Build p50', (r) => ms(r.build.p50), (r) => r.build.p50, null),
          ('Build p90', (r) => ms(r.build.p90), (r) => r.build.p90, null),
          ('Raster p50', (r) => ms(r.raster.p50), (r) => r.raster.p50, null),
          ('Raster p90', (r) => ms(r.raster.p90), (r) => r.raster.p90, null),
          ('Worst frame', (r) => ms(r.worst), (r) => r.worst, null),
        ];

    return UnaCard(
      title: Text(scenario.label),
      description: Text(
        'FPS and dropped frames count what reached the screen while '
        'something moved, GPU included. Build (UI thread), raster and missed '
        'frames are the engine’s CPU times; on the web, raster ends when the '
        'commands reach the GPU. Milliseconds; a frame has '
        '${results.first.budgetMs.toStringAsFixed(1)} ms. Percentages '
        'compare with Material.',
      ),
      child: Table(
        columnWidths: const {0: FlexColumnWidth(1.4)},
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: [
          _modeHeader(results, styles),
          for (final (name, format, value, isBad) in rows)
            TableRow(
              children: [
                _pad(Text(name, style: styles.head)),
                for (final r in results)
                  _pad(
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          format(r),
                          style: isBad != null && isBad(r)
                              ? styles.cell.copyWith(color: styles.bad)
                              : styles.cell,
                        ),
                        if (value != null &&
                            baseline != null &&
                            r.mode != SubjectMode.material)
                          Text(
                            _delta(value(r), value(baseline)),
                            style: styles.note,
                          ),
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

/// The overlays one by one: the worst frame the first time each was shown
/// and the second, and the frames dropped across both.
class _StepsCard extends StatelessWidget {
  const _StepsCard({required this.results});

  final List<RunResult> results;

  @override
  Widget build(BuildContext context) {
    final styles = _TableStyles(UnaTheme.of(context));
    final kinds = <String>{
      for (final r in results)
        for (final s in r.steps) s.kind,
    }.toList();

    return UnaCard(
      title: const Text('Each overlay'),
      description: const Text(
        'Worst frame in milliseconds, the first time it opened / the '
        'second; under it, frames dropped across both. A cost paid only '
        'the first time (a shader compiled, an image decoded) shows on the '
        'left.',
      ),
      child: Table(
        columnWidths: const {0: FlexColumnWidth(1.1)},
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: [
          _modeHeader(results, styles),
          for (final kind in kinds)
            TableRow(
              children: [
                _pad(Text(kind, style: styles.head)),
                for (final r in results) _cell(r, kind, styles),
              ],
            ),
        ],
      ),
    );
  }

  Widget _cell(RunResult r, String kind, _TableStyles styles) {
    final steps = r.steps.where((s) => s.kind == kind).toList();
    final first = steps.where((s) => s.time == 1).firstOrNull;
    final later = steps.where((s) => s.time > 1).toList();
    final laterWorst = later.isEmpty
        ? null
        : later.map((s) => s.worst).reduce(math.max);
    final dropped = steps.fold(0, (sum, s) => sum + s.cadence.dropped);
    String ms(double? v) => v == null ? '–' : v.toStringAsFixed(0);
    final budget = r.budgetMs;
    TextStyle styleFor(double? v) => v != null && v > budget
        ? styles.cell.copyWith(color: styles.bad)
        : styles.cell;
    return _pad(
      Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: ms(first?.worst),
                  style: styleFor(first?.worst),
                ),
                TextSpan(text: ' / ', style: styles.cell),
                TextSpan(text: ms(laterWorst), style: styleFor(laterWorst)),
              ],
            ),
            textAlign: TextAlign.end,
          ),
          Text('$dropped dropped', style: styles.note),
        ],
      ),
    );
  }
}
