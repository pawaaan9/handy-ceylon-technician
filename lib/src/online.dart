import 'package:flutter/material.dart';
import 'package:handy_core/handy_core.dart';

/// Being available for urgent jobs, on the coloured top of a page.
class OnlineSwitch extends StatefulWidget {
  const OnlineSwitch({super.key, required this.online, required this.suspended, this.short = false});
  final bool online, suspended;

  /// One line, without what it means.
  final bool short;
  @override
  State<OnlineSwitch> createState() => _OnlineSwitchState();
}

class _OnlineSwitchState extends State<OnlineSwitch> {
  /// What was asked for, until the website has answered.
  bool? _asked;

  @override
  void didUpdateWidget(OnlineSwitch old) {
    super.didUpdateWidget(old);
    if (old.online != widget.online) _asked = null;
  }

  Future<void> _turn(bool on) async {
    setState(() => _asked = on);
    final answer = await perform(context, 'setAvailability', {'availability': on ? 'online' : 'offline'});
    if (!answer.ok && mounted) setState(() => _asked = null);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, on = _asked ?? widget.online, off = widget.suspended;
    return MergeSemantics(
      child: Material(
        color: on ? Colors.white : Colors.white.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(Corners.large),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: off ? null : () => _turn(!on),
          child: Padding(
            padding: EdgeInsets.fromLTRB(18, widget.short ? 7 : 13, 14, widget.short ? 7 : 13),
            child: Row(children: [
              Container(width: 11, height: 11, decoration: BoxDecoration(color: on ? HandyColors.light.success : Colors.white54, shape: BoxShape.circle)),
              const SizedBox(width: 13),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(context.t(on ? "You're online for urgent jobs" : "You're offline"), style: context.text.titleMedium!.copyWith(color: on ? HandyColors.light.foreground : Colors.white)),
                  if (!widget.short)
                    Text(
                      context.t(off ? "You're offline while your account is suspended." : on ? 'Online means you can take Get Help Now jobs right now.' : 'Go online to accept urgent requests.'),
                      style: context.text.bodySmall!.copyWith(color: on ? HandyColors.light.mutedForeground : Colors.white.withValues(alpha: 0.85)),
                    ),
                ]),
              ),
              const SizedBox(width: 12),
              Switch.adaptive(value: on, onChanged: off ? null : _turn, activeTrackColor: HandyColors.light.primary, inactiveTrackColor: Colors.white24, inactiveThumbColor: Colors.white, trackOutlineColor: WidgetStatePropertyAll(on ? c.primary : Colors.white38)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Why jobs are paused.
class SuspendedNote extends StatelessWidget {
  const SuspendedNote({super.key, required this.profile});
  final Json profile;

  @override
  Widget build(BuildContext context) {
    final t = context.app.t, s = profile.child('suspension'), at = s?.time('at');
    if (profile.str('verificationStatus') != 'suspended') return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Note(
        [
          if (s?.maybe('reason') != null) '“${s!.str('reason')}”',
          t("While suspended you can't see new requests, respond to them, or move jobs forward. You can still cancel jobs and update your profile. Contact Handy Ceylon support to resolve it."),
        ].join('\n\n'),
        title: at == null ? t('Suspended') : '${t('Suspended')} ${t('since {at}', {'at': formatDate(at, t.lang)})}',
        tone: Tone.danger,
        icon: LucideIcons.shieldAlert,
      ),
    );
  }
}
