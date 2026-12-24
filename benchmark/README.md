# interactive_chart_benchmark

Frame-time benchmarks for the `interactive_chart` package, kept in their own
project so the package and the widgetbook stay free of benchmark dependencies.

## Run

Always in **profile mode**; debug-mode numbers are meaningless. Prefer a real
mobile device over the desktop.

```
cd benchmark
flutter drive --profile \
  --driver=test_driver/perf_driver.dart \
  --target=integration_test/perf_test.dart \
  -d <device>          # macos, or a device id from `flutter devices`
```

Results are written to `build/perf/`: `summary.json` plus a
`<scenario>.timeline_summary.json` and raw `<scenario>.timeline.json` per
scenario (open the latter in DevTools or `ui.perfetto.dev`).

Add `--dart-define=PERF_ONLY=append_100000,zoomed_out_50000` to run only some
of the scenarios below.

## Scenarios

| Key                 | Test case          | What it does                                   |
| ------------------- | ------------------ | ---------------------------------------------- |
| `pan_1000`          | TC-PERF-01/02      | Back-and-forth drags, 1k bars                  |
| `pan_50000`         | TC-PERF-01/02      | The same, 50k bars; should match `pan_1000`    |
| `pinch_50000`       | -                  | Pinch out, then in                             |
| `zoomed_out_50000`  | TC-PERF-03         | Pan at 0.05 px per slot                        |
| `hover_50000`       | TC-PERF-04         | 120 mouse moves across the chart               |
| `live_10000`        | TC-PERF-05         | A tick every 100 ms for 4 s, a new bar every 10 |
| `append_100000`     | -                  | A new one-second bar every frame, 100k bars    |
| `crypto_100000`     | -                  | 100k one-second bars, ~20 live updates a second, while panning, hovering, pinching and flinging |
| `crypto_100000_wide`| -                  | The same, zoomed far out (0.5 px per slot)     |

Every chart has a value axis, a time axis, a grid, a volume histogram,
candles, three lines and a crosshair. Each scenario runs once untimed first, to warm caches.

## Reading the numbers

Look at `90th_percentile_*` and `99th_percentile_frame_build_time_millis`,
`*_frame_rasterizer_time_millis` and `missed_frame_*_count` in the summary.
The target is at most 8 ms per frame for build, layout and paint. Run each
scenario several times and compare medians; single runs are noisy.

## Browser (wasm)

`traceAction` needs the VM service, which a browser does not have, so on the
web the test collects `FrameTiming` samples itself and the driver writes the
same keys to `summary.json`. It needs a chromedriver that matches your Chrome:

```
chromedriver --port=4444 &
PERF_OUT=build/perf_wasm flutter drive --profile --wasm \
  --driver=test_driver/perf_driver.dart \
  --target=integration_test/perf_test.dart \
  -d web-server --browser-name=chrome        # add --headless for no window
```

Drop `--wasm` for the JavaScript build. `PERF_OUT` keeps the web results apart
from the macOS ones in `build/perf`. Headless Chrome may rasterize in
software, so compare raster times only between runs made the same way.
