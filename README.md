# Una Performance

A frame-time benchmark of [Una](https://github.com/serverpod/una) against a
standard Flutter Material app. One app builds the same screen three ways and
plays the same scripts in each:

| Mode | What it is |
| --- | --- |
| **Material** | `MaterialApp`, Material 3: `Scaffold`, `SliverAppBar.large`, `Card`, `ActionChip`, `TextButton`, `NavigationBar`, `AlertDialog`, `showModalBottomSheet`, `MenuAnchor`, `Tooltip`. |
| **Una** | `UnaApp` on the default look with Liquid Glass off (`LiquidGlassMode.never`): una's frosted bars, popovers and sheets. |
| **Una Liquid Glass** | The same app with Liquid Glass on (`LiquidGlassMode.always`). On iOS this is the premium shader tier; in a browser, the package's standard tier. |

## Scenarios

- **Scrolling feed**: 300 posts (avatar, text, a 4:3 photo, chips and
  action buttons) in a lazy `SliverList` under a pinned large app bar and a
  bottom bar. The script scrolls at 2000 pt/s for 6 s, flings, scrolls back
  and flings again: about 11 s, the same distances and curves in every mode.
- **Overlays**: over the feed (scrolled so photos are under the bars), opens
  and closes a dialog, a bottom sheet, the app bar's menu and a tooltip,
  twice.

Every photo is decoded at the same size in every mode and precached before
a scenario starts, so the libraries are compared, not the image cache. Text
uses the platform font everywhere.

## What is measured

The engine's `FrameTiming` for every frame the script causes:

- **Build**: UI-thread time (build, layout, paint).
- **Raster**: raster-thread time (on the web, until commands reach the GPU).
- **Missed**: frames whose build or raster took longer than one refresh
  interval (8.3 ms at 120 Hz): Flutter's own definition of jank.
- **FPS** (scroll only): frames over the frames' own time span.

With several rounds, the modes run in alternating order and the frames of
all rounds are pooled.

## Running it

Numbers only mean something in a **profile or release build on a real
device**. A debug build (and the iOS Simulator only runs debug builds) shows
that the scripts work, not how fast anything is.

```bash
flutter run --profile -d <iPhone>
```

Tap **Run benchmark**, or start it right away:

```bash
flutter run --profile -d <iPhone> --dart-define=AUTORUN=true
```

The results show in the app (**Copy JSON** copies them) and are printed to
the log as one `UNA_PERF_RESULT {…}` line. In a browser, `?autorun=1` starts
a run on load.

iOS runs at 120 Hz on a ProMotion iPhone because `Info.plist` sets
`CADisableMinimumFrameDurationOnPhone`.

`una` comes from git (`main`). To run against a local checkout beside this
one, add a `pubspec_overrides.yaml` (gitignored):

```yaml
dependency_overrides:
  una:
    path: ../una
```

then run `flutter pub get`.

## The web build

<https://performance.unakit.dev/> is the web build, deployed to GitHub Pages
by `.github/workflows/deploy-pages.yaml` on every push to `main`. The custom
domain is set in the repository's Pages settings.

Photographs: see `assets/images/README.md`.
