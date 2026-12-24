// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format width=80

// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_import, prefer_relative_imports, directives_ordering, unused_element, strict_raw_type

part of 'chart.stories.dart';

// **************************************************************************
// StoryGenerator
// **************************************************************************

typedef _Component = Component<ChartDemo, StoryArgs<ChartDemo>>;
typedef _Scenario = ChartDemoScenario;
typedef _Defaults = ChartDemoDefaults;
typedef _Story = ChartDemoStory;
typedef _Args = ChartDemoArgs;
final ChartDemoComponent = Component<ChartDemo, StoryArgs<ChartDemo>>(
  name: component.name ?? 'ChartDemo',
  path: component.path ?? 'demos',
  docsBuilder: component.docsBuilder,
  docComment: r'''One chart that combines the library's main features:

- a candle / line series toggle,
- an optional volume histogram,
- a latest-price line and axis tag (`PriceTagLayer`),
- a live subscription (10-second candles, one tick per second), and
- pagination that loads older history as the user pans back in time.''',
  stories: [$Default..$generatedName = 'Default'],
);
typedef ChartDemoScenario = Scenario<ChartDemo, ChartDemoArgs>;
typedef ChartDemoDefaults = Defaults<ChartDemo, ChartDemoArgs>;

class ChartDemoStory extends Story<ChartDemo, ChartDemoArgs> {
  ChartDemoStory({
    super.name,
    super.designLink,
    super.setup,
    super.modes,
    ChartDemoArgs? args,
    StoryWidgetBuilder<ChartDemo, ChartDemoArgs>? builder,
    super.scenarios,
    super.excludeFromTests,
  }) : super(
         args: args ?? ChartDemoArgs(),
         builder:
             builder ??
             (context, args) => ChartDemo(
               key: args.key,
               initialAnchor: args.initialAnchor,
               valueAxisPlacement: args.valueAxisPlacement,
               timeAxisPlacement: args.timeAxisPlacement,
               initialSlotExtent: args.initialSlotExtent,
               minSlotExtent: args.minSlotExtent,
               showVolume: args.showVolume,
               showMovingAverage: args.showMovingAverage,
               showPriceTag: args.showPriceTag,
               priceTagPrecision: args.priceTagPrecision,
               panEnabled: args.panEnabled,
               verticalPanThreshold: args.verticalPanThreshold,
               zoomEnabled: args.zoomEnabled,
               crosshairEnabled: args.crosshairEnabled,
               snapTo: args.snapTo,
               lineStyle: args.lineStyle,
               dashLength: args.dashLength,
               dashGap: args.dashGap,
               labelRadius: args.labelRadius,
             ),
       );
}

class ChartDemoArgs extends StoryArgs<ChartDemo> {
  ChartDemoArgs({
    Arg<Key?>? key,
    Arg<ChartAnchor>? initialAnchor,
    Arg<ValueAxisPlacement>? valueAxisPlacement,
    Arg<TimeAxisPlacement>? timeAxisPlacement,
    Arg<double>? initialSlotExtent,
    Arg<double>? minSlotExtent,
    Arg<bool>? showVolume,
    Arg<bool>? showMovingAverage,
    Arg<bool>? showPriceTag,
    Arg<int>? priceTagPrecision,
    Arg<bool>? panEnabled,
    Arg<double>? verticalPanThreshold,
    Arg<bool>? zoomEnabled,
    Arg<bool>? crosshairEnabled,
    Arg<CrosshairSnapTo>? snapTo,
    Arg<CrosshairLineStyle>? lineStyle,
    Arg<double>? dashLength,
    Arg<double>? dashGap,
    Arg<double>? labelRadius,
  }) : this.keyArg = $initArg('key', key, null),
       this.initialAnchorArg = $initArg(
         'initialAnchor',
         initialAnchor,
         EnumArg<ChartAnchor>(ChartAnchor.left, values: ChartAnchor.values),
       )!,
       this.valueAxisPlacementArg = $initArg(
         'valueAxisPlacement',
         valueAxisPlacement,
         EnumArg<ValueAxisPlacement>(
           ValueAxisPlacement.left,
           values: ValueAxisPlacement.values,
         ),
       )!,
       this.timeAxisPlacementArg = $initArg(
         'timeAxisPlacement',
         timeAxisPlacement,
         EnumArg<TimeAxisPlacement>(
           TimeAxisPlacement.top,
           values: TimeAxisPlacement.values,
         ),
       )!,
       this.initialSlotExtentArg = $initArg(
         'initialSlotExtent',
         initialSlotExtent,
         DoubleArg(0.0),
       )!,
       this.minSlotExtentArg = $initArg(
         'minSlotExtent',
         minSlotExtent,
         DoubleArg(0.0),
       )!,
       this.showVolumeArg = $initArg('showVolume', showVolume, BoolArg(false))!,
       this.showMovingAverageArg = $initArg(
         'showMovingAverage',
         showMovingAverage,
         BoolArg(false),
       )!,
       this.showPriceTagArg = $initArg(
         'showPriceTag',
         showPriceTag,
         BoolArg(false),
       )!,
       this.priceTagPrecisionArg = $initArg(
         'priceTagPrecision',
         priceTagPrecision,
         IntArg(0),
       )!,
       this.panEnabledArg = $initArg('panEnabled', panEnabled, BoolArg(false))!,
       this.verticalPanThresholdArg = $initArg(
         'verticalPanThreshold',
         verticalPanThreshold,
         DoubleArg(0.0),
       )!,
       this.zoomEnabledArg = $initArg(
         'zoomEnabled',
         zoomEnabled,
         BoolArg(false),
       )!,
       this.crosshairEnabledArg = $initArg(
         'crosshairEnabled',
         crosshairEnabled,
         BoolArg(false),
       )!,
       this.snapToArg = $initArg(
         'snapTo',
         snapTo,
         EnumArg<CrosshairSnapTo>(
           CrosshairSnapTo.snap,
           values: CrosshairSnapTo.values,
         ),
       )!,
       this.lineStyleArg = $initArg(
         'lineStyle',
         lineStyle,
         EnumArg<CrosshairLineStyle>(
           CrosshairLineStyle.solid,
           values: CrosshairLineStyle.values,
         ),
       )!,
       this.dashLengthArg = $initArg('dashLength', dashLength, DoubleArg(0.0))!,
       this.dashGapArg = $initArg('dashGap', dashGap, DoubleArg(0.0))!,
       this.labelRadiusArg = $initArg(
         'labelRadius',
         labelRadius,
         DoubleArg(0.0),
       )!;

  ChartDemoArgs.fixed({
    Key? key,
    ChartAnchor initialAnchor = ChartAnchor.left,
    ValueAxisPlacement valueAxisPlacement = ValueAxisPlacement.left,
    TimeAxisPlacement timeAxisPlacement = TimeAxisPlacement.top,
    double initialSlotExtent = 0.0,
    double minSlotExtent = 0.0,
    bool showVolume = false,
    bool showMovingAverage = false,
    bool showPriceTag = false,
    int priceTagPrecision = 0,
    bool panEnabled = false,
    double verticalPanThreshold = 0.0,
    bool zoomEnabled = false,
    bool crosshairEnabled = false,
    CrosshairSnapTo snapTo = CrosshairSnapTo.snap,
    CrosshairLineStyle lineStyle = CrosshairLineStyle.solid,
    double dashLength = 0.0,
    double dashGap = 0.0,
    double labelRadius = 0.0,
  }) : this.keyArg = $initArg('key', key == null ? null : Arg.fixed(key), null),
       this.initialAnchorArg = $initArg(
         'initialAnchor',
         Arg.fixed(initialAnchor),
         null,
       )!,
       this.valueAxisPlacementArg = $initArg(
         'valueAxisPlacement',
         Arg.fixed(valueAxisPlacement),
         null,
       )!,
       this.timeAxisPlacementArg = $initArg(
         'timeAxisPlacement',
         Arg.fixed(timeAxisPlacement),
         null,
       )!,
       this.initialSlotExtentArg = $initArg(
         'initialSlotExtent',
         Arg.fixed(initialSlotExtent),
         null,
       )!,
       this.minSlotExtentArg = $initArg(
         'minSlotExtent',
         Arg.fixed(minSlotExtent),
         null,
       )!,
       this.showVolumeArg = $initArg(
         'showVolume',
         Arg.fixed(showVolume),
         null,
       )!,
       this.showMovingAverageArg = $initArg(
         'showMovingAverage',
         Arg.fixed(showMovingAverage),
         null,
       )!,
       this.showPriceTagArg = $initArg(
         'showPriceTag',
         Arg.fixed(showPriceTag),
         null,
       )!,
       this.priceTagPrecisionArg = $initArg(
         'priceTagPrecision',
         Arg.fixed(priceTagPrecision),
         null,
       )!,
       this.panEnabledArg = $initArg(
         'panEnabled',
         Arg.fixed(panEnabled),
         null,
       )!,
       this.verticalPanThresholdArg = $initArg(
         'verticalPanThreshold',
         Arg.fixed(verticalPanThreshold),
         null,
       )!,
       this.zoomEnabledArg = $initArg(
         'zoomEnabled',
         Arg.fixed(zoomEnabled),
         null,
       )!,
       this.crosshairEnabledArg = $initArg(
         'crosshairEnabled',
         Arg.fixed(crosshairEnabled),
         null,
       )!,
       this.snapToArg = $initArg('snapTo', Arg.fixed(snapTo), null)!,
       this.lineStyleArg = $initArg('lineStyle', Arg.fixed(lineStyle), null)!,
       this.dashLengthArg = $initArg(
         'dashLength',
         Arg.fixed(dashLength),
         null,
       )!,
       this.dashGapArg = $initArg('dashGap', Arg.fixed(dashGap), null)!,
       this.labelRadiusArg = $initArg(
         'labelRadius',
         Arg.fixed(labelRadius),
         null,
       )!;

  final Arg<Key?>? keyArg;

  final Arg<ChartAnchor> initialAnchorArg;

  final Arg<ValueAxisPlacement> valueAxisPlacementArg;

  final Arg<TimeAxisPlacement> timeAxisPlacementArg;

  final Arg<double> initialSlotExtentArg;

  final Arg<double> minSlotExtentArg;

  final Arg<bool> showVolumeArg;

  final Arg<bool> showMovingAverageArg;

  final Arg<bool> showPriceTagArg;

  final Arg<int> priceTagPrecisionArg;

  final Arg<bool> panEnabledArg;

  final Arg<double> verticalPanThresholdArg;

  final Arg<bool> zoomEnabledArg;

  final Arg<bool> crosshairEnabledArg;

  final Arg<CrosshairSnapTo> snapToArg;

  final Arg<CrosshairLineStyle> lineStyleArg;

  final Arg<double> dashLengthArg;

  final Arg<double> dashGapArg;

  final Arg<double> labelRadiusArg;

  Key? get key => keyArg?.value;

  ChartAnchor get initialAnchor => initialAnchorArg.value;

  ValueAxisPlacement get valueAxisPlacement => valueAxisPlacementArg.value;

  TimeAxisPlacement get timeAxisPlacement => timeAxisPlacementArg.value;

  double get initialSlotExtent => initialSlotExtentArg.value;

  double get minSlotExtent => minSlotExtentArg.value;

  bool get showVolume => showVolumeArg.value;

  bool get showMovingAverage => showMovingAverageArg.value;

  bool get showPriceTag => showPriceTagArg.value;

  int get priceTagPrecision => priceTagPrecisionArg.value;

  bool get panEnabled => panEnabledArg.value;

  double get verticalPanThreshold => verticalPanThresholdArg.value;

  bool get zoomEnabled => zoomEnabledArg.value;

  bool get crosshairEnabled => crosshairEnabledArg.value;

  CrosshairSnapTo get snapTo => snapToArg.value;

  CrosshairLineStyle get lineStyle => lineStyleArg.value;

  double get dashLength => dashLengthArg.value;

  double get dashGap => dashGapArg.value;

  double get labelRadius => labelRadiusArg.value;

  @override
  List<Arg?> get list => [
    keyArg,
    initialAnchorArg,
    valueAxisPlacementArg,
    timeAxisPlacementArg,
    initialSlotExtentArg,
    minSlotExtentArg,
    showVolumeArg,
    showMovingAverageArg,
    showPriceTagArg,
    priceTagPrecisionArg,
    panEnabledArg,
    verticalPanThresholdArg,
    zoomEnabledArg,
    crosshairEnabledArg,
    snapToArg,
    lineStyleArg,
    dashLengthArg,
    dashGapArg,
    labelRadiusArg,
  ];
}
