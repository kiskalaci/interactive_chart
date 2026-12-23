import "package:flutter/widgets.dart";
import "package:interactive_chart/src/typedefs/chart_event.dart";
import "package:interactive_chart/src/theme/chart_event_theme.dart";
import "package:interactive_chart/src/widgets/close_glyph.dart";

/// The default details card of an event, with its close button.
class EventCard extends StatelessWidget {
  const EventCard({
    required this.event,
    required this.theme,
    required this.onClose,
    required this.closeButtonKey,
    super.key,
  });

  final ChartEvent event;
  final ChartEventTheme theme;
  final VoidCallback onClose;
  final Key closeButtonKey;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(maxWidth: theme.maxWidth),
    child: Container(
      decoration: BoxDecoration(
        color: theme.backgroundColor,
        borderRadius: theme.borderRadius,
        boxShadow: theme.boxShadow,
      ),
      padding: theme.padding,
      child: Column(
        spacing: theme.descriptionSpacing,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            spacing: theme.titleSpacing,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Text(event.title, style: theme.titleStyle)),
              GestureDetector(
                key: closeButtonKey,
                behavior: HitTestBehavior.opaque,
                onTap: onClose,
                child: Semantics(
                  button: true,
                  label: theme.closeLabel,
                  child: Padding(
                    padding: theme.closeButtonPadding,
                    child:
                        theme.closeButton ??
                        CloseGlyph(
                          color:
                              theme.closeIconColor ??
                              theme.titleStyle.color ??
                              const Color(0xFF111111),
                          size: theme.closeIconSize,
                          strokeWidth: theme.closeIconStrokeWidth,
                        ),
                  ),
                ),
              ),
            ],
          ),
          Text(
            event.description,
            style: theme.descriptionStyle,
            softWrap: true,
          ),
        ],
      ),
    ),
  );
}
