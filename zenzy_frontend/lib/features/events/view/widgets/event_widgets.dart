import 'package:flutter/widgets.dart';

import '../../../../data/models.dart';
import '../../../../ui/components.dart';
import '../../../../ui/design/design.dart';
import '../../../../ui/i18n.dart';
import '../../../map/view/widgets/place_visuals.dart';
import '../../../../ui/time.dart';
import '../../viewmodel/create_event_view_model.dart' show eventTypeCodes;

/// Tên hiển thị của từng loại sự kiện, cùng thứ tự với [eventTypeCodes].
const eventTypeNames = ['Event', 'Sports', 'Study', 'Other'];

String typeLabel(String type) {
  final i = eventTypeCodes.indexOf(type);
  return tr(i < 0 ? type : eventTypeNames[i]);
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.e, {super.key});
  final Event e;
  @override
  Widget build(BuildContext context) => switch (e) {
        Event(status: 'CANCELLED') => Tag(tr('Cancelled'), bg: blush, fg: Z.coralDeep),
        Event(status: 'ENDED') => Tag(tr('Ended'), bg: Z.line, fg: Z.secondary),
        Event(status: 'FULL') => Tag(tr('Full'), bg: peach, fg: orange),
        Event(status: 'HIDDEN') => Tag(tr('Hidden while under review'), bg: blush, fg: Z.coralDeep),
        Event(isLive: true) => const Tag('LIVE', bg: Z.coral, fg: Z.white),
        _ => Tag(tr('Upcoming')),
      };
}

class EventRow extends StatelessWidget {
  const EventRow(this.e, this.onTap, {super.key});
  final Event e;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Bx(
        w: double.infinity,
        r: 16,
        bg: Z.white,
        border: Z.line,
        pad: const EdgeInsets.all(12),
        onTap: onTap,
        child: Rw([
          PlaceThumb.event(e, 48),
          Expanded(
            child: Col([
              T(e.title, 14, Z.navy, w: bold, maxLines: 1),
              T(Time.range(e.startTime, e.endTime), 11, Z.secondary, maxLines: 1),
              Wrap(spacing: 6, runSpacing: 4, children: [
                StatusChip(e),
                if (e.pendingRequests > 0) Tag('${e.pendingRequests} ${tr('requests')}', bg: blush, fg: Z.coralDeep),
                if (e.myStatus == 'PENDING') Tag(tr('Pending'), bg: peach, fg: orange),
              ]),
            ], gap: 3),
          ),
        ], gap: 12, fill: true),
      );
}
