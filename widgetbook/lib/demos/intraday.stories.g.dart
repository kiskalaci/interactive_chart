// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format width=80

// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_import, prefer_relative_imports, directives_ordering, unused_element, strict_raw_type

part of 'intraday.stories.dart';

// **************************************************************************
// StoryGenerator
// **************************************************************************

typedef _Component = Component<IntradayDemo, StoryArgs<IntradayDemo>>;
typedef _Scenario = IntradayDemoScenario;
typedef _Defaults = IntradayDemoDefaults;
typedef _Story = IntradayDemoStory;
typedef _Args = IntradayDemoArgs;
final IntradayDemoComponent = Component<IntradayDemo, StoryArgs<IntradayDemo>>(
  name: component.name ?? 'IntradayDemo',
  path: component.path ?? 'demos',
  docsBuilder: component.docsBuilder,
  docComment: r'''One trading day in 5-minute candles, with a live subscription.

The whole session, 09:30 to 16:00, always fills the width: the chart
neither scrolls nor zooms, and candles arrive from left to right. The feed
runs on a simulated clock, one tick per second, so a new candle does not
take five real minutes. At the close the next session starts over.''',
  stories: [$Default..$generatedName = 'Default'],
);
typedef IntradayDemoScenario = Scenario<IntradayDemo, IntradayDemoArgs>;
typedef IntradayDemoDefaults = Defaults<IntradayDemo, IntradayDemoArgs>;

class IntradayDemoStory extends Story<IntradayDemo, IntradayDemoArgs> {
  IntradayDemoStory({
    super.name,
    super.designLink,
    super.setup,
    super.modes,
    IntradayDemoArgs? args,
    StoryWidgetBuilder<IntradayDemo, IntradayDemoArgs>? builder,
    super.scenarios,
    super.excludeFromTests,
  }) : super(
         args: args ?? IntradayDemoArgs(),
         builder:
             builder ??
             (context, args) => IntradayDemo(
               key: args.key,
               secondsPerTick: args.secondsPerTick,
               series: args.series,
               showVolume: args.showVolume,
             ),
       );
}

class IntradayDemoArgs extends StoryArgs<IntradayDemo> {
  IntradayDemoArgs({
    Arg<Key?>? key,
    Arg<int>? secondsPerTick,
    Arg<IntradaySeries>? series,
    Arg<bool>? showVolume,
  }) : this.keyArg = $initArg('key', key, null),
       this.secondsPerTickArg = $initArg(
         'secondsPerTick',
         secondsPerTick,
         IntArg(0),
       )!,
       this.seriesArg = $initArg(
         'series',
         series,
         EnumArg<IntradaySeries>(
           IntradaySeries.candles,
           values: IntradaySeries.values,
         ),
       )!,
       this.showVolumeArg = $initArg('showVolume', showVolume, BoolArg(false))!;

  IntradayDemoArgs.fixed({
    Key? key,
    int secondsPerTick = 0,
    IntradaySeries series = IntradaySeries.candles,
    bool showVolume = false,
  }) : this.keyArg = $initArg('key', key == null ? null : Arg.fixed(key), null),
       this.secondsPerTickArg = $initArg(
         'secondsPerTick',
         Arg.fixed(secondsPerTick),
         null,
       )!,
       this.seriesArg = $initArg('series', Arg.fixed(series), null)!,
       this.showVolumeArg = $initArg(
         'showVolume',
         Arg.fixed(showVolume),
         null,
       )!;

  final Arg<Key?>? keyArg;

  final Arg<int> secondsPerTickArg;

  final Arg<IntradaySeries> seriesArg;

  final Arg<bool> showVolumeArg;

  Key? get key => keyArg?.value;

  int get secondsPerTick => secondsPerTickArg.value;

  IntradaySeries get series => seriesArg.value;

  bool get showVolume => showVolumeArg.value;

  @override
  List<Arg?> get list => [keyArg, secondsPerTickArg, seriesArg, showVolumeArg];
}
