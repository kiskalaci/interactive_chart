// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format width=80

// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_import, prefer_relative_imports, directives_ordering, unused_element, strict_raw_type

part of 'stress.stories.dart';

// **************************************************************************
// StoryGenerator
// **************************************************************************

typedef _Component = Component<StressDemo, StoryArgs<StressDemo>>;
typedef _Scenario = StressDemoScenario;
typedef _Defaults = StressDemoDefaults;
typedef _Story = StressDemoStory;
typedef _Args = StressDemoArgs;
final StressDemoComponent = Component<StressDemo, StoryArgs<StressDemo>>(
  name: component.name ?? 'StressDemo',
  path: component.path ?? 'demos',
  docsBuilder: component.docsBuilder,
  docComment:
      r'''Everything at once, with the frame times on screen: up to a million
one-second candles, volume, a rainbow of moving averages, a feed that
changes the data on every frame, and an autopilot that keeps zooming in
and out. Touching or scrolling the chart takes over from the autopilot.

Only a profile or release build shows what the chart can do.''',
  stories: [$Default..$generatedName = 'Default'],
);
typedef StressDemoScenario = Scenario<StressDemo, StressDemoArgs>;
typedef StressDemoDefaults = Defaults<StressDemo, StressDemoArgs>;

class StressDemoStory extends Story<StressDemo, StressDemoArgs> {
  StressDemoStory({
    super.name,
    super.designLink,
    super.setup,
    super.modes,
    StressDemoArgs? args,
    StoryWidgetBuilder<StressDemo, StressDemoArgs>? builder,
    super.scenarios,
    super.excludeFromTests,
  }) : super(
         args: args ?? StressDemoArgs(),
         builder:
             builder ??
             (context, args) => StressDemo(
               key: args.key,
               candleCount: args.candleCount,
               averages: args.averages,
               ticksPerSecond: args.ticksPerSecond,
               barsPerSecond: args.barsPerSecond,
             ),
       );
}

class StressDemoArgs extends StoryArgs<StressDemo> {
  StressDemoArgs({
    Arg<Key?>? key,
    Arg<int>? candleCount,
    Arg<int>? averages,
    Arg<int>? ticksPerSecond,
    Arg<int>? barsPerSecond,
  }) : this.keyArg = $initArg('key', key, null),
       this.candleCountArg = $initArg('candleCount', candleCount, IntArg(0))!,
       this.averagesArg = $initArg('averages', averages, IntArg(0))!,
       this.ticksPerSecondArg = $initArg(
         'ticksPerSecond',
         ticksPerSecond,
         IntArg(0),
       )!,
       this.barsPerSecondArg = $initArg(
         'barsPerSecond',
         barsPerSecond,
         IntArg(0),
       )!;

  StressDemoArgs.fixed({
    Key? key,
    int candleCount = 0,
    int averages = 0,
    int ticksPerSecond = 0,
    int barsPerSecond = 0,
  }) : this.keyArg = $initArg('key', key == null ? null : Arg.fixed(key), null),
       this.candleCountArg = $initArg(
         'candleCount',
         Arg.fixed(candleCount),
         null,
       )!,
       this.averagesArg = $initArg('averages', Arg.fixed(averages), null)!,
       this.ticksPerSecondArg = $initArg(
         'ticksPerSecond',
         Arg.fixed(ticksPerSecond),
         null,
       )!,
       this.barsPerSecondArg = $initArg(
         'barsPerSecond',
         Arg.fixed(barsPerSecond),
         null,
       )!;

  final Arg<Key?>? keyArg;

  final Arg<int> candleCountArg;

  final Arg<int> averagesArg;

  final Arg<int> ticksPerSecondArg;

  final Arg<int> barsPerSecondArg;

  Key? get key => keyArg?.value;

  int get candleCount => candleCountArg.value;

  int get averages => averagesArg.value;

  int get ticksPerSecond => ticksPerSecondArg.value;

  int get barsPerSecond => barsPerSecondArg.value;

  @override
  List<Arg?> get list => [
    keyArg,
    candleCountArg,
    averagesArg,
    ticksPerSecondArg,
    barsPerSecondArg,
  ];
}
