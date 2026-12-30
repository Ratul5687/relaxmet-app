import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../data/remote_content.dart';

/// Palette taken from the approved "RelaxMet Doctor Consultation" reference:
/// light mint-white canvas, white cards, teal primary, navy ink and a green
/// presence dot. Kept local to the doctor section so the rest of the app is
/// untouched.
abstract final class DoctorColors {
  static const background = Color(0xFFF6F9F8);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceAlt = Color(0xFFEFF6F3);
  static const line = Color(0xFFE1EAE7);
  static const ink = Color(0xFF10243A);
  static const muted = Color(0xFF5F6B7A);
  static const teal = Color(0xFF0E6E5C);
  static const tealDeep = Color(0xFF0B4F45);
  static const tealSoft = Color(0xFFE7F2EE);
  static const online = Color(0xFF12A150);
  static const amber = Color(0xFFB4632A);
  static const amberSoft = Color(0xFFFDF4E8);
  static const danger = Color(0xFFB3261E);
  static const dangerSoft = Color(0xFFFCEDEC);
}

/// Short, human friendly day label used by the appointment list and the booking
/// date strip ("Today · 31 Dec").
String doctorDayLabel(DateTime value, bool bengali, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final date = value.toLocal();
  final sameDay =
      date.year == today.year &&
      date.month == today.month &&
      date.day == today.day;
  final label = shortDate(date, bengali);
  if (sameDay) return bengali ? 'আজ · $label' : 'Today · $label';
  final tomorrow = today.add(const Duration(days: 1));
  final isTomorrow =
      date.year == tomorrow.year &&
      date.month == tomorrow.month &&
      date.day == tomorrow.day;
  if (isTomorrow) return bengali ? 'আগামীকাল · $label' : 'Tomorrow · $label';
  return label;
}

String doctorWeekday(DateTime value, bool bengali) {
  const bn = ['সোম', 'মঙ্গল', 'বুধ', 'বৃহঃ', 'শুক্র', 'শনি', 'রবি'];
  const en = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  final index = value.toLocal().weekday - 1;
  return bengali ? bn[index] : en[index];
}

IconData doctorSpecialtyIcon(String label) {
  final value = label.toLowerCase();
  if (value.contains('heart') || value.contains('cardio') || value.contains('হার্ট')) {
    return Icons.favorite_rounded;
  }
  if (value.contains('neuro') || value.contains('brain') || value.contains('স্নায়ু')) {
    return Icons.psychology_rounded;
  }
  if (value.contains('skin') || value.contains('derma') || value.contains('ত্বক')) {
    return Icons.spa_rounded;
  }
  if (value.contains('mental') || value.contains('psych') || value.contains('মন')) {
    return Icons.self_improvement_rounded;
  }
  if (value.contains('child') || value.contains('pediat') || value.contains('শিশু')) {
    return Icons.child_care_rounded;
  }
  if (value.contains('gynec') || value.contains('obstet') || value.contains('স্ত্রী')) {
    return Icons.pregnant_woman_rounded;
  }
  if (value.contains('ortho') || value.contains('bone') || value.contains('হাড়')) {
    return Icons.accessibility_new_rounded;
  }
  if (value.contains('eye') || value.contains('চোখ')) return Icons.visibility_rounded;
  if (value.contains('dental') || value.contains('দাঁত')) return Icons.mood_rounded;
  if (value.contains('ent') || value.contains('কান')) return Icons.hearing_rounded;
  if (value.contains('gastro') || value.contains('পেট')) return Icons.lunch_dining_rounded;
  if (value.contains('diabet') || value.contains('endocrin') || value.contains('ডায়াবেটিস')) {
    return Icons.water_drop_rounded;
  }
  return Icons.medical_services_rounded;
}

/// Doctor photo with a deterministic initial fallback, so a missing image never
/// shows a broken box or a stock stranger's face.
class DoctorPhoto extends StatelessWidget {
  const DoctorPhoto({
    super.key,
    required this.photoUrl,
    required this.name,
    this.size = 56,
    this.radius = 18,
  });

  final String? photoUrl;
  final String name;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final url = photoUrl?.trim();
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: size,
        height: size,
        child: url == null || url.isEmpty
            ? _fallback()
            : Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _fallback(),
                loadingBuilder: (context, child, progress) =>
                    progress == null ? child : _fallback(),
              ),
      ),
    );
  }

  Widget _fallback() {
    final trimmed = name.trim();
    final initial = trimmed.isEmpty ? '?' : trimmed.substring(0, 1);
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [DoctorColors.tealSoft, Color(0xFFD9EDE7)],
        ),
      ),
      child: Center(
        child: Text(
          initial,
          style: TextStyle(
            fontSize: size * 0.42,
            fontWeight: FontWeight.w800,
            color: DoctorColors.tealDeep,
          ),
        ),
      ),
    );
  }
}

/// Green dot + honest presence label. A doctor without a published status shows
/// a neutral label instead of pretending to be online.
class OnlineIndicator extends StatelessWidget {
  const OnlineIndicator({
    super.key,
    required this.status,
    required this.bengali,
    this.compact = false,
  });

  final DoctorOnlineStatus status;
  final bool bengali;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      DoctorOnlineStatus.online => DoctorColors.online,
      DoctorOnlineStatus.busy => DoctorColors.amber,
      DoctorOnlineStatus.unavailable => DoctorColors.danger,
      _ => DoctorColors.muted,
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: compact ? 7 : 8,
          height: compact ? 7 : 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          status.label(bengali),
          style: TextStyle(
            fontSize: compact ? 10.5 : 11.5,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    );
  }
}

class VerifiedMark extends StatelessWidget {
  const VerifiedMark({super.key, this.size = 16});

  final double size;

  @override
  Widget build(BuildContext context) => Icon(
    Icons.verified_rounded,
    size: size,
    color: DoctorColors.teal,
  );
}

/// Small outlined pill used for credentials, methods and filters.
class DoctorPill extends StatelessWidget {
  const DoctorPill({
    super.key,
    required this.label,
    this.icon,
    this.color,
    this.background,
    this.onTap,
    this.selected = false,
    this.compact = false,
  });

  final String label;
  final IconData? icon;
  final Color? color;
  final Color? background;
  final VoidCallback? onTap;
  final bool selected;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final foreground = color ?? (selected ? DoctorColors.tealDeep : DoctorColors.muted);
    final fill = background ??
        (selected ? DoctorColors.tealSoft : DoctorColors.surface);
    final child = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: compact ? 13 : 15, color: foreground),
          const SizedBox(width: 6),
        ],
        Text(
          label,
          style: TextStyle(
            fontSize: compact ? 10.5 : 11.5,
            fontWeight: FontWeight.w700,
            color: foreground,
          ),
        ),
      ],
    );
    final decorated = Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 9 : 12,
        vertical: compact ? 5 : 7,
      ),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: selected ? DoctorColors.teal.withValues(alpha: 0.45) : DoctorColors.line,
        ),
      ),
      child: child,
    );
    if (onTap == null) return decorated;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: decorated,
    );
  }
}

class DoctorFee extends StatelessWidget {
  const DoctorFee({
    super.key,
    required this.fee,
    this.bengali = true,
    this.compact = false,
  });

  final String fee;
  final bool bengali;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          fee,
          style: TextStyle(
            fontSize: compact ? 14 : 16,
            fontWeight: FontWeight.w800,
            color: DoctorColors.ink,
          ),
        ),
        if (!compact) ...[
          const SizedBox(width: 4),
          Text(
            bengali ? '/ পরামর্শ' : '/ consultation',
            style: const TextStyle(fontSize: 10.5, color: DoctorColors.muted),
          ),
        ],
      ],
    );
  }
}

/// Teal informational note (used above the date/time pickers and the payment
/// step), mirroring the reference design's inline callouts.
class DoctorNote extends StatelessWidget {
  const DoctorNote({
    super.key,
    required this.text,
    this.tone = DoctorNoteTone.green,
    this.icon,
  });

  final String text;
  final DoctorNoteTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (background, foreground, defaultIcon) = switch (tone) {
      DoctorNoteTone.green => (
        DoctorColors.tealSoft,
        DoctorColors.tealDeep,
        Icons.check_circle_outline_rounded,
      ),
      DoctorNoteTone.amber => (
        DoctorColors.amberSoft,
        DoctorColors.amber,
        Icons.info_outline_rounded,
      ),
      DoctorNoteTone.danger => (
        DoctorColors.dangerSoft,
        DoctorColors.danger,
        Icons.error_outline_rounded,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon ?? defaultIcon, size: 17, color: foreground),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.45,
                color: foreground,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum DoctorNoteTone { green, amber, danger }

class DoctorSectionTitle extends StatelessWidget {
  const DoctorSectionTitle({
    super.key,
    required this.title,
    this.action,
    this.onAction,
  });

  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: DoctorColors.ink,
            ),
          ),
        ),
        if (action != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              foregroundColor: DoctorColors.teal,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              action!,
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
            ),
          ),
      ],
    );
  }
}

/// Status chip for the appointment list. Colours follow the workflow stage.
class AppointmentStatusChip extends StatelessWidget {
  const AppointmentStatusChip({
    super.key,
    required this.status,
    required this.bengali,
  });

  final String status;
  final bool bengali;

  @override
  Widget build(BuildContext context) {
    final group = appointmentGroupOf(status);
    final (background, foreground) = switch (group) {
      AppointmentGroup.paymentPending => (DoctorColors.amberSoft, DoctorColors.amber),
      AppointmentGroup.verification => (DoctorColors.tealSoft, DoctorColors.tealDeep),
      AppointmentGroup.waitingSchedule => (DoctorColors.surfaceAlt, DoctorColors.tealDeep),
      AppointmentGroup.confirmed => (DoctorColors.tealSoft, DoctorColors.online),
      AppointmentGroup.completed => (DoctorColors.surfaceAlt, DoctorColors.muted),
      AppointmentGroup.cancelled => (DoctorColors.dangerSoft, DoctorColors.danger),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        appointmentStatusLabel(status, bengali),
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: foreground,
        ),
      ),
    );
  }
}

/// Shared list row: photo, name, specialty, presence, fee and a compact action.
class DoctorListRow extends StatelessWidget {
  const DoctorListRow({
    super.key,
    required this.doctor,
    required this.bengali,
    required this.onOpen,
    this.trailingLabel,
    this.onAction,
  });

  final RemoteProfessional doctor;
  final bool bengali;
  final VoidCallback onOpen;
  final String? trailingLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: DoctorColors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: DoctorColors.line),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  DoctorPhoto(
                    photoUrl: doctor.photoUrl,
                    name: doctor.name(bengali),
                    size: 58,
                  ),
                  if (doctor.isOnline)
                    Positioned(
                      right: -1,
                      bottom: -1,
                      child: Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          color: DoctorColors.online,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            doctor.name(bengali),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: DoctorColors.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        const VerifiedMark(size: 14),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      doctor.specialty(bengali),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: DoctorColors.teal,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        OnlineIndicator(
                          status: doctor.onlineStatus,
                          bengali: bengali,
                          compact: true,
                        ),
                        if (doctor.experienceYears > 0) ...[
                          const SizedBox(width: 8),
                          Container(
                            width: 3,
                            height: 3,
                            decoration: const BoxDecoration(
                              color: DoctorColors.line,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            bengali
                                ? '${doctor.experienceYears}+ বছরের অভিজ্ঞতা'
                                : '${doctor.experienceYears}+ yrs exp',
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: DoctorColors.muted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  DoctorFee(fee: doctor.fee, bengali: bengali, compact: true),
                  const SizedBox(height: 7),
                  SizedBox(
                    height: 30,
                    child: FilledButton(
                      key: Key('doctor-row-book-${doctor.id}'),
                      onPressed: onAction,
                      style: FilledButton.styleFrom(
                        backgroundColor: DoctorColors.teal,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        minimumSize: const Size(0, 30),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(9),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      child: Text(
                        trailingLabel ??
                            (bengali ? 'বুক করুন' : 'Book'),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DoctorEmptyState extends StatelessWidget {
  const DoctorEmptyState({
    super.key,
    required this.title,
    required this.body,
    this.icon = Icons.medical_services_outlined,
    this.action,
  });

  final String title;
  final String body;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 26),
      decoration: BoxDecoration(
        color: DoctorColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: DoctorColors.line),
      ),
      child: Column(
        children: [
          Container(
            width: 70,
            height: 70,
            decoration: const BoxDecoration(
              color: DoctorColors.tealSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 30, color: DoctorColors.teal),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: DoctorColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            body,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              height: 1.55,
              color: DoctorColors.muted,
            ),
          ),
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    );
  }
}

class DoctorCardShell extends StatelessWidget {
  const DoctorCardShell({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: DoctorColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: DoctorColors.line),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A10243A),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Three little placeholder rows shown while the first snapshot arrives.
class DoctorSkeletonList extends StatelessWidget {
  const DoctorSkeletonList({super.key, this.rows = 3});

  final int rows;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var index = 0; index < rows; index++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              height: 86,
              decoration: BoxDecoration(
                color: DoctorColors.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: DoctorColors.line),
              ),
            ),
          ),
      ],
    );
  }
}
