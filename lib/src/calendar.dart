import 'package:flutter/material.dart';
import 'package:handy_core/handy_core.dart';

import 'form.dart';
import 'job.dart';

/// Two weeks of visits, and the days and hours customers can book.
class CalendarScreen extends StatelessWidget {
  const CalendarScreen({super.key});

  @override
  Widget build(BuildContext context) => ReadPage(title: context.t('Calendar'), screen: 'technician/calendar', builder: _page);

  List<Widget> _page(BuildContext context, Json p) {
    final t = context.app.t, c = context.c, today = colomboToday(), visits = p['visits'] == null ? null : p.list('visits');
    final works = p.strings('workingDays'), hours = p.child('workingHours'), off = p.strings('unavailableDates'), set = works.isNotEmpty && hours != null;
    Widget day(String day) {
      final booked = [for (final v in visits ?? const <Json>[]) if (v.str('date') == day) v];
      final away = off.contains(day), working = !set || works.contains(weekdayOf(day)), now = day == today;
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Panel(
          padding: const EdgeInsets.all(12),
          selected: now,
          color: away || !working ? c.muted : null,
          child: Row(children: [
            SizedBox(
              width: 58,
              child: Column(children: [
                FittedBox(child: Text(t(shortWeekdayLabels[weekdayOf(day)]!), style: context.text.bodySmall)),
                Text('${dateOf(day).day}', style: context.text.titleLarge!.copyWith(height: 1.2)),
                FittedBox(child: Text(monthName(day, t.lang), style: context.text.bodySmall!.copyWith(fontSize: 11))),
              ]),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (away) IconLine(LucideIcons.calendarOff, t('Day off'), color: c.urgent, strong: true),
                if (!away && !working) Text(t('Not working'), style: context.text.bodySmall),
                for (final v in booked)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Material(
                      color: c.sand,
                      borderRadius: BorderRadius.circular(12),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => open(context, JobScreen(id: v.str('bookingId'))),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(v.str('title'), style: context.text.titleSmall),
                            Text('${t(timeSlotLabels[v.str('timeSlot')] ?? '')} · ${placeText(context, v)}', style: context.text.bodySmall!.copyWith(color: toneOf(context, Tone.warning).text)),
                          ]),
                        ),
                      ),
                    ),
                  ),
                if (booked.isEmpty && !away && working) Text(t(now ? 'Today' : 'Free#time'), style: context.text.bodySmall),
              ]),
            ),
          ]),
        ),
      );
    }

    final later = [for (final v in visits ?? const <Json>[]) if (v.str('date').compareTo(addDays(today, 13)) > 0) v];
    return [
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(t('Working days and hours'), style: context.text.titleMedium)),
            TextLink(t('Edit'), icon: LucideIcons.pencil, onTap: () => open(context, ScheduleForm(now: p), modal: true)),
          ]),
          if (!set) Padding(padding: const EdgeInsets.only(bottom: 8), child: Note(t('Set your working days and hours so customers only get visit times that suit you.'), tone: Tone.warning)),
          Row2(t('Working days'), works.isEmpty ? t('Not set') : works.length == 7 ? t('Every day') : daysText(t, works)),
          Row2(t('Working hours'), hours == null ? t('Not set') : t('{start} to {end}', {'start': formatHour(hours.str('start'), t.lang), 'end': formatHour(hours.str('end'), t.lang)})),
          Row2(t('Days off'), off.isEmpty ? t('None planned') : [for (final d in [...off]..sort()) formatShortDay(d, t.lang)].join(', ')),
        ]),
      ),
      SectionTitle(t('Next two weeks')),
      if (visits == null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Note(t("Your booked visits couldn't load. Refresh to try again."), tone: Tone.warning)),
      for (var i = 0; i < 14; i++) day(addDays(today, i)),
      if (later.isNotEmpty) ...[SectionTitle(t('Later visits')), for (final v in later) day(v.str('date'))],
    ];
  }
}

class ScheduleForm extends StatefulWidget {
  const ScheduleForm({super.key, required this.now});
  final Json now;
  @override
  State<ScheduleForm> createState() => _ScheduleFormState();
}

class _ScheduleFormState extends State<ScheduleForm> {
  late Set<String> _days = widget.now.strings('workingDays').toSet();
  late String _start = widget.now.child('workingHours')?.str('start') ?? '08:00', _end = widget.now.child('workingHours')?.str('end') ?? '17:00';
  late final Set<String> _off = widget.now.strings('unavailableDates').toSet();

  Future<String?> _time(String now) async {
    final parts = now.split(':').map(int.parse).toList();
    final picked = await showTimePicker(context: context, initialTime: TimeOfDay(hour: parts[0], minute: parts[1]));
    return picked == null ? null : '${two(picked.hour)}:${two(picked.minute)}';
  }

  Future<void> _addDay() async {
    final today = dateOf(colomboToday()), first = DateTime(today.year, today.month, today.day);
    final picked = await showDatePicker(context: context, initialDate: first, firstDate: first, lastDate: first.add(const Duration(days: 365)));
    if (picked != null) setState(() => _off.add(dayOf(picked)));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.app.t;
    Widget clock(String label, String value, ValueChanged<String> set, {String? error}) => Expanded(
          child: Labelled(
            label: label,
            error: error,
            bottom: 0,
            child: HandyButton(formatHour(value, t.lang), look: Look.outline, icon: LucideIcons.clock, onPressed: () async {
              final picked = await _time(value);
              if (picked != null) setState(() => set(picked));
            }),
          ),
        );
    return FormScreen(
      title: t('Working days and hours'),
      action: 'updateTechnicianSchedule',
      values: () => {'workingDays': [..._days], 'workingHours': {'start': _start, 'end': _end}, 'unavailableDates': [..._off]},
      submit: t('Save schedule'),
      done: t('Your schedule has been saved.'),
      fields: (context, error) => [
        ManyChips(label: t('Working days'), choices: [for (final d in weekdays) (value: d, label: t(weekdayLabels[d]!))], chosen: _days, error: error('workingDays'), onChanged: (v) => setState(() => _days = v)),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          clock(t('Start'), _start, (v) => _start = v, error: error('workingHours.start')),
          const SizedBox(width: 12),
          clock(t('Finish'), _end, (v) => _end = v, error: error('workingHours.end')),
        ]),
        Padding(padding: const EdgeInsets.only(top: 6, bottom: 20), child: Text(t('Visit times are morning (8–12), afternoon (12–4) and evening (4–8). You can offer a time that overlaps your hours.'), style: context.text.bodySmall)),
        Labelled(
          label: t('Days off'),
          hint: t("Holidays or days you can't take visits. Up to {MAX_TIME_OFF_DATES}.", {'MAX_TIME_OFF_DATES': 60}),
          error: error('unavailableDates'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final d in [..._off]..sort())
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Panel(
                  padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
                  radius: Corners.medium,
                  child: Row(children: [
                    Expanded(child: Text('${t(weekdayLabels[weekdayOf(d)]!)}, ${formatDay(d, t.lang)}', style: context.text.titleSmall)),
                    RoundButton(LucideIcons.x, label: t('Remove day off {date}', {'date': formatDay(d, t.lang)}), onPressed: () => setState(() => _off.remove(d))),
                  ]),
                ),
              ),
            HandyButton(t('Add a day off'), look: Look.soft, icon: LucideIcons.calendarOff, onPressed: _addDay),
          ]),
        ),
      ],
    );
  }
}
