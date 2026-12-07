import 'package:flutter/material.dart' show TimeOfDay, showDatePicker, showTimePicker;
import 'package:flutter/widgets.dart';

import '../../../data/session.dart';
import '../../../ui/components.dart';
import '../../../ui/design/design.dart';
import '../../../ui/i18n.dart';
import '../../../ui/nav.dart';
import '../../../ui/shell.dart' show pickAndUploadCover;
import '../../../ui/time.dart';
import '../../../ui/topic_icons.dart';
import '../../map/view/widgets/mini_map.dart';
import '../viewmodel/create_event_view_model.dart';
import 'place_picker.dart';
import 'widgets/event_widgets.dart';

/// Tạo hoặc sửa sự kiện / live pin (UC-11, SEQ-03).
/// Chỉ vẽ form; dữ liệu nhập, kiểm tra hợp lệ và việc gửi nằm ở [CreateEventViewModel].
class EventEditorPage extends StatefulWidget {
  const EventEditorPage({super.key, this.id, this.live = true});
  final String? id;
  final bool live;
  @override
  State<EventEditorPage> createState() => _EventEditorPageState();
}

class _EventEditorPageState extends State<EventEditorPage> {
  late final vm = CreateEventViewModel(
    app.events,
    editingId: widget.id,
    live: widget.live,
    latitude: app.center.latitude,
    longitude: app.center.longitude,
  );

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  Future<void> _pick(DateTime current, ValueChanged<DateTime> onPicked) async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: current.isBefore(now) ? now : current,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(current));
    if (t == null) return;
    onPicked(DateTime(d.year, d.month, d.day, t.hour, t.minute));
  }

  Future<void> _pickPlace() async {
    final p = await pickPlace(LatLon(vm.latitude, vm.longitude));
    if (p != null) vm.setLocation(p.latitude, p.longitude);
  }

  Future<void> _pickCover() async {
    if (vm.coverUploading) return;
    vm.startCoverUpload();
    final p = await pickAndUploadCover('EVENT_IMAGE');
    vm.finishCoverUpload(p?.url, p?.thumbUrl);
  }

  Widget _cover() => Bx(
        w: double.infinity,
        h: vm.coverUrl == null ? 96 : 150,
        r: 16,
        bg: Z.lavender,
        clip: true,
        onTap: _pickCover,
        child: Stack(alignment: Alignment.center, children: [
          if (vm.coverUrl != null) Positioned.fill(child: NetImage(vm.coverUrl)),
          Bx(
            r: 100,
            bg: Z.white,
            pad: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Rw([
              const Svg('cshop/camera'),
              T(vm.coverUploading ? 'Uploading…' : (vm.coverUrl == null ? 'Add event photo' : 'Change photo'), 12, Z.navy, w: semiBold),
            ], gap: 6),
          ),
          if (vm.coverUrl != null && !vm.coverUploading)
            Positioned(right: 8, top: 8, child: IconBtn('cshop/trash_2', 'Remove photo', vm.removeCover, bg: Z.white)),
        ]),
      );

  Future<void> _submit() async {
    final saved = await vm.submit();
    if (saved == null) return;
    if (saved.status == 'HIDDEN') toast(tr('Saved. An admin will check this event before others can see it.'));
    Nav.replace(EventDetailRoute(saved.id));
  }

  Widget _timeBox(String label, DateTime v, bool bad, ValueChanged<DateTime> set) => Expanded(
        child: Col([
          T(label, 13, Z.navy, w: bold),
          Bx(
            w: double.infinity,
            minH: 52,
            r: 16,
            bg: Z.white,
            border: bad ? Z.coral : Z.inputBorder,
            pad: const EdgeInsets.symmetric(horizontal: 12),
            align: Alignment.centerLeft,
            onTap: () => _pick(v, set),
            child: T(Time.formatLocal(v), 13, Z.navy),
          ),
        ], gap: 6),
      );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: vm,
        builder: (context, _) => Screen(
          bg: Z.white,
          child: ImePadding(
            child: Col([
              TopBar(vm.editing ? 'Edit event' : (vm.live ? 'Create Live Pin' : 'Create event'), onBack: Nav.back),
              PageBody([
                if (!vm.editing) Segmented([tr('Live now'), tr('Scheduled')], vm.live ? 0 : 1, (i) => vm.setLive(i == 0)),
                _cover(),
                Col([
                  const T('Type', 13, Z.navy, w: bold),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final (i, t) in eventTypeNames.indexed) SelectChip(t, vm.typeIndex == i, () => vm.setType(i), icon: eventTypeIcon(eventTypeCodes[i])),
                  ]),
                ], gap: 6, fill: true),
                Field(vm.title, vm.setTitle, vm.live ? 'Give your pin a title' : 'Give your event a title',
                    label: tr('Title'), maxLength: 80, error: vm.showTitleError ? tr('3 to 80 characters') : null),
                Field(vm.description, vm.setDescription, "What's happening? Who should come?",
                    label: tr('Description'), singleLine: false, minHeight: 96, maxLength: 1000),
                Col([
                  const T('Location', 13, Z.navy, w: bold),
                  Bx(
                    w: double.infinity,
                    minH: 52,
                    r: 16,
                    bg: Z.white,
                    border: Z.inputBorder,
                    pad: const EdgeInsets.symmetric(horizontal: 16),
                    onTap: _pickPlace,
                    child: Rw([
                      const Svg('s14/map_pin'),
                      Expanded(
                        child: T(
                            vm.placePicked
                                ? '${tr('Chosen on the map')} · ${Time.distance(LatLon(vm.latitude, vm.longitude).distanceTo(app.center))}'
                                : tr('Current map location'),
                            14,
                            Z.navy,
                            maxLines: 1),
                      ),
                      const T('Change', 12, Z.coral, w: bold),
                    ], gap: 10, fill: true),
                  ),
                  MiniMap(LatLon(vm.latitude, vm.longitude), height: 120, onTap: _pickPlace),
                  Field(vm.placeName, vm.setPlaceName, 'Place name (e.g. Riverside Courts)', maxLength: 120),
                ], gap: 6, fill: true),
                if (vm.live)
                  Col([
                    const T('Live for', 13, Z.navy, w: bold),
                    Segmented([for (final h in liveDurations) '$h h'], liveDurations.indexOf(vm.durationHours).clamp(0, 3),
                        (i) => vm.setDurationHours(liveDurations[i])),
                  ], gap: 6, fill: true)
                else ...[
                  Rw([
                    _timeBox(tr('Starts'), vm.start, false, vm.setStart),
                    _timeBox(tr('Ends'), vm.end, !vm.timesValid, vm.setEnd),
                  ], gap: 10, fill: true, cross: CrossAxisAlignment.start),
                  if (!vm.timesValid) const T('The end must be after the start.', 12, Z.coral),
                ],
                Field(vm.maxText, vm.setMaxText, 'No limit',
                    label: tr('Maximum participants'), keyboard: TextInputType.number, digitsOnly: true, maxLength: 4,
                    error: vm.maxValid ? null : tr('Between 1 and 1000')),
                Col([
                  const T('Who can see it', 13, Z.navy, w: bold),
                  Segmented([tr('Everyone nearby'), tr('Close Friends')], vm.everyone ? 0 : 1, (i) => vm.setEveryone(i == 0)),
                ], gap: 6, fill: true),
              ]),
              ColoredBox(
                color: Z.white,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  child: Col([
                    if (vm.error != null) T(errorText(vm.error!), 13, Z.coral, w: semiBold),
                    PrimaryButton(vm.editing ? tr('Save changes') : tr('Post to Map'), _submit,
                        enabled: vm.titleValid && vm.maxValid && vm.timesValid && !vm.coverUploading, loading: vm.busy),
                    const NavBarSpace(),
                  ], gap: 8, fill: true),
                ),
              ),
            ], fill: true, max: true),
          ),
        ),
      );
}
