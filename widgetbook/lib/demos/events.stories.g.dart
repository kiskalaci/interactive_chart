// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format width=80

// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_import, prefer_relative_imports, directives_ordering, unused_element, strict_raw_type

part of 'events.stories.dart';

// **************************************************************************
// StoryGenerator
// **************************************************************************

typedef _Component = Component<EventsDemo, StoryArgs<EventsDemo>>;
typedef _Scenario = EventsDemoScenario;
typedef _Defaults = EventsDemoDefaults;
typedef _Story = EventsDemoStory;
typedef _Args = EventsDemoArgs;
final EventsDemoComponent = Component<EventsDemo, StoryArgs<EventsDemo>>(
  name: component.name ?? 'EventsDemo',
  path: component.path ?? 'demos',
  docsBuilder: component.docsBuilder,
  docComment: r'''Financial events marked on a daily chart.

Dividends, earnings and revenue releases appear as small icons just above
the volume histogram, on the day they happened. Tap one to open a details
card in the middle of the chart; close it with its button (or by tapping
outside it, which an arg can switch off). Events that share a day stack,
and icons that would overlap are hidden until the chart is zoomed in.''',
  stories: [$Default..$generatedName = 'Default'],
);
typedef EventsDemoScenario = Scenario<EventsDemo, EventsDemoArgs>;
typedef EventsDemoDefaults = Defaults<EventsDemo, EventsDemoArgs>;

class EventsDemoStory extends Story<EventsDemo, EventsDemoArgs> {
  EventsDemoStory({
    super.name,
    super.designLink,
    super.setup,
    super.modes,
    EventsDemoArgs? args,
    StoryWidgetBuilder<EventsDemo, EventsDemoArgs>? builder,
    super.scenarios,
    super.excludeFromTests,
  }) : super(
         args: args ?? EventsDemoArgs(),
         builder:
             builder ??
             (context, args) => EventsDemo(
               key: args.key,
               showDividends: args.showDividends,
               showEarnings: args.showEarnings,
               showRevenue: args.showRevenue,
               dismissOnBarrierTap: args.dismissOnBarrierTap,
               initialSlotExtent: args.initialSlotExtent,
             ),
       );
}

class EventsDemoArgs extends StoryArgs<EventsDemo> {
  EventsDemoArgs({
    Arg<Key?>? key,
    Arg<bool>? showDividends,
    Arg<bool>? showEarnings,
    Arg<bool>? showRevenue,
    Arg<bool>? dismissOnBarrierTap,
    Arg<double>? initialSlotExtent,
  }) : this.keyArg = $initArg('key', key, null),
       this.showDividendsArg = $initArg(
         'showDividends',
         showDividends,
         BoolArg(false),
       )!,
       this.showEarningsArg = $initArg(
         'showEarnings',
         showEarnings,
         BoolArg(false),
       )!,
       this.showRevenueArg = $initArg(
         'showRevenue',
         showRevenue,
         BoolArg(false),
       )!,
       this.dismissOnBarrierTapArg = $initArg(
         'dismissOnBarrierTap',
         dismissOnBarrierTap,
         BoolArg(false),
       )!,
       this.initialSlotExtentArg = $initArg(
         'initialSlotExtent',
         initialSlotExtent,
         DoubleArg(0.0),
       )!;

  EventsDemoArgs.fixed({
    Key? key,
    bool showDividends = false,
    bool showEarnings = false,
    bool showRevenue = false,
    bool dismissOnBarrierTap = false,
    double initialSlotExtent = 0.0,
  }) : this.keyArg = $initArg('key', key == null ? null : Arg.fixed(key), null),
       this.showDividendsArg = $initArg(
         'showDividends',
         Arg.fixed(showDividends),
         null,
       )!,
       this.showEarningsArg = $initArg(
         'showEarnings',
         Arg.fixed(showEarnings),
         null,
       )!,
       this.showRevenueArg = $initArg(
         'showRevenue',
         Arg.fixed(showRevenue),
         null,
       )!,
       this.dismissOnBarrierTapArg = $initArg(
         'dismissOnBarrierTap',
         Arg.fixed(dismissOnBarrierTap),
         null,
       )!,
       this.initialSlotExtentArg = $initArg(
         'initialSlotExtent',
         Arg.fixed(initialSlotExtent),
         null,
       )!;

  final Arg<Key?>? keyArg;

  final Arg<bool> showDividendsArg;

  final Arg<bool> showEarningsArg;

  final Arg<bool> showRevenueArg;

  final Arg<bool> dismissOnBarrierTapArg;

  final Arg<double> initialSlotExtentArg;

  Key? get key => keyArg?.value;

  bool get showDividends => showDividendsArg.value;

  bool get showEarnings => showEarningsArg.value;

  bool get showRevenue => showRevenueArg.value;

  bool get dismissOnBarrierTap => dismissOnBarrierTapArg.value;

  double get initialSlotExtent => initialSlotExtentArg.value;

  @override
  List<Arg?> get list => [
    keyArg,
    showDividendsArg,
    showEarningsArg,
    showRevenueArg,
    dismissOnBarrierTapArg,
    initialSlotExtentArg,
  ];
}
