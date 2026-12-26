import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../widgets/basics.dart' show Tone;

/// The website's names for what it stores. The English text is the key of its translation; test/words_test.dart checks each has one.

const modeLabels = {'urgent': 'Get Help Now', 'quote_visit': 'Technician Visit', 'quote_online': 'Quote Online'};
const modeDescriptions = {
  'urgent': 'Something is broken now. A nearby technician comes as soon as possible.',
  'quote_visit': 'A technician inspects the job in person, then sends a detailed quotation.',
  'quote_online': 'Share photos or videos and receive quotations without a visit.',
};
const modeIcons = {'urgent': LucideIcons.zap, 'quote_visit': LucideIcons.houseHeart, 'quote_online': LucideIcons.camera};

const urgencyLabels = {'emergency': 'Emergency', 'high': 'High', 'normal': 'Normal', 'low': 'Low'};
const urgencyDescriptions = {
  'emergency': 'Safety risk or damage happening right now',
  'high': 'Needs fixing within a day or two',
  'normal': 'Within the next week',
  'low': 'Planned work, no rush',
};
const urgencyTones = {'emergency': Tone.danger, 'high': Tone.urgent, 'normal': Tone.neutral, 'low': Tone.neutral};

const timeSlotLabels = {'morning': 'Morning (8am – 12pm)', 'afternoon': 'Afternoon (12pm – 4pm)', 'evening': 'Evening (4pm – 8pm)'};
const shortTimeSlotLabels = {'morning': 'Morning', 'afternoon': 'Afternoon', 'evening': 'Evening'};

const requestStatusLabels = {'open': 'Waiting for a technician', 'assigned': 'Technician assigned', 'cancelled': 'Cancelled', 'expired': 'Expired'};
const requestStatusTones = {'open': Tone.warning, 'assigned': Tone.success, 'cancelled': Tone.neutral, 'expired': Tone.neutral};

const bookingStatusLabels = {
  'technician_assigned': 'Technician assigned',
  'visit_scheduled': 'Visit confirmed',
  'en_route': 'Technician on the way',
  'inspecting': 'On site',
  'awaiting_customer_approval': 'Quotation awaiting approval',
  'quote_rejected': 'Revision requested',
  'confirmed': 'Job confirmed',
  'work_in_progress': 'Work in progress',
  'completion_requested': 'Completion to confirm',
  'completion_disputed': 'Problem reported',
  'completed': 'Completed',
  'cancelled': 'Cancelled',
};
const bookingStatusTones = {
  'technician_assigned': Tone.warning,
  'visit_scheduled': Tone.brand,
  'en_route': Tone.info,
  'inspecting': Tone.info,
  'awaiting_customer_approval': Tone.warning,
  'quote_rejected': Tone.warning,
  'confirmed': Tone.brand,
  'work_in_progress': Tone.info,
  'completion_requested': Tone.warning,
  'completion_disputed': Tone.danger,
  'completed': Tone.success,
  'cancelled': Tone.neutral,
};

const quotationStatusLabels = {
  'submitted': 'Awaiting decision',
  'accepted': 'Accepted',
  'revision_requested': 'Revision requested',
  'rejected': 'Rejected',
  'not_selected': 'Not selected',
  'withdrawn': 'Withdrawn',
  'superseded': 'Replaced by a newer version',
  'expired': 'Expired',
};
const quotationStatusTones = {'submitted': Tone.warning, 'accepted': Tone.success, 'revision_requested': Tone.warning, 'rejected': Tone.danger};
const lineKindLabels = {'labour': 'Labour', 'materials': 'Materials', 'additional': 'Additional charge'};

const completionStatusLabels = {'waiting': 'Waiting for the customer', 'accepted': 'Confirmed', 'disputed': 'Problem reported', 'withdrawn': 'Taken back by the technician', 'closed': 'Closed'};
const rescheduleStatusLabels = {'pending': 'Waiting for a reply', 'approved': 'Approved', 'declined': 'Declined', 'withdrawn': 'Withdrawn', 'closed': 'No longer applies'};

const accountStatusLabels = {'awaiting_completion': 'Job in progress', 'due': 'Payment due', 'paid': 'Paid in full', 'refund_due': 'Refund owed', 'void': 'Nothing owed'};
const accountStatusTones = {'due': Tone.urgent, 'paid': Tone.success, 'refund_due': Tone.warning};
const purposeLabels = {'visit_fee': 'Visit / inspection fee', 'final_balance': 'Final balance'};
const attemptStatusLabels = {
  'pending': 'Waiting for confirmation',
  'successful': 'Paid',
  'failed': 'Failed',
  'cancelled': 'Cancelled',
  'partially_refunded': 'Partly refunded',
  'refunded': 'Refunded',
  'charged_back': 'Reversed by the bank',
};
const attemptStatusTones = {'pending': Tone.warning, 'successful': Tone.success, 'failed': Tone.danger, 'charged_back': Tone.danger};
const refundStatusLabels = {'requested': 'Requested', 'processing': 'Being processed', 'needs_review': 'Needs checking', 'completed': 'Refunded', 'failed': 'Failed', 'rejected': 'Declined'};
const ledgerLabels = {
  'online_payment': 'Online payment',
  'cash_payment': 'Cash payment',
  'refund': 'Refund',
  'chargeback': 'Payment reversed by the bank',
  'cash_disputed': 'Cash payment not confirmed',
  'adjustment': 'Price reduced by Handy Ceylon',
  'settlement': 'Settled with the technician',
};
const settlementLabels = {'not_ready': 'Not ready', 'commission_unset': 'Commission not set', 'pending': 'Pending settlement', 'settled': 'Settled'};
const settlementTones = {'pending': Tone.warning, 'settled': Tone.success};

const cancellationReasons = {
  'no_longer_needed': 'I no longer need this',
  'found_someone_else': 'I found someone else',
  'wrong_details': 'I entered the wrong details',
  'other': 'Another reason',
};
const cancellationLabels = {...cancellationReasons, 'booking_cancelled': 'The job was cancelled', 'handy_ceylon': 'Cancelled by Handy Ceylon'};

const conversationReports = {
  'abusive': 'Abusive or threatening messages',
  'scam': 'Scam or dishonest behaviour',
  'off_platform': 'Asked to pay or deal outside Handy Ceylon',
  'spam': 'Spam or unrelated messages',
  'privacy': 'Misused my personal details',
  'other': 'Something else',
};
const reviewReports = {
  'abusive': 'Abusive or threatening',
  'fake': 'Dishonest or not about a real experience',
  'wrong_job': 'About a different job or person',
  'privacy': 'Shares personal details',
  'spam': 'Spam or advertising',
  'other': 'Something else',
};
const ratingLabels = {1: 'Poor', 2: 'Fair', 3: 'Good', 4: 'Very good', 5: 'Excellent'};

const supportCategories = {
  'booking': 'The booking or visit',
  'work': 'The work or its quality',
  'payment': 'A payment, charge or refund',
  'technician': "The technician's behaviour",
  'other': 'Something else',
};
const caseStatusLabels = {'open': 'Received', 'investigating': 'Being looked into', 'waiting_for_customer': 'Waiting for the customer', 'resolved': 'Resolved'};
const caseStatusTones = {'open': Tone.brand, 'investigating': Tone.info, 'waiting_for_customer': Tone.warning, 'resolved': Tone.success};
const caseResolutions = {
  'refunded': 'Refunded',
  'price_reduced': 'Price reduced',
  'put_right': 'The technician put it right',
  'advice': 'Answered',
  'no_action': 'No action needed',
  'customer_confirmed': 'The customer confirmed the job',
  'job_completed': 'Handy Ceylon decided the job is complete',
  'job_cancelled': 'The job was cancelled',
  'withdrawn': 'Withdrawn by the customer',
};

const applicationStatusLabels = {'pending': 'Pending review', 'under_review': 'Under review', 'info_requested': 'Documents requested', 'approved': 'Approved', 'rejected': 'Not approved'};
const applicationStatusTones = {'pending': Tone.warning, 'under_review': Tone.info, 'info_requested': Tone.urgent, 'approved': Tone.success, 'rejected': Tone.danger};
const languageLabels = {'sinhala': 'Sinhala', 'tamil': 'Tamil', 'english': 'English'};
const weekdayLabels = {'mon': 'Monday', 'tue': 'Tuesday', 'wed': 'Wednesday', 'thu': 'Thursday', 'fri': 'Friday', 'sat': 'Saturday', 'sun': 'Sunday'};
const shortWeekdayLabels = {'mon': 'Mon', 'tue': 'Tue', 'wed': 'Wed', 'thu': 'Thu', 'fri': 'Fri', 'sat': 'Sat', 'sun': 'Sun'};

/// Sri Lanka's 25 administrative districts.
const districts = [
  'Ampara', 'Anuradhapura', 'Badulla', 'Batticaloa', 'Colombo', 'Galle', 'Gampaha', 'Hambantota', 'Jaffna', 'Kalutara', 'Kandy', 'Kegalle', 'Kilinochchi',
  'Kurunegala', 'Mannar', 'Matale', 'Matara', 'Monaragala', 'Mullaitivu', 'Nuwara Eliya', 'Polonnaruwa', 'Puttalam', 'Ratnapura', 'Trincomalee', 'Vavuniya',
];

/// Every list above, for the test that checks translations.
const allLabels = <Map<Object, String>>[
  modeLabels, modeDescriptions, urgencyLabels, urgencyDescriptions, timeSlotLabels, shortTimeSlotLabels, requestStatusLabels, bookingStatusLabels, quotationStatusLabels,
  lineKindLabels, completionStatusLabels, rescheduleStatusLabels, accountStatusLabels, purposeLabels, attemptStatusLabels, refundStatusLabels, ledgerLabels, settlementLabels,
  cancellationLabels, conversationReports, reviewReports, ratingLabels, supportCategories, caseStatusLabels, caseResolutions, applicationStatusLabels, languageLabels, weekdayLabels, shortWeekdayLabels,
];

/// The icons a service category can have (features/catalogue/icons.tsx).
IconData categoryIcon(String? name) => switch (name) {
      'air-vent' => LucideIcons.airVent,
      'blinds' => LucideIcons.blinds,
      'brick-wall' => LucideIcons.brickWall,
      'bug-off' => LucideIcons.bugOff,
      'car' => LucideIcons.car,
      'cctv' => LucideIcons.cctv,
      'cog' => LucideIcons.cog,
      'door-closed' => LucideIcons.doorClosed,
      'drafting-compass' => LucideIcons.draftingCompass,
      'droplets' => LucideIcons.droplets,
      'flame' => LucideIcons.flame,
      'grid-2x2' => LucideIcons.grid2x2,
      'hammer' => LucideIcons.hammer,
      'hard-hat' => LucideIcons.hardHat,
      'lamp-ceiling' => LucideIcons.lampCeiling,
      'layers' => LucideIcons.layers,
      'mountain' => LucideIcons.mountain,
      'paint-roller' => LucideIcons.paintRoller,
      'pickaxe' => LucideIcons.pickaxe,
      'plug-zap' => LucideIcons.plugZap,
      'rocking-chair' => LucideIcons.rockingChair,
      'shovel' => LucideIcons.shovel,
      'sofa' => LucideIcons.sofa,
      'solar-panel' => LucideIcons.solarPanel,
      'sparkles' => LucideIcons.sparkles,
      'sprout' => LucideIcons.sprout,
      'steering-wheel' => LucideIcons.steeringWheel,
      'toilet' => LucideIcons.toilet,
      'toolbox' => LucideIcons.toolbox,
      'trees' => LucideIcons.trees,
      'truck' => LucideIcons.truck,
      'washing-machine' => LucideIcons.washingMachine,
      _ => LucideIcons.wrench,
    };
