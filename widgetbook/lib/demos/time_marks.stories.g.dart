// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format width=80

// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_import, prefer_relative_imports, directives_ordering, unused_element, strict_raw_type

part of 'time_marks.stories.dart';

// **************************************************************************
// StoryGenerator
// **************************************************************************

typedef _Component = Component<TimeMarksDemo, StoryArgs<TimeMarksDemo>>;
typedef _Scenario = TimeMarksDemoScenario;
typedef _Defaults = TimeMarksDemoDefaults;
typedef _Story = TimeMarksDemoStory;
typedef _Args = TimeMarksDemoArgs;
final TimeMarksDemoComponent =
    Component<TimeMarksDemo, StoryArgs<TimeMarksDemo>>(
      name: component.name ?? 'TimeMarksDemo',
      path: component.path ?? 'demos',
      docsBuilder: component.docsBuilder,
      docComment: r'''Time axis marks of different weights.

A mark's weight is set by the coarsest boundary it crosses relative to the
previous datum, see [TickMarkWeight]: year, month, day, 12/6/3/1 hours,
30/5/1 minutes, otherwise second. The series spans several years, so zooming in and out shows
every tier. Heavier marks win when labels compete for space, and marks of
weight month and above use the emphasized text style. The heaviest weight
currently on screen is always bold.''',
      stories: [$Default..$generatedName = 'Default'],
    );
typedef TimeMarksDemoScenario = Scenario<TimeMarksDemo, TimeMarksDemoArgs>;
typedef TimeMarksDemoDefaults = Defaults<TimeMarksDemo, TimeMarksDemoArgs>;

class TimeMarksDemoStory extends Story<TimeMarksDemo, TimeMarksDemoArgs> {
  TimeMarksDemoStory({
    super.name,
    super.designLink,
    super.setup,
    super.modes,
    TimeMarksDemoArgs? args,
    StoryWidgetBuilder<TimeMarksDemo, TimeMarksDemoArgs>? builder,
    super.scenarios,
    super.excludeFromTests,
  }) : super(
         args: args ?? TimeMarksDemoArgs(),
         builder:
             builder ??
             (context, args) => TimeMarksDemo(
               key: args.key,
               step: args.step,
               initialSlotExtent: args.initialSlotExtent,
               showWeights: args.showWeights,
               timeAxisPlacement: args.timeAxisPlacement,
               valueAxisPlacement: args.valueAxisPlacement,
             ),
       );
}

class TimeMarksDemoArgs extends StoryArgs<TimeMarksDemo> {
  TimeMarksDemoArgs({
    Arg<Key?>? key,
    Arg<TimeMarksStep>? step,
    Arg<double>? initialSlotExtent,
    Arg<bool>? showWeights,
    Arg<TimeAxisPlacement>? timeAxisPlacement,
    Arg<ValueAxisPlacement>? valueAxisPlacement,
  }) : this.keyArg = $initArg('key', key, null),
       this.stepArg = $initArg(
         'step',
         step,
         EnumArg<TimeMarksStep>(
           TimeMarksStep.minute,
           values: TimeMarksStep.values,
         ),
       )!,
       this.initialSlotExtentArg = $initArg(
         'initialSlotExtent',
         initialSlotExtent,
         DoubleArg(0.0),
       )!,
       this.showWeightsArg = $initArg(
         'showWeights',
         showWeights,
         BoolArg(false),
       )!,
       this.timeAxisPlacementArg = $initArg(
         'timeAxisPlacement',
         timeAxisPlacement,
         EnumArg<TimeAxisPlacement>(
           TimeAxisPlacement.top,
           values: TimeAxisPlacement.values,
         ),
       )!,
       this.valueAxisPlacementArg = $initArg(
         'valueAxisPlacement',
         valueAxisPlacement,
         EnumArg<ValueAxisPlacement>(
           ValueAxisPlacement.left,
           values: ValueAxisPlacement.values,
         ),
       )!;

  TimeMarksDemoArgs.fixed({
    Key? key,
    TimeMarksStep step = TimeMarksStep.minute,
    double initialSlotExtent = 0.0,
    bool showWeights = false,
    TimeAxisPlacement timeAxisPlacement = TimeAxisPlacement.top,
    ValueAxisPlacement valueAxisPlacement = ValueAxisPlacement.left,
  }) : this.keyArg = $initArg('key', key == null ? null : Arg.fixed(key), null),
       this.stepArg = $initArg('step', Arg.fixed(step), null)!,
       this.initialSlotExtentArg = $initArg(
         'initialSlotExtent',
         Arg.fixed(initialSlotExtent),
         null,
       )!,
       this.showWeightsArg = $initArg(
         'showWeights',
         Arg.fixed(showWeights),
         null,
       )!,
       this.timeAxisPlacementArg = $initArg(
         'timeAxisPlacement',
         Arg.fixed(timeAxisPlacement),
         null,
       )!,
       this.valueAxisPlacementArg = $initArg(
         'valueAxisPlacement',
         Arg.fixed(valueAxisPlacement),
         null,
       )!;

  final Arg<Key?>? keyArg;

  final Arg<TimeMarksStep> stepArg;

  final Arg<double> initialSlotExtentArg;

  final Arg<bool> showWeightsArg;

  final Arg<TimeAxisPlacement> timeAxisPlacementArg;

  final Arg<ValueAxisPlacement> valueAxisPlacementArg;

  Key? get key => keyArg?.value;

  TimeMarksStep get step => stepArg.value;

  double get initialSlotExtent => initialSlotExtentArg.value;

  bool get showWeights => showWeightsArg.value;

  TimeAxisPlacement get timeAxisPlacement => timeAxisPlacementArg.value;

  ValueAxisPlacement get valueAxisPlacement => valueAxisPlacementArg.value;

  @override
  List<Arg?> get list => [
    keyArg,
    stepArg,
    initialSlotExtentArg,
    showWeightsArg,
    timeAxisPlacementArg,
    valueAxisPlacementArg,
  ];
}
