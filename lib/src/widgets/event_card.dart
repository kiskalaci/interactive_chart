import "package:flutter/widgets.dart";
import "package:interactive_chart/src/typedefs/chart_event.dart";
import "package:interactive_chart/src/typedefs/event_overlay_config.dart";
import "package:interactive_chart/src/widgets/close_glyph.dart";

/// The default details card of an event, with its close button. A description
/// that is too long for the chart scrolls.
class EventCard extends StatelessWidget {
  const EventCard({
    required this.event,
    required this.config,
    required this.onClose,
    required this.closeButtonKey,
    super.key,
  });

  final ChartEvent event;
  final EventOverlayConfig config;
  final VoidCallback onClose;
  final Key closeButtonKey;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(maxWidth: config.maxWidth),
    child: Container(
      decoration: BoxDecoration(
        color: config.backgroundColor,
        borderRadius: config.borderRadius,
        boxShadow: config.boxShadow,
      ),
      padding: config.padding,
      child: Column(
        spacing: 6,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            spacing: 8,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Text(event.title, style: config.titleStyle)),
              GestureDetector(
                key: closeButtonKey,
                behavior: HitTestBehavior.opaque,
                onTap: onClose,
                child: Semantics(
                  button: true,
                  label: "Close",
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child:
                        config.closeButton ??
                        CloseGlyph(color: config.titleStyle.color),
                  ),
                ),
              ),
            ],
          ),
          Flexible(
            child: SingleChildScrollView(
              primary: false,
              child: Text(
                event.description,
                style: config.descriptionStyle,
                softWrap: true,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
