// dart format width=80
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_import, prefer_relative_imports, directives_ordering

// GENERATED CODE - DO NOT MODIFY BY HAND

// **************************************************************************
// AppGenerator
// **************************************************************************

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'package:interactive_chart_widgetbook/widgets/animations_widgetbook.dart'
    as _interactive_chart_widgetbook_widgets_animations_widgetbook;
import 'package:interactive_chart_widgetbook/widgets/events_widgetbook.dart'
    as _interactive_chart_widgetbook_widgets_events_widgetbook;
import 'package:interactive_chart_widgetbook/widgets/interactive_chart_widgetbook.dart'
    as _interactive_chart_widgetbook_widgets_interactive_chart_widgetbook;
import 'package:interactive_chart_widgetbook/widgets/live_ticks_widgetbook.dart'
    as _interactive_chart_widgetbook_widgets_live_ticks_widgetbook;
import 'package:interactive_chart_widgetbook/widgets/themes_widgetbook.dart'
    as _interactive_chart_widgetbook_widgets_themes_widgetbook;
import 'package:interactive_chart_widgetbook/widgets/time_marks_widgetbook.dart'
    as _interactive_chart_widgetbook_widgets_time_marks_widgetbook;
import 'package:widgetbook/widgetbook.dart' as _widgetbook;

final directories = <_widgetbook.WidgetbookNode>[
  _widgetbook.WidgetbookComponent(
    name: 'InteractiveChart',
    useCases: [
      _widgetbook.WidgetbookUseCase(
        name: 'Animations',
        builder: _interactive_chart_widgetbook_widgets_animations_widgetbook
            .animationsUseCase,
      ),
      _widgetbook.WidgetbookUseCase(
        name: 'Chart (subscription + pagination)',
        builder:
            _interactive_chart_widgetbook_widgets_interactive_chart_widgetbook
                .interactiveChartUseCase,
      ),
      _widgetbook.WidgetbookUseCase(
        name: 'Events',
        builder: _interactive_chart_widgetbook_widgets_events_widgetbook
            .chartEventsUseCase,
      ),
      _widgetbook.WidgetbookUseCase(
        name: 'Live ticks',
        builder: _interactive_chart_widgetbook_widgets_live_ticks_widgetbook
            .liveTicksUseCase,
      ),
      _widgetbook.WidgetbookUseCase(
        name: 'Themes',
        builder: _interactive_chart_widgetbook_widgets_themes_widgetbook
            .themesUseCase,
      ),
      _widgetbook.WidgetbookUseCase(
        name: 'Time mark weights',
        builder: _interactive_chart_widgetbook_widgets_time_marks_widgetbook
            .timeMarkWeightsUseCase,
      ),
    ],
  ),
];
