import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../../dashboards/widgets/company_admin_drawer.dart';
import '../../auth/login/login_screen.dart';
import '../../services/api_service.dart';
import '../../services/app_toast.dart';
import '../../services/realtime_location_service.dart';
import '../../users/models/user_model.dart';
import '../../projects/models/project_model.dart';
import 'widgets/gps_radar_display_widget.dart';
import 'toolbox_meeting_record_view.dart';
import 'toolbox_meeting_pdf_service.dart';
import 'widgets/conducted_meetings_tab.dart';
import 'widgets/pre_meeting_checklist_drawer.dart';
import 'worker/signature_pad.dart';
import 'widgets/location_picker_map_modal.dart';
import 'admin/admin_toolbox_service.dart' show AdminToolboxService;

class ToolboxMeetingView extends StatefulWidget {
  final Map<String, dynamic>? user;
  final String? meetingId;
  final VoidCallback? onBack;
  final VoidCallback? onMenuPressed;
  final ValueChanged<String>? onItemSelected;

  const ToolboxMeetingView({
    super.key,
    this.user,
    this.meetingId,
    this.onBack,
    this.onMenuPressed,
    this.onItemSelected,
  });

  @override
  State<ToolboxMeetingView> createState() => _ToolboxMeetingViewState();
}

class _MeetingTypeItem {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String duration;
  final Color durationBg;
  final Color durationColor;
  final String minAttendees;

  const _MeetingTypeItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.duration,
    required this.durationBg,
    required this.durationColor,
    required this.minAttendees,
  });
}

class MandatoryReminderItem {
  String id;
  String title;
  String status; // 'Y', 'N', 'NA', or ''
  final TextEditingController remarksController;
  final TextEditingController correctiveActionController;

  MandatoryReminderItem({
    required this.id,
    required this.title,
    this.status = '',
    String remarks = '',
    String correctiveAction = '',
  })  : remarksController = TextEditingController(text: remarks),
        correctiveActionController = TextEditingController(text: correctiveAction);

  void dispose() {
    remarksController.dispose();
    correctiveActionController.dispose();
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'status': status,
    'remarks': remarksController.text.trim(),
    'corrective_action': correctiveActionController.text.trim(),
  };

  factory MandatoryReminderItem.fromJson(Map<String, dynamic> json) {
    return MandatoryReminderItem(
      id: json['id']?.toString() ?? 'mr_${DateTime.now().microsecondsSinceEpoch}',
      title: json['title']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      remarks: json['remarks']?.toString() ?? '',
      correctiveAction: (json['corrective_action'] ?? json['correctiveAction'])?.toString() ?? '',
    );
  }
}

typedef _RadarWorkerItem = RadarWorkerData;

class _ToolboxMeetingViewState extends State<ToolboxMeetingView>
    with SingleTickerProviderStateMixin {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  // Current Stepper tab (0=Setup, 1=Radar, 2=Invite, 3=Ack, 4=Brief, 5=Att., 6=Sign, 7=Conducted)
  int _currentTabIndex = 0;

  // Answers from the pre-meeting checklist drawer opened by the Setup "Next" button
  final PreMeetingChecklistData _preMeetingChecklist = PreMeetingChecklistData();
  final List<String> _tabs = const [
    'Setup',
    'Radar',
    'Invite',
    'Ack',
    'Brief',
    'Att.',
    'Sign',
    'Conducted'
  ];

  // Form states
  DateTime _selectedDate = DateTime.now();
  TimeOfDay _selectedTime = TimeOfDay.now();
  String _selectedShift = 'Morning'; // 'Morning', 'Afternoon', 'Night'
  final TextEditingController _locationController = TextEditingController();
  // Filled with the signed-in user's name in initState
  final TextEditingController _chairpersonController = TextEditingController();
  String? _selectedConductorRole;
  final TextEditingController _projectController = TextEditingController();
  final TextEditingController _siteController = TextEditingController();
  final TextEditingController _tbmNoController = TextEditingController();
  final TextEditingController _contractorController = TextEditingController();
  final TextEditingController _subcontractorController = TextEditingController();
  final Set<String> _selectedSubcontractors = {};
  final List<String> _customSubcontractors = [];
  String? _selectedProjectId;
  String? _selectedSiteId;
  List<ProjectSiteItem> _sitesForSelectedProject = [];
  bool _isLoadingSites = false;
  // Briefing content shown to invited workers (one hazard / PPE item per line)
  final TextEditingController _topicsController = TextEditingController();
  final TextEditingController _hazardsController = TextEditingController();
  final TextEditingController _ppeController = TextEditingController();
  double? _pickedLatitude;
  double? _pickedLongitude;
  bool _isLocatingGps = false;
  String _selectedRadius = '100m'; // '25m', '50m', '100m', '150m', '200m'

  int? _selectedMeetingTypeIndex;
  bool _isMeetingTypesExpanded = false;
  final List<MandatoryReminderItem> _mandatoryReminders = [];
  final TextEditingController _drinkingWaterController = TextEditingController();
  final TextEditingController _restAreaController = TextEditingController();
  final TextEditingController _firstAidBoxController = TextEditingController();
  final TextEditingController _nearestAedController = TextEditingController();
  final TextEditingController _assemblyPointController = TextEditingController();

  static final List<String> _defaultReminderTitles = [
    'Medical fitness',
    'Physical & mental fitness',
    'PPE compliance',
    'Workplace hazard checking',
    'Tools & equipment safety',
    'Emergency exits & first-aid availability',
    'Hazard awareness',
  ];

  void _initMandatoryReminders() {
    ApiService.fetchReminderTemplates().then((templates) {
      if (!mounted) return;
      setState(() {
        if (_mandatoryReminders.isEmpty) {
          if (templates.isNotEmpty) {
            for (final t in templates) {
              final id = t['id']?.toString() ?? 'mr_${_mandatoryReminders.length + 1}';
              final title = t['title']?.toString() ?? '';
              if (title.isNotEmpty) {
                _mandatoryReminders.add(MandatoryReminderItem(id: id, title: title));
              }
            }
          } else {
            for (int i = 0; i < _defaultReminderTitles.length; i++) {
              _mandatoryReminders.add(MandatoryReminderItem(
                id: 'mr_${i + 1}',
                title: _defaultReminderTitles[i],
              ));
            }
          }
        }
      });
    }).catchError((_) {
      if (!mounted) return;
      setState(() {
        if (_mandatoryReminders.isEmpty) {
          for (int i = 0; i < _defaultReminderTitles.length; i++) {
            _mandatoryReminders.add(MandatoryReminderItem(
              id: 'mr_${i + 1}',
              title: _defaultReminderTitles[i],
            ));
          }
        }
      });
    });
  }
  bool _isSaving = false;
  String? _savedMeetingId;
  Map<String, dynamic>? _loadedMeetingData;
  bool _isMeetingCompleted = false;
  /// Supervisor's digital signature (PNG data URL), taken at Complete Meeting
  String _supervisorSignature = '';

  /// TBM No in order (TBM-1, TBM-2, ...). The server gives the number when the
  /// meeting is saved; before that the field shows the next number as a preview.
  String get _meetingReferenceCode {
    final tbm = _tbmNoController.text.trim();
    return tbm.isNotEmpty ? tbm : 'TBM (given on save)';
  }

  /// Shows the next TBM number for a new, not yet saved meeting.
  Future<void> _loadNextTbmNo() async {
    final next = await AdminToolboxService.fetchNextTbmNo();
    if (next == null) {
      // Usually the backend is old / not restarted: GET /toolbox-meetings/next-tbm-no missing
      debugPrint('[ToolboxMeetingView] Could not load next TBM No from ${ApiService.baseUrl}');
    }
    if (!mounted || next == null) return;
    if (_savedMeetingId != null && _savedMeetingId!.isNotEmpty) return;
    setState(() => _tbmNoController.text = next);
  }
  bool _isLoadingMeeting = false;
  final Map<String, Map<String, dynamic>> _attendeeDetailsMap = {};
  bool _isGeneratingBriefing = false;
  Map<String, dynamic>? _generatedBriefing;
  final Set<String> _discussedTopics = {};
  int? _expandedBriefingTopicIndex = 0;
  final Map<String, List<String>> _topicAiTalkingPoints = {};
  final Map<String, String> _workerAttendanceMap = {};
  final Map<String, String> _workerSignaturesMap = {};

  int? _expandedMeetingTypeIndex;
  final TextEditingController _customTopicInputController = TextEditingController();

  final Map<String, List<String>> _meetingTypeTopics = {
    'General Toolbox Meeting': [
      'Daily Pre-Task Safety Briefing',
      'Personal Protective Equipment (PPE) Compliance',
      'Slip, Trip & Fall Hazards on Site',
      'Manual Handling & Ergonomics',
      'Hand & Power Tool Safety Inspection',
      'Site Housekeeping & Waste Disposal',
    ],
    'Mass Toolbox Meeting': [
      'Site-Wide Safety Rules & Zone Access',
      'Working at Height & Fall Protection Requirements',
      'Heavy Machinery & Vehicle Traffic Management',
      'Electrical Safety & Cable Routing',
      'Emergency Evacuation Drill & Assembly Points',
      'Heat Stress Prevention & Hydration Protocols',
    ],
    'Weekly Safety Meeting': [
      'Upcoming High-Risk Work & Permitted Activities',
      'Weekly Incident & Near-Miss Review',
      'Scaffold Safety Inspection & Green Tagging',
      'Excavation Safety & Shoring Inspection',
      'Lifting Operations & Rigging Plan Review',
      'Environmental Controls & Chemical Handling',
    ],
    'Monthly Safety Review': [
      'Monthly Safety KPI & Trend Analysis',
      'Subcontractor Safety Compliance Evaluation',
      'Audit Findings & Corrective Action Tracking',
      'Worker Safety Commendations & Rewards',
      'Risk Assessment (RA) & Method Statement Review',
      'Emergency Response & First Aid Readiness',
    ],
    'Incident Review Meeting': [
      'Incident Timeline & Event Sequence Review',
      'Root Cause Analysis (5-Whys / Fishbone)',
      'Immediate Containment & Safety Stand-Down',
      'Corrective & Preventive Action Plan (CAPA)',
      'Witness Statements & Evidence Documentation',
      'Site Policy & SOP Updates',
    ],
    'Pre-Project Safety Kickoff': [
      'Project Safety Charter & Core Objectives',
      'Site Specific Safety Plan (SSSP) Orientation',
      'High-Risk Operations Identification',
      'Emergency Response Plan & Emergency Contacts',
      'Worker Induction & Safety Passport Verification',
      'Environmental, Health & Safety (EHS) Compliance',
    ],
    'Emergency Debrief': [
      'Emergency Event Summary & Alarm Activation',
      'Evacuation Response Time & Headcount Verification',
      'First Aid & Medical Emergency Response Assessment',
      'Communication Protocols & Channel Efficiency',
      'Equipment & Facility Performance Evaluation',
      'Action Items for Emergency Preparedness Improvement',
    ],
  };

  final Map<String, List<String>> _customTopics = {};
  final Map<String, Set<String>> _selectedTopicsByMeetingType = {};

  List<String> _getTopicsForType(String type) {
    final defaults = _meetingTypeTopics[type] ?? [
      'General Site Safety Briefing',
      'PPE Compliance Check',
      'Hazard Identification & Control',
    ];
    final customs = _customTopics[type] ?? [];
    return [...defaults, ...customs];
  }

  Set<String> _getSelectedTopicsForType(String type) {
    if (!_selectedTopicsByMeetingType.containsKey(type)) {
      final all = _getTopicsForType(type);
      _selectedTopicsByMeetingType[type] = all.take(3).toSet();
    }
    return _selectedTopicsByMeetingType[type]!;
  }

  void _toggleTopic(String type, String topic) {
    final selected = _getSelectedTopicsForType(type);
    setState(() {
      if (selected.contains(topic)) {
        selected.remove(topic);
      } else {
        selected.add(topic);
      }
      _syncTopicsController();
    });
  }

  void _toggleSelectAllTopics(String type) {
    final all = _getTopicsForType(type);
    final selected = _getSelectedTopicsForType(type);
    setState(() {
      if (selected.length == all.length) {
        selected.clear();
      } else {
        selected.clear();
        selected.addAll(all);
      }
      _syncTopicsController();
    });
  }

  void _addCustomTopic(String type) {
    final text = _customTopicInputController.text.trim();
    if (text.isEmpty) return;

    setState(() {
      if (!_customTopics.containsKey(type)) {
        _customTopics[type] = [];
      }
      if (!_customTopics[type]!.contains(text)) {
        _customTopics[type]!.add(text);
      }
      _getSelectedTopicsForType(type).add(text);
      _customTopicInputController.clear();
      _syncTopicsController();
    });
  }

  void _deleteTopic(String type, String topic) {
    setState(() {
      if (_selectedTopicsByMeetingType.containsKey(type)) {
        _selectedTopicsByMeetingType[type]!.remove(topic);
      }
      if (_customTopics.containsKey(type)) {
        _customTopics[type]!.remove(topic);
      }
      if (_meetingTypeTopics.containsKey(type)) {
        _meetingTypeTopics[type]!.remove(topic);
      }
      _syncTopicsController();
    });
  }

  void _syncTopicsController() {
    if (_selectedMeetingTypeIndex == null) {
      _topicsController.text = '';
      return;
    }
    final activeType = _meetingTypes[_selectedMeetingTypeIndex!].title;
    final selected = _getSelectedTopicsForType(activeType);
    _topicsController.text = selected.join('\n');
  }

  Future<void> _handleGenerateBriefing() async {
    if (_selectedMeetingTypeIndex == null) return;
    final activeType = _meetingTypes[_selectedMeetingTypeIndex!].title;
    final selectedTopics = _getSelectedTopicsForType(activeType).toList();

    setState(() => _isGeneratingBriefing = true);
    try {
      final res = await ApiService.generateToolboxBriefing(
        meetingType: activeType,
        topics: selectedTopics,
        location: _locationController.text.trim(),
        shift: _selectedShift,
        chairpersonName: _chairpersonController.text.trim(),
      ).timeout(const Duration(seconds: 30), onTimeout: () => null);

      if (mounted) {
        setState(() {
          _isGeneratingBriefing = false;
          _generatedBriefing = res ?? {'status': 'ready', 'source': 'dynamic_engine'};

          if (res != null && res['topics_briefing'] is List) {
            for (final tb in res['topics_briefing']) {
              if (tb is Map && tb['topic'] != null && tb['points'] is List) {
                _topicAiTalkingPoints[tb['topic'].toString()] = List<String>.from(tb['points']);
              }
            }
          }

          for (final t in selectedTopics) {
            if (!_topicAiTalkingPoints.containsKey(t) || _topicAiTalkingPoints[t]!.isEmpty) {
              _topicAiTalkingPoints[t] = _getAiTalkingPointsForTopic(t);
            }
          }

          _expandedBriefingTopicIndex = 0;

          if (res != null) {
            if (res['critical_hazards'] is List) {
              final hList = List<String>.from(res['critical_hazards']);
              _hazardsController.text = hList.join('\n');
            }
            if (res['ppe_required'] is List) {
              final pList = List<String>.from(res['ppe_required']);
              _ppeController.text = pList.join('\n');
            }
          }
        });

        if (_savedMeetingId != null && _savedMeetingId!.isNotEmpty) {
          ApiService.updateToolboxMeeting(_savedMeetingId!, {
            'hazards': _linesOf(_hazardsController),
            'ppe_required': _linesOf(_ppeController),
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isGeneratingBriefing = false;
          _generatedBriefing = {'status': 'ready', 'source': 'dynamic_engine'};
          for (final t in selectedTopics) {
            _topicAiTalkingPoints[t] = _getAiTalkingPointsForTopic(t);
          }
          _expandedBriefingTopicIndex = 0;
        });
      }
    }
  }

  void _toggleTopicDiscussed(String topic, List<String> selectedTopics) {
    setState(() {
      if (_discussedTopics.contains(topic)) {
        _discussedTopics.remove(topic);
      } else {
        _discussedTopics.add(topic);
        final currentIdx = selectedTopics.indexOf(topic);
        if (currentIdx != -1 && currentIdx + 1 < selectedTopics.length) {
          _expandedBriefingTopicIndex = currentIdx + 1;
        }
      }
    });
    if (_savedMeetingId != null && _savedMeetingId!.isNotEmpty) {
      ApiService.updateToolboxMeeting(_savedMeetingId!, {
        'discussed_topics': _discussedTopics.toList(),
      });
    }
  }

  void _markWorkerAttendance(String workerId, String status) {
    final worker = _confirmedInviteWorkers.where((w) => w.id == workerId).firstOrNull;
    if (worker != null && !_hasAcknowledged(worker)) {
      // Not acknowledged = Absent; cannot be marked Present
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFFEF4444),
          content: Text(
            '${worker.name} has not acknowledged the invite, so they are marked Absent.',
            style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.w600),
          ),
        ),
      );
      return;
    }
    setState(() {
      if (_workerAttendanceMap[workerId] == status) {
        _workerAttendanceMap.remove(workerId);
      } else {
        _workerAttendanceMap[workerId] = status;
      }
    });

    if (_savedMeetingId != null && _savedMeetingId!.isNotEmpty) {
      ApiService.updateToolboxAttendance(_savedMeetingId!, {workerId: _workerAttendanceMap[workerId] ?? ''});
    }
  }

  IconData _getTopicIcon(String topic) {
    final t = topic.toLowerCase();
    if (t.contains('kpi') || t.contains('analytics') || t.contains('performance')) {
      return Icons.bar_chart_rounded;
    }
    if (t.contains('near-miss') || t.contains('incident') || t.contains('hazard')) {
      return Icons.warning_amber_rounded;
    }
    if (t.contains('upcoming') || t.contains('high-risk') || t.contains('plan') || t.contains('kickoff')) {
      return Icons.calendar_month_rounded;
    }
    if (t.contains('ppe') || t.contains('protective') || t.contains('equipment')) {
      return Icons.security_rounded;
    }
    if (t.contains('height') || t.contains('fall') || t.contains('scaffold')) {
      return Icons.nordic_walking_rounded;
    }
    if (t.contains('slip') || t.contains('trip') || t.contains('walkway')) {
      return Icons.do_not_step_rounded;
    }
    if (t.contains('tool') || t.contains('machine') || t.contains('power')) {
      return Icons.build_rounded;
    }
    if (t.contains('emergency') || t.contains('alarm') || t.contains('debrief')) {
      return Icons.notifications_active_rounded;
    }
    if (t.contains('housekeeping') || t.contains('waste')) {
      return Icons.cleaning_services_rounded;
    }
    return Icons.campaign_rounded;
  }

  Color _getTopicIconColor(String topic) {
    final t = topic.toLowerCase();
    if (t.contains('kpi')) return const Color(0xFF8B5CF6);
    if (t.contains('incident') || t.contains('near-miss')) return const Color(0xFFF59E0B);
    if (t.contains('high-risk') || t.contains('upcoming')) return const Color(0xFF3B82F6);
    if (t.contains('ppe')) return const Color(0xFF10B981);
    if (t.contains('fall') || t.contains('height')) return const Color(0xFFEF4444);
    if (t.contains('slip') || t.contains('trip')) return const Color(0xFFF97316);
    return const Color(0xFF2563EB);
  }

  Color _getTopicIconBg(String topic) {
    final t = topic.toLowerCase();
    if (t.contains('kpi')) return const Color(0xFFF5F3FF);
    if (t.contains('incident') || t.contains('near-miss')) return const Color(0xFFFFFBEB);
    if (t.contains('high-risk') || t.contains('upcoming')) return const Color(0xFFEFF6FF);
    if (t.contains('ppe')) return const Color(0xFFECFDF5);
    if (t.contains('fall') || t.contains('height')) return const Color(0xFFFEF2F2);
    if (t.contains('slip') || t.contains('trip')) return const Color(0xFFFFF7ED);
    return const Color(0xFFEFF6FF);
  }

  List<String> _getAiTalkingPointsForTopic(String topic) {
    final t = topic.toLowerCase();

    if (t.contains('kpi') || t.contains('safety kpi review') || t.contains('kpi review')) {
      return [
        'No LTI: 43 consecutive days — approaching 50-day milestone. Commend team.',
        'Near-miss count up to 3 this month (vs 1 last month) — concentrated in hot work. Investigate causes.',
        'PPE compliance dropped 3% — supervisors to increase daily spot checks this week.',
      ];
    }
    if (t.contains('pre-task') || t.contains('daily pre-task')) {
      return [
        'Confirm daily work scope, active permit zone boundaries, and individual crew assignments.',
        'Enforce buddy system across all crews and inspect emergency egress paths.',
        'Every worker has absolute authority to invoke Stop Work Order if hazards arise.',
      ];
    }
    if (t.contains('ppe') || t.contains('protective equipment')) {
      return [
        'Mandatory 100% pre-shift inspection of safety helmets, chin straps, and steel-toe boots.',
        'High-vis vests must remain zipped and clean for 360° site machinery visibility.',
        'Task-specific PPE required: cut-resistant gloves for handling, safety goggles for drilling.',
      ];
    }
    if (t.contains('slip') || t.contains('trip') || t.contains('fall hazard')) {
      return [
        'Elevate all extension cables and welding leads minimum 2.1m using non-conductive hooks.',
        'Inspect transitional ramps, wet concrete zones, and scaffold floorboards for slip risks.',
        'Maintain 5S housekeeping: immediately stack offcuts and clear designated walkway routes.',
      ];
    }
    if (t.contains('incident') || t.contains('near-miss')) {
      return [
        "Debrief yesterday's near-miss: unanchored timber board fell from Level 4 scaffolding.",
        'Reinforce perimeter toe-board installation and double-check all toe-boards on working platforms.',
        'All dropped-object incidents must be reported to safety officer immediately without penalty.',
      ];
    }
    if (t.contains('high-risk') || t.contains('upcoming')) {
      return [
        'Mobile crane tandem lifting scheduled between 10:00 and 13:00 at Gridline C-4.',
        'Strict exclusion zone: no unauthorized personnel permitted within the 15m radius swing zone.',
        'Banksman / rigger must wear high-visibility orange armbands and maintain radio contact.',
      ];
    }
    if (t.contains('height') || t.contains('working at height') || t.contains('scaffold')) {
      return [
        '100% tie-off mandatory: attach double lanyards to certified anchorage points only.',
        'Verify green scaffold inspection tag before climbing; never alter scaffolding components.',
        'Secure all handheld tools with anti-drop tool lanyards to prevent falling object hazards.',
      ];
    }
    if (t.contains('hot work') || t.contains('welding') || t.contains('fire')) {
      return [
        'Verify active Hot Work Permit and clear all combustibles within a 10m radius.',
        'Dedicated fire watcher must remain stationed with charged 9kg fire extinguisher.',
        'Maintain mandatory 30-minute fire watch after welding or cutting operations conclude.',
      ];
    }
    if (t.contains('manual handling') || t.contains('ergonomics')) {
      return [
        'Adhere to MOM manual lifting limit: maximum 20kg per individual for unassisted lifts.',
        'Lift using legs with straight back and keep loads close to body center of gravity.',
        'Use mechanical aids (trolleys, pallet jacks) or team lifting for awkward or heavy loads.',
      ];
    }
    if (t.contains('tool') || t.contains('equipment') || t.contains('machinery')) {
      return [
        'Inspect monthly electrical inspection color tag before plugging into 110V site power.',
        'Safety guards on angle grinders and chop saws must never be removed or bypassed.',
        'Damaged power cords or blunt blades must be immediately tagged out and returned to store.',
      ];
    }
    if (t.contains('heat') || t.contains('hydration') || t.contains('weather')) {
      return [
        'High wet bulb globe temperature (WBGT) expected today: mandatory 15-min rest per hour.',
        'Drink clean water at least every 20 minutes; do not wait until feeling thirsty.',
        'Recognize heat stress symptoms in buddies: confusion, dizziness, cessation of sweating.',
      ];
    }
    if (t.contains('evacuation') || t.contains('emergency')) {
      return [
        'Primary assembly area: Open Carpark Zone A. Secondary assembly: Gate 2 Green Lawn.',
        'Sound site siren: 3 continuous long blasts signal immediate site evacuation.',
        'Conduct immediate roll call and report unaccounted personnel to site safety lead.',
      ];
    }

    return [
      'Pre-task check: verify risk assessment (RA) controls and work sequencing for "$topic".',
      'Ensure all required PPE, certifications, and supervisor clearances are active for "$topic".',
      'Maintain continuous communication and monitor site conditions throughout "$topic" execution.',
    ];
  }

  int _radarSubTab = 0; // 0 = Radar, 1 = QR Scan, 2 = Manual Add

  // Manual Add Form States
  final TextEditingController _manualNameController = TextEditingController();
  String? _manualSelectedRole;
  String? _manualSelectedCompany;
  final Set<String> _manualSelectedSkills = {'Basic Safety'};
  bool _isAutoFilled = false;

  /// Dynamic list of designations/roles from database + radar candidates + standard roles
  List<String> get _availableRoles {
    final Set<String> roles = {};

    // 1. Roles from ApiService cache / database
    final cachedRoles = ApiService.cachedRoles;
    if (cachedRoles != null) {
      for (final r in cachedRoles) {
        final name = r.roleName.trim();
        if (name.isNotEmpty) roles.add(name);
      }
    }

    // 2. Roles from known candidates
    for (final w in _radarWorkers) {
      final role = w.role.trim();
      if (role.isNotEmpty) roles.add(role);
    }

    // 3. Standard site job roles
    roles.addAll(const [
      'Scaffolder',
      'Senior Welder',
      'Welder',
      'Electrician L2',
      'Steel Fixer',
      'Rigger',
      'Rigger / Signalman',
      'Scaffold Inspector',
      'Mason',
      'General Worker',
      'Safety Coordinator',
      'Crane Operator',
    ]);

    if (_manualSelectedRole != null && _manualSelectedRole!.trim().isNotEmpty) {
      roles.add(_manualSelectedRole!.trim());
    }

    final list = roles.toList();
    list.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return list;
  }

  /// Dynamic list of companies/subcontractors from database + radar candidates + standard companies
  /// Only the subcontractors registered in the Sub Contractors screen (database).
  /// Used by the Contractor / Sub Contractor dropdowns.
  List<String> get _registeredSubcontractors {
    final names = <String>{};
    for (final s in ApiService.cachedSubcons ?? const []) {
      final name = s.companyName.trim();
      if (name.isNotEmpty) names.add(name);
    }
    names.addAll(_customSubcontractors);
    final list = names.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return list;
  }

  /// Our own company = the Main Contractor (always one company). Auto-filled:
  /// 1. the login user's company, 2. the login user's employer in the Users list,
  /// 3. the most common employer among our own (non-subcontractor) users,
  /// 4. COMPANY_NAME in .env.
  String get _ownCompanyName {
    bool usable(String c) => c.isNotEmpty && c.toLowerCase() != 'internal';
    final subconNames = {
      for (final s in ApiService.cachedSubcons ?? const []) s.companyName.trim().toLowerCase(),
    };

    // 1. From the login response
    final fromUser = (widget.user?['company_name'] ?? widget.user?['companyName'] ??
            widget.user?['company'] ?? widget.user?['employer'] ?? '')
        .toString()
        .trim();
    if (usable(fromUser)) return fromUser;

    final users = ApiService.cachedUsersList;

    // 2. The login user's own record in the Users list (matched by email)
    final email = (widget.user?['email'] ?? '').toString().trim().toLowerCase();
    if (email.isNotEmpty) {
      for (final u in users) {
        final c = u.company.trim();
        if ((u.email ?? '').trim().toLowerCase() == email && usable(c) && !subconNames.contains(c.toLowerCase())) {
          return c;
        }
      }
    }

    // 3. Most common employer among our own staff (not a registered subcontractor)
    final counts = <String, int>{};
    for (final u in users) {
      final c = u.company.trim();
      if (usable(c) && !subconNames.contains(c.toLowerCase())) {
        counts[c] = (counts[c] ?? 0) + 1;
      }
    }
    if (counts.isNotEmpty) {
      return counts.entries.reduce((x, y) => y.value > x.value ? y : x).key;
    }

    // 4. Fallback: .env
    try {
      return (dotenv.env['COMPANY_NAME'] ?? '').trim();
    } catch (_) {
      return '';
    }
  }

  /// Fills Main Contractor with our own company when it is still empty.
  void _autofillMainContractor() {
    if (_contractorController.text.trim().isNotEmpty) return;
    final own = _ownCompanyName;
    if (own.isNotEmpty) _contractorController.text = own;
  }

  List<String> get _availableCompanies {
    final Set<String> companies = {};

    // Database Subcontractors from ApiService
    final cachedSubcons = ApiService.cachedSubcons;
    if (cachedSubcons != null) {
      for (final s in cachedSubcons) {
        final name = s.companyName.trim();
        if (name.isNotEmpty) companies.add(name);
      }
    }
    companies.addAll(_customSubcontractors);

    if (_manualSelectedCompany != null && _manualSelectedCompany!.trim().isNotEmpty) {
      companies.add(_manualSelectedCompany!.trim());
    }

    final list = companies.toList();
    list.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return list;
  }

  /// Find matching candidates from radar and user directory
  List<RadarWorkerData> _getMatchingWorkers(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return [];

    final List<RadarWorkerData> matches = [];
    final Set<String> seenNames = {};

    // 1. Check radar workers
    for (final w in _radarWorkers) {
      final nameLower = w.name.trim().toLowerCase();
      if (nameLower.contains(q) || _isFuzzyMatch(q, nameLower)) {
        if (seenNames.add(nameLower)) {
          matches.add(w);
        }
      }
    }

    // 2. Check cached users list
    for (final u in ApiService.cachedUsersList) {
      final nameLower = u.name.trim().toLowerCase();
      if (nameLower.contains(q) || _isFuzzyMatch(q, nameLower)) {
        if (seenNames.add(nameLower)) {
          matches.add(
            RadarWorkerData(
              id: u.id,
              name: u.name,
              initials: u.name.isNotEmpty ? u.name[0].toUpperCase() : 'U',
              role: u.role,
              company: u.company,
              distanceMeters: 10,
              angle: 0,
              inRange: true,
              skills: ['Basic Safety'],
            ),
          );
        }
      }
    }

    return matches;
  }

  bool _isFuzzyMatch(String input, String target) {
    final a = input.trim().toLowerCase();
    final b = target.trim().toLowerCase();
    if (a.isEmpty || b.isEmpty) return false;
    if (b.contains(a) || a.contains(b)) return true;

    final aWords = a.split(RegExp(r'\s+'));
    final bWords = b.split(RegExp(r'\s+'));

    for (final aw in aWords) {
      for (final bw in bWords) {
        if (aw.length >= 3 && bw.length >= 3) {
          if (bw.startsWith(aw) || aw.startsWith(bw)) return true;
          final common = aw.split('').toSet().intersection(bw.split('').toSet());
          if (common.length >= 3 && aw[0] == bw[0]) return true;
        }
      }
    }
    return false;
  }

  void _onManualNameChanged() {
    final text = _manualNameController.text.trim();
    if (text.isEmpty) {
      if (mounted) {
        setState(() {
          _isAutoFilled = false;
          _manualSelectedRole = null;
          _manualSelectedCompany = null;
        });
      }
      return;
    }

    final matches = _getMatchingWorkers(text);
    if (matches.isNotEmpty) {
      final best = matches.first;
      final bLower = best.name.toLowerCase();
      final tLower = text.toLowerCase();
      if (bLower == tLower || bLower.startsWith(tLower) || tLower.startsWith(bLower) || _isFuzzyMatch(tLower, bLower)) {
        setState(() {
          _manualSelectedRole = best.role;
          _manualSelectedCompany = best.company;
          _isAutoFilled = true;
          if (best.skills.isNotEmpty) {
            _manualSelectedSkills.clear();
            _manualSelectedSkills.addAll(best.skills);
          }
        });
        return;
      }
    }
    if (mounted) setState(() {});
  }

  void _selectWorkerForManualAdd(RadarWorkerData worker) {
    _manualNameController.text = worker.name;
    setState(() {
      _manualSelectedRole = worker.role;
      _manualSelectedCompany = worker.company;
      _isAutoFilled = true;
      if (worker.skills.isNotEmpty) {
        _manualSelectedSkills.clear();
        _manualSelectedSkills.addAll(worker.skills);
      }
    });
  }

  // QR Scan State
  final TextEditingController _qrInputController = TextEditingController();

  List<RadarWorkerData> _radarWorkers = [];
  bool _isLoadingRadarWorkers = false;
  final Set<String> _selectedWorkerIds = {};

  // Workers added via Manual Add / QR Scan. Kept separately so that a radar
  // reload (GPS lock, radius change) does not wipe them out.
  final List<RadarWorkerData> _manualWorkers = [];
  final Set<String> _manualWorkerIds = {};

  /// Puts manually added workers first, then the freshly loaded radar list
  /// (skipping any with the same id as a manual worker).
  List<RadarWorkerData> _mergeWithManualWorkers(List<RadarWorkerData> fresh) {
    final manualIds = _manualWorkers.map((w) => w.id).toSet();
    return [
      ..._manualWorkers,
      ...fresh.where((w) => !manualIds.contains(w.id)),
    ];
  }

  Future<void> _loadBackendRadarWorkers() async {
    if (!mounted) return;
    setState(() => _isLoadingRadarWorkers = true);
    try {
      final loc = RealtimeLocationService.instance.currentLocation;
      final lat = _pickedLatitude ?? loc?.latitude;
      final lng = _pickedLongitude ?? loc?.longitude;
      final radius = _parsedRadiusMeters.toDouble();

      final data = await ApiService.fetchRadarWorkers(
        latitude: lat,
        longitude: lng,
        radius: radius,
      );

      if (data.isNotEmpty && mounted) {
        setState(() {
          _radarWorkers = _mergeWithManualWorkers(
              data.map((json) => RadarWorkerData.fromJson(json)).toList());
          _isLoadingRadarWorkers = false;
          _syncSelectionWithRange();
        });
      } else {
        _loadFallbackCandidates();
      }
    } catch (_) {
      _loadFallbackCandidates();
    }
  }

  // Kept for reference: the GPS buttons now open the map picker instead.
  // ignore: unused_element
  Future<void> _fetchAndApplyLiveGps({bool showFeedback = false}) async {
    if (!mounted) return;
    setState(() => _isLocatingGps = true);
    try {
      final loc = await RealtimeLocationService.instance.acquireRealtimeLocation(
        forceRefresh: true,
        openSettingsIfDisabled: showFeedback,
      );
      if (loc != null && mounted) {
        final addr = loc.address.isNotEmpty
            ? loc.address
            : '${loc.latitude.toStringAsFixed(5)}, ${loc.longitude.toStringAsFixed(5)}';
        setState(() {
          _pickedLatitude = loc.latitude;
          _pickedLongitude = loc.longitude;
          _locationController.text = addr;
          _isLocatingGps = false;
        });
        _loadBackendRadarWorkers();
        if (showFeedback && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: const Color(0xFF10B981),
              content: Row(
                children: [
                  const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Live GPS: $addr',
                      style: GoogleFonts.outfit(fontWeight: FontWeight.w600, color: Colors.white),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              duration: const Duration(seconds: 3),
            ),
          );
        }
      } else {
        if (mounted) setState(() => _isLocatingGps = false);
      }
    } catch (e) {
      if (mounted) setState(() => _isLocatingGps = false);
    }
  }

  void _loadFallbackCandidates() {
    final maxR = _parsedRadiusMeters;
    // Real-world fixed distances on site
    final candidatesConfig = [
      {'id': 'w_cwl', 'name': 'Chen Wei Long', 'initials': 'CWL', 'role': 'Scaffolder', 'company': 'TechFab Pte Ltd', 'dist': 18, 'angle': 330, 'skills': ['WAH', 'Scaffold']},
      {'id': 'w_rk', 'name': 'Raj Kumar', 'initials': 'RK', 'role': 'Senior Welder', 'company': 'TechFab Pte Ltd', 'dist': 32, 'angle': 45, 'skills': ['Hot Work', 'WAH']},
      {'id': 'w_af', 'name': 'Ahmad Fauzi', 'initials': 'AF', 'role': 'Electrician L2', 'company': 'ElecPro Services', 'dist': 48, 'angle': 195, 'skills': ['Elec', 'LOTO']},
      {'id': 'w_pd', 'name': 'Praveen Das', 'initials': 'PD', 'role': 'Rigger / Signalman', 'company': 'Apex Builders', 'dist': 65, 'angle': 150, 'skills': ['Rigging', 'Lifting']},
      {'id': 'w_wkf', 'name': 'Wong Kah Fai', 'initials': 'WKF', 'role': 'Scaffold Inspector', 'company': 'ScaffCo Pte Ltd', 'dist': 78, 'angle': 125, 'skills': ['WAH', 'Scaffold']},
      {'id': 'w_sn', 'name': 'Suresh Nair', 'initials': 'SN', 'role': 'General Worker', 'company': 'BuildRight SG', 'dist': 92, 'angle': 285, 'skills': ['Basic Safety']},
      {'id': 'w_ms', 'name': 'Mohd Shahril', 'initials': 'MS', 'role': 'Welder', 'company': 'Penta-Ocean', 'dist': 98, 'angle': 220, 'skills': ['Hot Work']},
      {'id': 'w_at', 'name': 'Aung Thu', 'initials': 'AT', 'role': 'Mason', 'company': 'Singa Construction', 'dist': 135, 'angle': 50, 'skills': ['Civil Works']},
      {'id': 'w_kr', 'name': 'Kumaravel Rajan', 'initials': 'KR', 'role': 'Steel Fixer', 'company': 'Apex Builders', 'dist': 185, 'angle': 240, 'skills': ['Rigging', 'Basic Safety']},
    ];

    final fallbacks = candidatesConfig.map((c) {
      final dist = c['dist'] as int;
      return RadarWorkerData(
        id: c['id'] as String,
        name: c['name'] as String,
        initials: c['initials'] as String,
        role: c['role'] as String,
        company: c['company'] as String,
        distanceMeters: dist,
        angle: c['angle'] as int,
        inRange: dist <= maxR,
        skills: List<String>.from(c['skills'] as List),
      );
    }).toList();

    if (mounted) {
      setState(() {
        _radarWorkers = _mergeWithManualWorkers(fallbacks);
        _isLoadingRadarWorkers = false;
        _syncSelectionWithRange();
      });
    } else {
      _radarWorkers = _mergeWithManualWorkers(fallbacks);
      _isLoadingRadarWorkers = false;
    }
  }

  int get _parsedRadiusMeters {
    return int.tryParse(_selectedRadius.replaceAll(RegExp(r'[^0-9]'), '')) ?? 100;
  }

  List<RadarWorkerData> get _inRangeWorkers {
    final maxR = _parsedRadiusMeters;
    return _radarWorkers.where((w) => w.distanceMeters <= maxR).toList();
  }

  List<RadarWorkerData> get _sortedWorkersForDisplay {
    final inRange = _inRangeWorkers;
    final outOfRange = _radarWorkers.where((w) => w.distanceMeters > _parsedRadiusMeters).toList();
    return [...inRange, ...outOfRange];
  }

  void _syncSelectionWithRange() {
    // Once the invites are sent (meeting saved) never drop invited workers,
    // even if they are no longer near the radar.
    if (_savedMeetingId != null && _savedMeetingId!.isNotEmpty) return;
    final inRangeIds = _inRangeWorkers.map((w) => w.id).toSet();
    // Only keep selections that are still in range OR manually added/included
    _selectedWorkerIds.removeWhere((id) => !inRangeIds.contains(id) && !_manualWorkerIds.contains(id));
  }

  final List<_MeetingTypeItem> _meetingTypes = const [
    _MeetingTypeItem(
      title: 'General Toolbox Meeting',
      subtitle: 'Daily pre-task safety briefing for work crew',
      icon: Icons.campaign_rounded,
      iconColor: Color(0xFFD97706),
      iconBg: Color(0xFFFEF3C7),
      duration: '15 min',
      durationBg: Color(0xFFFEF3C7),
      durationColor: Color(0xFFB45309),
      minAttendees: 'min 2',
    ),
    _MeetingTypeItem(
      title: 'Mass Toolbox Meeting',
      subtitle: 'Site-wide safety briefing for all personnel on site',
      icon: Icons.domain_rounded,
      iconColor: Color(0xFFBE185D),
      iconBg: Color(0xFFFCE7F3),
      duration: '30 min',
      durationBg: Color(0xFFFFE4E6),
      durationColor: Color(0xFFE11D48),
      minAttendees: 'min 20',
    ),
    _MeetingTypeItem(
      title: 'Weekly Safety Meeting',
      subtitle: 'Performance review & upcoming high-risk work planning',
      icon: Icons.bar_chart_rounded,
      iconColor: Color(0xFF0284C7),
      iconBg: Color(0xFFE0F2FE),
      duration: '30 min',
      durationBg: Color(0xFFE0F2FE),
      durationColor: Color(0xFF0284C7),
      minAttendees: 'min 5',
    ),
    _MeetingTypeItem(
      title: 'Monthly Safety Review',
      subtitle: 'Full KPI analysis, audits & training compliance',
      icon: Icons.assignment_outlined,
      iconColor: Color(0xFF7C3AED),
      iconBg: Color(0xFFEDE9FE),
      duration: '60 min',
      durationBg: Color(0xFFEDE9FE),
      durationColor: Color(0xFF7C3AED),
      minAttendees: 'min 8',
    ),
    _MeetingTypeItem(
      title: 'Incident Review Meeting',
      subtitle: 'Root cause analysis & corrective actions',
      icon: Icons.search_rounded,
      iconColor: Color(0xFF0D9488),
      iconBg: Color(0xFFCCFBF1),
      duration: '45 min',
      durationBg: Color(0xFFFFEDD5),
      durationColor: Color(0xFFEA580C),
      minAttendees: 'min 3',
    ),
    _MeetingTypeItem(
      title: 'Pre-Project Safety Kickoff',
      subtitle: 'Hazard register, emergency plan & key contacts',
      icon: Icons.rocket_launch_rounded,
      iconColor: Color(0xFF2563EB),
      iconBg: Color(0xFFEFF6FF),
      duration: '45 min',
      durationBg: Color(0xFFDCFCE7),
      durationColor: Color(0xFF16A34A),
      minAttendees: 'min 5',
    ),
    _MeetingTypeItem(
      title: 'Emergency Debrief',
      subtitle: 'Post-incident lessons learned & action planning',
      icon: Icons.warning_amber_rounded,
      iconColor: Color(0xFFD97706),
      iconBg: Color(0xFFFFFBEB),
      duration: '30 min',
      durationBg: Color(0xFFFEF3C7),
      durationColor: Color(0xFFB45309),
      minAttendees: 'min 3',
    ),
  ];

  late AnimationController _radarPulseController;

  @override
  void initState() {
    super.initState();
    _radarPulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
    _selectedWorkerIds.clear();
    _initMandatoryReminders();
    // New meeting starts empty: Project, Contractor, Sub Contractor, Location and
    // Conducted by are filled in by the user. Only the system TBM No is generated.
    // Next TBM number (only for a new meeting; a continued meeting loads its own)
    if (widget.meetingId == null || widget.meetingId!.isEmpty) {
      _loadNextTbmNo();
    }
    // Preload projects for the Project picker (nothing is selected automatically)
    ApiService.fetchProjects().then((_) {
      if (mounted) setState(() {});
    });
    _manualNameController.addListener(_onManualNameChanged);
    _loadFallbackCandidates();
    _loadBackendRadarWorkers();
    // Get GPS in the background for radar distances only; the Location field
    // stays empty until the user taps "Auto-detect GPS".
    RealtimeLocationService.instance.acquireRealtimeLocation().then((_) {
      if (mounted) _loadBackendRadarWorkers();
    });
    // Dynamically preload backend Roles and Subcontractors into cache
    ApiService.fetchRoles().then((_) {
      if (mounted) setState(() {});
    });
    ApiService.fetchSubcontractors().then((_) {
      if (mounted) setState(_autofillMainContractor);
    });
    // Real employees, so Manual Add can link a worker to their login account
    ApiService.fetchUsers().then((_) {
      if (mounted) setState(_autofillMainContractor);
    });
    _syncTopicsController();
    _loadExistingMeeting(meetingId: widget.meetingId);
  }

  Future<void> _loadExistingMeeting({String? meetingId}) async {
    if (!mounted) return;

    // The meeting to continue is chosen on the picker screen
    // (ToolboxMeetingPickerView). No id means a brand-new meeting.
    final String? targetId = meetingId;

    if (targetId == null || targetId.isEmpty) {
      if (mounted) {
        setState(() {
          _selectedWorkerIds.clear();
    _initMandatoryReminders();
          _isLoadingMeeting = false;
        });
      }
      return;
    }

    setState(() => _isLoadingMeeting = true);
    try {
      final meetingData = await ApiService.getToolboxMeetingById(targetId);
      if (meetingData != null && mounted) {
        _applyLoadedMeeting(meetingData);
      }
    } catch (e) {
      debugPrint('[ToolboxMeetingView] Error loading existing meeting: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoadingMeeting = false);
      }
    }
  }

  // ── Pre-meeting checklist <-> saved meeting ──
  // The drawer answers are kept in safety_health_provisions so the PDF still
  // shows them after the meeting is reopened (picker, sign out / sign in).
  static const List<String> _checklistKeys = ['medical', 'physical'];

  List<TextEditingController> get _provisionControllers => [
        _drinkingWaterController,
        _restAreaController,
        _firstAidBoxController,
        _nearestAedController,
        _assemblyPointController,
      ];

  /// {'medical': 'Y', 'physical': 'NA'} from the drawer answers.
  Map<String, String> _checklistAnswersJson() {
    final out = <String, String>{};
    for (var i = 0; i < PreMeetingChecklistData.mandatoryReminders.length && i < _checklistKeys.length; i++) {
      final answer = (_preMeetingChecklist.answers[PreMeetingChecklistData.mandatoryReminders[i]] ?? '').trim();
      if (answer.isNotEmpty) out[_checklistKeys[i]] = answer;
    }
    return out;
  }

  /// Everything kept in the meeting's safety_health_provisions column:
  /// the 5 provisions, the checklist answers and the supervisor signature.
  Map<String, dynamic> _provisionsJson() => {
        'drinking_water_location': _drinkingWaterController.text.trim(),
        'rest_area_location': _restAreaController.text.trim(),
        'first_aid_box': _firstAidBoxController.text.trim(),
        'nearest_aed': _nearestAedController.text.trim(),
        'emergency_assembly_point': _assemblyPointController.text.trim(),
        'mandatory_checks': _checklistAnswersJson(),
        if (_supervisorSignature.isNotEmpty) 'supervisor_signature': _supervisorSignature,
      };

  /// Copies the drawer values into the Setup fields that are saved with the
  /// meeting, and saves them right away if the meeting already exists.
  void _syncChecklistToSetup() {
    final controllers = _provisionControllers;
    for (var i = 0; i < PreMeetingChecklistData.provisions.length && i < controllers.length; i++) {
      controllers[i].text = (_preMeetingChecklist.provisionValues[PreMeetingChecklistData.provisions[i]] ?? '').trim();
    }
    if (_savedMeetingId != null && _savedMeetingId!.isNotEmpty) {
      ApiService.updateToolboxMeeting(_savedMeetingId!, {
        'safety_health_provisions': _provisionsJson(),
      }).catchError((e) {
        debugPrint('[ToolboxMeetingView] Checklist save failed: $e');
        return <String, dynamic>{};
      });
    }
  }

  /// Fills the drawer from a loaded meeting so reopening it keeps the answers.
  void _restoreChecklistFromSetup(dynamic savedChecks) {
    final controllers = _provisionControllers;
    for (var i = 0; i < PreMeetingChecklistData.provisions.length && i < controllers.length; i++) {
      _preMeetingChecklist.provisionValues[PreMeetingChecklistData.provisions[i]] = controllers[i].text.trim();
    }
    if (savedChecks is Map) {
      for (var i = 0; i < PreMeetingChecklistData.mandatoryReminders.length && i < _checklistKeys.length; i++) {
        final answer = (savedChecks[_checklistKeys[i]] ?? '').toString().trim().toUpperCase();
        if (answer.isNotEmpty) {
          _preMeetingChecklist.answers[PreMeetingChecklistData.mandatoryReminders[i]] = answer;
        }
      }
    }
  }

  void _applyLoadedMeeting(Map<String, dynamic> meeting) {
    setState(() {
      _savedMeetingId = meeting['id']?.toString();
      _loadedMeetingData = meeting;

      final status = (meeting['status'] ?? '').toString().toUpperCase();
      if (status == 'COMPLETED') {
        _isMeetingCompleted = true;
      }

      if (meeting['meeting_date'] != null) {
        final parsedDate = DateTime.tryParse(meeting['meeting_date'].toString())?.toLocal();
        if (parsedDate != null) _selectedDate = parsedDate;
      }
      if (meeting['meeting_time'] != null) {
        final timeStr = meeting['meeting_time'].toString().trim();
        final upper = timeStr.toUpperCase();
        final isPm = upper.contains('PM');
        final isAm = upper.contains('AM');
        final digitsOnly = timeStr.replaceAll(RegExp(r'[^0-9:]'), '');
        final parts = digitsOnly.split(':');
        if (parts.isNotEmpty) {
          var h = int.tryParse(parts[0]) ?? 7;
          var m = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
          if (isPm && h < 12) h += 12;
          if (isAm && h == 12) h = 0;
          _selectedTime = TimeOfDay(hour: h, minute: m);
        }
      }
      if (meeting['location_name'] != null && meeting['location_name'].toString().trim().isNotEmpty) {
        _locationController.text = meeting['location_name'].toString().trim();
      }
      if (meeting['chairperson_name'] != null && meeting['chairperson_name'].toString().trim().isNotEmpty) {
        _chairpersonController.text = meeting['chairperson_name'].toString().trim();
      }
      if (meeting['shift'] != null && meeting['shift'].toString().trim().isNotEmpty) {
        _selectedShift = meeting['shift'].toString().trim();
      }
      if (meeting['tbm_no'] != null && meeting['tbm_no'].toString().trim().isNotEmpty) {
        _tbmNoController.text = meeting['tbm_no'].toString().trim();
      }
      if (meeting['contractor'] != null && meeting['contractor'].toString().trim().isNotEmpty) {
        _contractorController.text = meeting['contractor'].toString().trim();
      }
      if ((meeting['sub_contractor'] ?? meeting['subcontractor']) != null &&
          (meeting['sub_contractor'] ?? meeting['subcontractor']).toString().trim().isNotEmpty) {
        final raw = (meeting['sub_contractor'] ?? meeting['subcontractor']).toString().trim();
        _subcontractorController.text = raw;
        _selectedSubcontractors.clear();
        _selectedSubcontractors.addAll(raw.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty));
      }
      if (meeting['project_name'] != null && meeting['project_name'].toString().trim().isNotEmpty) {
        _projectController.text = meeting['project_name'].toString().trim();
      }
      if (meeting['project_id'] != null) {
        _selectedProjectId = meeting['project_id'].toString();
      }
      if (meeting['site_name'] != null && meeting['site_name'].toString().trim().isNotEmpty) {
        _siteController.text = meeting['site_name'].toString().trim();
      }
      if (meeting['site_id'] != null) {
        _selectedSiteId = meeting['site_id'].toString();
      }
      if (_selectedProjectId != null && _selectedProjectId!.isNotEmpty) {
        _fetchSitesForProject(_selectedProjectId!, _projectController.text.trim());
      }
      if (meeting['latitude'] != null) {
        _pickedLatitude = double.tryParse(meeting['latitude'].toString());
      }
      if (meeting['longitude'] != null) {
        _pickedLongitude = double.tryParse(meeting['longitude'].toString());
      }
      if (meeting['meeting_type'] != null) {
        final idx = _meetingTypes.indexWhere((t) => t.title.toLowerCase() == meeting['meeting_type'].toString().toLowerCase());
        if (idx >= 0) _selectedMeetingTypeIndex = idx;
      }

      // Parse topics dynamically from server
      if (meeting['topics'] != null && meeting['topics'].toString().trim().isNotEmpty) {
        final parsedTopics = meeting['topics']
            .toString()
            .split(RegExp(r'\r?\n'))
            .map((t) => t.trim())
            .where((t) => t.isNotEmpty)
            .toList();
        if (parsedTopics.isNotEmpty) {
          final activeType = meeting['meeting_type']?.toString() ??
              (_selectedMeetingTypeIndex != null ? _meetingTypes[_selectedMeetingTypeIndex!].title : 'Toolbox Meeting');
          _selectedTopicsByMeetingType[activeType] = parsedTopics.toSet();
          _topicsController.text = parsedTopics.join('\n');
        }
      }

      // Parse discussed_topics dynamically from server
      _discussedTopics.clear();
      final rawDiscussed = meeting['discussed_topics'];
      if (rawDiscussed is List) {
        for (final d in rawDiscussed) {
          if (d != null && d.toString().trim().isNotEmpty) {
            _discussedTopics.add(d.toString().trim());
          }
        }
      }

      // Parse mandatory_reminders dynamically from server
      if (meeting['mandatory_reminders'] != null && meeting['mandatory_reminders'] is List && (meeting['mandatory_reminders'] as List).isNotEmpty) {
        for (final r in _mandatoryReminders) {
          r.dispose();
        }
        _mandatoryReminders.clear();
        for (final item in meeting['mandatory_reminders']) {
          if (item is Map) {
            _mandatoryReminders.add(MandatoryReminderItem.fromJson(Map<String, dynamic>.from(item)));
          }
        }
      }

      // Parse safety_health_provisions dynamically from server
      if (meeting['safety_health_provisions'] != null && meeting['safety_health_provisions'] is Map) {
        final shp = Map<String, dynamic>.from(meeting['safety_health_provisions']);
        _drinkingWaterController.text = (shp['drinking_water_location'] ?? '').toString();
        _restAreaController.text = (shp['rest_area_location'] ?? '').toString();
        _firstAidBoxController.text = (shp['first_aid_box'] ?? '').toString();
        _nearestAedController.text = (shp['nearest_aed'] ?? '').toString();
        _assemblyPointController.text = (shp['emergency_assembly_point'] ?? '').toString();
        _restoreChecklistFromSetup(shp['mandatory_checks']);
        _supervisorSignature = (shp['supervisor_signature'] ?? '').toString();
      }

      // Setup tab remains clean & blank for new meeting creation.
      // Load attendees dynamically so they appear in Invite & Ack tabs without disappearing.
      final rawAttendees = meeting['attendees'];
      if (rawAttendees is List && rawAttendees.isNotEmpty) {
        for (final raw in rawAttendees) {
          if (raw is Map) {
            final att = Map<String, dynamic>.from(raw);
            final userId = (att['user_id'] ?? att['id'] ?? '').toString();
            final workerName = (att['worker_name'] ?? 'Worker').toString();
            final tradeOrRole = (att['trade_or_role'] ?? 'General Worker').toString();
            final companyName = (att['subcontractor_name'] ?? 'Internal').toString();
            final dist = double.tryParse(att['distance_meters']?.toString() ?? '10')?.round() ?? 10;

            final parts = workerName.trim().split(RegExp(r'\s+'));
            String initials = 'W';
            if (parts.length >= 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
              initials = (parts[0][0] + parts[1][0]).toUpperCase();
            } else if (parts.isNotEmpty && parts[0].isNotEmpty) {
              initials = parts[0].substring(0, parts[0].length >= 2 ? 2 : 1).toUpperCase();
            }

            final worker = RadarWorkerData(
              id: userId,
              name: workerName,
              initials: initials,
              role: tradeOrRole,
              company: companyName,
              distanceMeters: dist,
              angle: 0,
              inRange: true,
              skills: ['Basic Safety'],
            );

            _attendeeDetailsMap[userId] = att;
            _selectedWorkerIds.add(userId);

            final attStatus = (att['status'] ?? att['attendance_status'] ?? '').toString().toUpperCase();
            if (attStatus == 'PRESENT' || attStatus == 'ACKNOWLEDGED' || attStatus == 'CHECKED_IN') {
              _workerAttendanceMap[userId] = 'P';
            } else if (attStatus == 'ABSENT') {
              _workerAttendanceMap[userId] = 'A';
            }

            final sig = att['signature_data']?.toString() ?? '';
            if (sig.isNotEmpty) {
              _workerSignaturesMap[userId] = sig;
              _workerAttendanceMap[userId] = 'P';
            }

            if (!_manualWorkers.any((m) => m.id == userId)) {
              _manualWorkers.add(worker);
            }
          }
        }
      }

      // Auto-Resume Tab routing:
      if (_selectedWorkerIds.isNotEmpty && !_isMeetingCompleted) {
        final bool hasSignatures = _workerSignaturesMap.isNotEmpty ||
            _attendeeDetailsMap.values.any((a) => (a['signature_data']?.toString() ?? '').isNotEmpty);
        if (hasSignatures) {
          _currentTabIndex = 6; // Signatures Tab!
        } else {
          _currentTabIndex = 3; // Acknowledgement Tab!
        }
      }
    });
  }

  void _startFreshNewMeeting() {
    setState(() {
      _savedMeetingId = null;
      _selectedWorkerIds.clear();
    _initMandatoryReminders();
      _manualWorkers.clear();
      _manualWorkerIds.clear();
      _attendeeDetailsMap.clear();
      _workerAttendanceMap.clear();
      _workerSignaturesMap.clear();
      _discussedTopics.clear();
      _generatedBriefing = null;
      _isMeetingCompleted = false;
      _currentTabIndex = 0;
      // Clear the meeting details so the user fills them in
      _projectController.clear();
      _selectedProjectId = null;
      _siteController.clear();
      _selectedSiteId = null;
      _sitesForSelectedProject = [];
      _contractorController.clear();
      _autofillMainContractor(); // Main Contractor = our own company
      _subcontractorController.clear();
      _selectedSubcontractors.clear();
      _locationController.clear();
      _pickedLatitude = null;
      _pickedLongitude = null;
      _chairpersonController.clear();
      _selectedConductorRole = null;
      _selectedDate = DateTime.now();
      _selectedTime = TimeOfDay.now();
      _tbmNoController.clear();
    });
    _loadNextTbmNo();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Started a fresh new meeting. Fill in details to proceed.'),
        backgroundColor: const Color(0xFF1E1B4B),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  void _showSignatureDialog(String workerName, String signatureData) {
    try {
      final comma = signatureData.indexOf(',');
      final bytes = base64Decode(comma >= 0 ? signatureData.substring(comma + 1) : signatureData);
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text('$workerName – Signature', style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.w800)),
          content: Container(
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFFE2E8F0)),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Image.memory(bytes, fit: BoxFit.contain),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text('Close', style: GoogleFonts.outfit(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      );
    } catch (e) {
      debugPrint('[ToolboxMeetingView] Error decoding signature: $e');
    }
  }

  Widget _buildStatBadge(String label, String value, Color color, Color bg) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          children: [
            Text(value, style: GoogleFonts.outfit(fontSize: 17, fontWeight: FontWeight.w800, color: color)),
            const SizedBox(height: 1),
            Text(label, style: GoogleFonts.outfit(fontSize: 11, fontWeight: FontWeight.w600, color: color)),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _manualNameController.removeListener(_onManualNameChanged);
    _locationController.dispose();
    _chairpersonController.dispose();
    _projectController.dispose();
    _siteController.dispose();
    _tbmNoController.dispose();
    _contractorController.dispose();
    _subcontractorController.dispose();
    _topicsController.dispose();
    _hazardsController.dispose();
    _ppeController.dispose();
    _manualNameController.dispose();
    _customTopicInputController.dispose();
    _qrInputController.dispose();
    _radarPulseController.dispose();
    for (final r in _mandatoryReminders) {
      r.dispose();
    }
    _drinkingWaterController.dispose();
    _restAreaController.dispose();
    _firstAidBoxController.dispose();
    _nearestAedController.dispose();
    _assemblyPointController.dispose();
    super.dispose();
  }

  String get _roleName {
    final role = widget.user?['roleName'] ??
        widget.user?['role'] ??
        widget.user?['SignInRole_Name'] ??
        'Company Admin';
    return role.toString().trim();
  }

  String _formatDate(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final y = dt.year.toString();
    return '$d-$m-$y';
  }

  String _formatTime(TimeOfDay t) {
    final hourOfPeriod = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    final h = hourOfPeriod.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    final period = t.period == DayPeriod.am ? 'AM' : 'PM';
    return '$h:$m $period';
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Sign Out',
          style: GoogleFonts.outfit(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        content: Text(
          'Are you sure you want to sign out?',
          style: GoogleFonts.outfit(color: const Color(0xFF64748B), fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Cancel',
              style: GoogleFonts.outfit(
                color: const Color(0xFF64748B),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (route) => false,
              );
            },
            child: Text(
              'Sign Out',
              style: GoogleFonts.outfit(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  void _handleDrawerSelection(String item) {
    final lower = item.toLowerCase().trim();
    if (lower.contains('meeting') || lower.contains('toolbox meeting')) {
      return;
    }
    Navigator.of(context).pop();
    widget.onItemSelected?.call(item);
  }

  void _showMeetingSaveError(String? detail) {
    if (!mounted) return;
    final reason = (detail != null && detail.trim().isNotEmpty) ? '\n${detail.trim()}' : '';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFFEF4444),
        content: Text(
          'Meeting was NOT saved. Workers will not see it. Check the server and try again.$reason',
          style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.w600),
        ),
        duration: const Duration(seconds: 5),
      ),
    );
  }

  Future<void> _handleConfirmMeeting() async {
    final selectedWorkers = _confirmedInviteWorkers;

    if (selectedWorkers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFFEF4444),
          content: Text(
            'Please select or add at least 1 worker to proceed.',
            style: GoogleFonts.outfit(color: Colors.white),
          ),
        ),
      );
      return;
    }

    if (_selectedMeetingTypeIndex == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFFEF4444),
          content: Text(
            'Please select a Meeting Type before proceeding.',
            style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.w600),
          ),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final loc = RealtimeLocationService.instance.currentLocation;
      final radius = _parsedRadiusMeters;
      final activeType = _meetingTypes[_selectedMeetingTypeIndex!];

      final meetingData = <String, dynamic>{
        'title': activeType.title,
        'meeting_type': activeType.title,
        'shift': _selectedShift,
        'meeting_date': '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}',
        'meeting_time': _formatTime(_selectedTime),
        'location_name': _locationController.text.trim().isNotEmpty
            ? _locationController.text.trim()
            : _siteController.text.trim(),
        'chairperson_name': _chairpersonController.text.trim(),
        'topics': _topicsController.text.trim(),
        'project_id': _selectedProjectId,
        'project_name': _projectController.text.trim(),
        'site_id': _selectedSiteId,
        'site_name': _siteController.text.trim(),
        'contractor': _contractorController.text.trim(),
        'sub_contractor': _selectedSubcontractors.isNotEmpty
            ? _selectedSubcontractors.join(', ')
            : _subcontractorController.text.trim(),
        'subcontractor': _selectedSubcontractors.isNotEmpty
            ? _selectedSubcontractors.join(', ')
            : _subcontractorController.text.trim(),
        'subcontractors': _selectedSubcontractors.toList(),
        'tbm_no': _tbmNoController.text.trim(),
        'discussed_topics': _discussedTopics.toList(),
        'mandatory_reminders': _mandatoryReminders.map((r) => r.toJson()).toList(),
        'safety_health_provisions': _provisionsJson(),
        'hazards': _linesOf(_hazardsController),
        'ppe_required': _linesOf(_ppeController),
        'radius_meters': radius,
        if (_pickedLatitude != null || loc != null)
          'latitude': _pickedLatitude ?? loc?.latitude,
        if (_pickedLongitude != null || loc != null)
          'longitude': _pickedLongitude ?? loc?.longitude,
        'attendees': selectedWorkers.map((w) => {
          'user_id': w.id,
          'worker_name': w.name,
          'trade_or_role': w.role,
          'subcontractor_name': w.company,
          'distance_meters': w.distanceMeters,
        }).toList(),
      };

      if (_savedMeetingId != null && _savedMeetingId!.isNotEmpty) {
        await ApiService.updateToolboxMeeting(_savedMeetingId!, meetingData);
        for (final w in selectedWorkers) {
          if (!_attendeeDetailsMap.containsKey(w.id)) {
            await ApiService.addToolboxAttendee(_savedMeetingId!, {
              'user_id': w.id,
              'worker_name': w.name,
              'trade_or_role': w.role,
              'subcontractor_name': w.company,
              'distance_meters': w.distanceMeters,
            });
          }
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: const Color(0xFF10B981),
              content: Text(
                'Meeting updated & ${selectedWorkers.length} attendees synced! ✓',
                style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.w600),
              ),
              duration: const Duration(seconds: 3),
            ),
          );
          setState(() {
            _currentTabIndex = 2; // Advance to Invite tab
          });
        }
      } else {
        final res = await ApiService.createToolboxMeeting(meetingData);
        if (res['success'] == true) {
          _savedMeetingId = res['data']?['id']?.toString();
          // Use the TBM number the server gave this meeting
          final savedTbmNo = res['data']?['tbm_no']?.toString().trim();
          if (savedTbmNo != null && savedTbmNo.isNotEmpty) {
            _tbmNoController.text = savedTbmNo;
          }
          // Clear Setup form so it remains blank for future meetings
          _locationController.clear();
          _topicsController.clear();
          _hazardsController.clear();
          _ppeController.clear();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                backgroundColor: const Color(0xFF10B981),
                content: Text(
                  'Meeting synced & ${selectedWorkers.length} attendees logged! ✓',
                  style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.w600),
                ),
                duration: const Duration(seconds: 3),
              ),
            );
            setState(() {
              _currentTabIndex = 2; // Advance to Invite tab
            });
          }
        } else {
          // Not saved on the server, so workers would never receive it. Stay here.
          _showMeetingSaveError(res['error']?.toString());
        }
      }
    } catch (e) {
      _showMeetingSaveError(e.toString());
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isMeetingCompleted) {
      return Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        body: _buildMeetingCompleteContent(),
      );
    }

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: const Color(0xFFF1F5F9),
      drawer: CompanyAdminDrawer(
        user: widget.user,
        activeItem: 'Toolbox Meeting',
        onItemSelected: _handleDrawerSelection,
        onLogout: () => _showLogoutDialog(context),
      ),
      body: Column(
        children: [
          // Navy Top Header with [≡] iSafety, Title & Stepper
          _buildTopNavyHeader(),

          // Main Scrollable Content
          Expanded(
            child: _buildCurrentTabContent(),
          ),

          // Bottom Action Button: Confirm, Proceed, etc.
          // (Tab 0 uses the compact "Next" button in the content area; Tab 7 is past meetings)
          if (_currentTabIndex != 0 && _currentTabIndex != 7) _buildBottomAction(),
        ],
      ),
    );
  }

  // ----------------------------------------------------
  // TOP NAVY HEADER
  // ----------------------------------------------------
  Widget _buildTopNavyHeader() {
    final activeTypeName = _selectedMeetingTypeIndex != null
        ? _meetingTypes[_selectedMeetingTypeIndex!].title
        : 'Toolbox Meeting';

    return Container(
      color: const Color(0xFF09112A),
      child: SafeArea(
        bottom: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Row 1: [≡] iSafety logo + [Company Admin] pill badge
                  Row(
                    children: [
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () {
                            _scaffoldKey.currentState?.openDrawer();
                          },
                          borderRadius: BorderRadius.circular(9),
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: const Color(0xFF1E293B).withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(
                                color: const Color(0xFF334155).withValues(alpha: 0.4),
                                width: 1,
                              ),
                            ),
                            child: const Center(
                              child: Icon(
                                Icons.menu_rounded,
                                color: Colors.white,
                                size: 21,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),

                      Text(
                        'iSafety',
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(width: 10),

                      // Pill Badge (Company Admin)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFBE185D).withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: const Color(0xFFBE185D).withValues(alpha: 0.6),
                            width: 1,
                          ),
                        ),
                        child: Text(
                          _roleName,
                          style: GoogleFonts.outfit(
                            color: const Color(0xFFF472B6),
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Divider line
                  Container(
                    height: 1,
                    width: double.infinity,
                    color: const Color(0xFF1E293B),
                  ),
                  const SizedBox(height: 12),

                  // Row 2: Circular Back Button + Title & Subtitle
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () {
                            if (_currentTabIndex > 0) {
                              setState(() => _currentTabIndex = 0);
                            } else if (widget.onBack != null) {
                              widget.onBack!();
                            } else {
                              Navigator.of(context).pop();
                            }
                          },
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: const Color(0xFF1E293B).withValues(alpha: 0.7),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFF334155).withValues(alpha: 0.5),
                                width: 1,
                              ),
                            ),
                            child: const Center(
                              child: Icon(
                                Icons.arrow_back_ios_new_rounded,
                                color: Colors.white,
                                size: 14,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),

                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'AI Toolbox Meeting',
                              style: GoogleFonts.outfit(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              activeTypeName,
                              style: GoogleFonts.outfit(
                                color: const Color(0xFF94A3B8),
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),


                    ],
                  ),
                ],
              ),
            ),

            // Stepper Tabs Bar
            _buildStepperTabs(),
          ],
        ),
      ),
    );
  }

  // ----------------------------------------------------
  // STEPPER TABS
  // ----------------------------------------------------
  Widget _buildStepperTabs() {
    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.only(top: 2),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: _tabs.asMap().entries.map((entry) {
            final idx = entry.key;
            final title = entry.value;
            final isSelected = _currentTabIndex == idx;

            return InkWell(
              onTap: () {
                if (idx == 6) {
                  // Validate attendance before allowing access to Sign tab
                  final invited = _confirmedInviteWorkers;
                  if (invited.isNotEmpty) {
                    final unmarked = invited.where((w) => _workerAttendanceMap[w.id] == null || _workerAttendanceMap[w.id]!.isEmpty).toList();
                    if (unmarked.isNotEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: const Color(0xFFEF4444),
                          behavior: SnackBarBehavior.floating,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          content: Row(
                            children: [
                              const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Please mark attendance (P or A) for all ${invited.length} workers before proceeding to Signatures.',
                                  style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                      return;
                    }
                  }
                  if (_savedMeetingId != null && _savedMeetingId!.isNotEmpty) {
                    ApiService.updateToolboxAttendance(_savedMeetingId!, _workerAttendanceMap);
                  }
                }
                setState(() => _currentTabIndex = idx);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: isSelected ? const Color(0xFFF97316) : Colors.transparent,
                      width: 2.5,
                    ),
                  ),
                ),
                child: Text(
                  title,
                  style: GoogleFonts.outfit(
                    color: isSelected ? const Color(0xFFF97316) : const Color(0xFF94A3B8),
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  // ----------------------------------------------------
  // MEETING CONDUCTORS / CHAIRPERSON PICKER
  // ----------------------------------------------------
  List<Map<String, String>> get _availableConductors {
    final List<Map<String, String>> list = [];
    final Set<String> seen = {};

    // 1. Verified Meeting Conductors (Supervisors, Safety Officers, Managers & Superadmin only)
    final conductors = [
      {'name': 'Manikandan', 'role': 'Superadmin', 'company': 'Internal'},
      {'name': 'Balaji', 'role': 'Supervisor', 'company': 'Internal'},
      {'name': 'Naveen', 'role': 'Safety Officer', 'company': 'Internal'},
      {'name': 'Aravinth', 'role': 'Safety Officer', 'company': 'L & T'},
      {'name': 'Kumar', 'role': 'Manager', 'company': 'Internal'},
    ];
    for (final c in conductors) {
      if (!seen.contains(c['name']!.toLowerCase())) {
        list.add(c);
        seen.add(c['name']!.toLowerCase());
      }
    }

    // 2. Currently logged-in user (only if they hold an Admin / Supervisor / Safety Lead role)
    final currentName = (widget.user?['name'] ?? widget.user?['username'] ?? '').toString().trim();
    final currentRole = (widget.user?['role'] ?? widget.user?['signin_role_name'] ?? '').toString().trim();
    final currentEmployer = (widget.user?['employer'] ?? widget.user?['company'] ?? 'Internal').toString().trim();
    if (currentName.isNotEmpty && !seen.contains(currentName.toLowerCase())) {
      final rLower = currentRole.toLowerCase();
      final isLead = rLower.contains('superadmin') ||
          rLower.contains('admin') ||
          rLower.contains('supervisor') ||
          rLower.contains('safety') ||
          rLower.contains('manager') ||
          rLower.contains('wsho');
      if (isLead) {
        list.add({
          'name': currentName,
          'role': currentRole.isNotEmpty ? currentRole : 'Superadmin',
          'company': currentEmployer.isNotEmpty ? currentEmployer : 'Internal',
        });
        seen.add(currentName.toLowerCase());
      }
    }

    // 3. Strictly filter any other user from backend:
    // Only include if their designated role is explicitly a Supervisor / Safety Officer / Manager / Admin.
    // Exclude general users, field engineers, field officers, workers, welders etc.
    for (final u in ApiService.cachedUsersList) {
      final name = u.name.trim();
      final roleLower = u.role.trim().toLowerCase();
      final signinLower = (u.signinRoleName ?? '').trim().toLowerCase();

      final isConductor = roleLower.contains('supervisor') ||
          roleLower.contains('safety officer') ||
          roleLower.contains('wsho') ||
          roleLower.contains('manager') ||
          signinLower.contains('superadmin');

      final isWorkerOrGeneralUser = roleLower.contains('field') ||
          roleLower.contains('worker') ||
          roleLower.contains('welder') ||
          roleLower.contains('engineer') ||
          roleLower == 'user' ||
          (signinLower == 'user' && !isConductor);

      if (isConductor && !isWorkerOrGeneralUser && name.isNotEmpty && !seen.contains(name.toLowerCase())) {
        list.add({
          'name': name,
          'role': u.role.isNotEmpty ? u.role : 'Supervisor',
          'company': u.company.isNotEmpty ? u.company : 'Internal',
        });
        seen.add(name.toLowerCase());
      }
    }

    return list;
  }

  String get _currentConductorRole {
    if (_selectedConductorRole != null && _selectedConductorRole!.isNotEmpty) {
      return _selectedConductorRole!;
    }
    final name = _chairpersonController.text.trim().toLowerCase();
    for (final c in _availableConductors) {
      if ((c['name'] ?? '').trim().toLowerCase() == name) {
        return '${c['role']} · ${c['company']}';
      }
    }
    return 'Superadmin · Internal';
  }

  void _showChairpersonSelectionSheet() {
    final searchCtrl = TextEditingController();
    final customNameCtrl = TextEditingController();
    bool isCustomMode = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (sheetCtx, setModalState) {
            final query = searchCtrl.text.trim().toLowerCase();
            final all = _availableConductors;
            final filtered = query.isEmpty
                ? all
                : all.where((c) {
                    final n = (c['name'] ?? '').toLowerCase();
                    final r = (c['role'] ?? '').toLowerCase();
                    final cmp = (c['company'] ?? '').toLowerCase();
                    return n.contains(query) || r.contains(query) || cmp.contains(query);
                  }).toList();

            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.80,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 12),
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFCBD5E1),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Header
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: const Color(0xFFEEF2FF),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.badge_rounded,
                            size: 20,
                            color: Color(0xFF4F46E5),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Select Meeting Conductor',
                                style: GoogleFonts.outfit(
                                  color: const Color(0xFF0F172A),
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                'Chairperson / Supervisor leading this briefing',
                                style: GoogleFonts.outfit(
                                  color: const Color(0xFF64748B),
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          icon: const Icon(Icons.close_rounded, size: 20),
                          color: const Color(0xFF94A3B8),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  if (!isCustomMode) ...[
                    // Search bar
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Container(
                        height: 42,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.search_rounded, size: 18, color: Color(0xFF94A3B8)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: searchCtrl,
                                onChanged: (_) => setModalState(() {}),
                                style: GoogleFonts.outfit(fontSize: 13, color: const Color(0xFF0F172A)),
                                decoration: const InputDecoration(
                                  hintText: 'Search conductor or role...',
                                  border: InputBorder.none,
                                  isDense: true,
                                ),
                              ),
                            ),
                            if (searchCtrl.text.isNotEmpty)
                              GestureDetector(
                                onTap: () {
                                  searchCtrl.clear();
                                  setModalState(() {});
                                },
                                child: const Icon(Icons.cancel_rounded, size: 16, color: Color(0xFF94A3B8)),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Divider(height: 1, color: Color(0xFFF1F5F9)),

                    // List of conductors
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                        itemCount: filtered.length,
                        separatorBuilder: (context, index) => const Divider(height: 1, color: Color(0xFFF8FAFC)),
                        itemBuilder: (_, i) {
                          final item = filtered[i];
                          final name = item['name'] ?? '';
                          final role = item['role'] ?? 'Conductor';
                          final comp = item['company'] ?? 'Internal';
                          final isSelected = _chairpersonController.text.trim().toLowerCase() == name.trim().toLowerCase();
                          final initials = name.trim().split(RegExp(r'\s+')).take(2).map((w) => w.isNotEmpty ? w[0].toUpperCase() : '').join();

                          return InkWell(
                            onTap: () {
                              setState(() {
                                _chairpersonController.text = name;
                                _selectedConductorRole = '$role · $comp';
                              });
                              Navigator.of(ctx).pop();
                            },
                            borderRadius: BorderRadius.circular(12),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                              child: Row(
                                children: [
                                  Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      color: isSelected ? const Color(0xFFE0E7FF) : const Color(0xFFFEF3C7),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      initials.isNotEmpty ? initials : 'C',
                                      style: GoogleFonts.outfit(
                                        color: isSelected ? const Color(0xFF4338CA) : const Color(0xFF92400E),
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          name,
                                          style: GoogleFonts.outfit(
                                            color: const Color(0xFF0F172A),
                                            fontSize: 14,
                                            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Row(
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFF1F5F9),
                                                borderRadius: BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                role,
                                                style: GoogleFonts.outfit(
                                                  color: const Color(0xFF475569),
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              comp,
                                              style: GoogleFonts.outfit(
                                                color: const Color(0xFF94A3B8),
                                                fontSize: 11,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (isSelected)
                                    const Icon(
                                      Icons.check_circle_rounded,
                                      color: Color(0xFF4F46E5),
                                      size: 20,
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),

                    // Custom conductor option
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                      child: InkWell(
                        onTap: () {
                          customNameCtrl.text = _chairpersonController.text;
                          setModalState(() => isCustomMode = true);
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                          decoration: BoxDecoration(
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.edit_note_rounded, size: 18, color: Color(0xFF4F46E5)),
                              const SizedBox(width: 8),
                              Text(
                                '+ Type custom conductor name',
                                style: GoogleFonts.outfit(
                                  color: const Color(0xFF4F46E5),
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ] else ...[
                    // Custom Name Input Mode
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Enter Custom Conductor Name',
                            style: GoogleFonts.outfit(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF475569),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            height: 46,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFFCBD5E1)),
                            ),
                            child: TextField(
                              controller: customNameCtrl,
                              autofocus: true,
                              style: GoogleFonts.outfit(fontSize: 14, fontWeight: FontWeight.w600),
                              decoration: const InputDecoration(
                                border: InputBorder.none,
                                hintText: 'e.g. David Lee',
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () => setModalState(() => isCustomMode = false),
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(vertical: 12),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  ),
                                  child: Text('Back to List', style: GoogleFonts.outfit(fontWeight: FontWeight.w600)),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: () {
                                    final customName = customNameCtrl.text.trim();
                                    if (customName.isNotEmpty) {
                                      setState(() {
                                        _chairpersonController.text = customName;
                                        _selectedConductorRole = 'Custom Conductor';
                                      });
                                    }
                                    Navigator.of(ctx).pop();
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF1E1B4B),
                                    padding: const EdgeInsets.symmetric(vertical: 12),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  ),
                                  child: Text('Confirm', style: GoogleFonts.outfit(fontWeight: FontWeight.w700, color: Colors.white)),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],

                  SizedBox(height: MediaQuery.of(ctx).padding.bottom + 12),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showProjectSelectionSheet() {
    final searchCtrl = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (sheetCtx, setModalState) {
            final query = searchCtrl.text.trim().toLowerCase();
            final projs = (ApiService.cachedProjects ?? []).where((p) {
              if (query.isEmpty) return true;
              return p.name.toLowerCase().contains(query) ||
                  (p.location ?? '').toLowerCase().contains(query) ||
                  (p.code ?? '').toLowerCase().contains(query);
            }).toList();

            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.75,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 12),
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFCBD5E1),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Select Project',
                              style: GoogleFonts.outfit(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                            Text(
                              'Active construction and site projects',
                              style: GoogleFonts.outfit(
                                color: const Color(0xFF64748B),
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          icon: const Icon(Icons.close_rounded, size: 20),
                          color: const Color(0xFF94A3B8),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Container(
                      height: 42,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.search_rounded, size: 18, color: Color(0xFF94A3B8)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: searchCtrl,
                              onChanged: (_) => setModalState(() {}),
                              style: GoogleFonts.outfit(fontSize: 13, color: const Color(0xFF0F172A)),
                              decoration: const InputDecoration(
                                hintText: 'Search project name or site...',
                                border: InputBorder.none,
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Flexible(
                    child: projs.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              children: [
                                Text(
                                  'No other projects found',
                                  style: GoogleFonts.outfit(
                                    color: const Color(0xFF94A3B8),
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                InkWell(
                                  onTap: () {
                                    setState(() {
                                      _projectController.text = 'Bedok North Infrastructure Project';
                                      _selectedProjectId = null;
                                      _siteController.clear();
                                      _selectedSiteId = null;
                                      _sitesForSelectedProject = [];
                                    });
                                    Navigator.of(ctx).pop();
                                    _fetchSitesForProject('', 'Bedok North Infrastructure Project');
                                  },
                                  child: Text(
                                    'Use: Bedok North Infrastructure Project',
                                    style: GoogleFonts.outfit(
                                      color: const Color(0xFF4F46E5),
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            itemCount: projs.length,
                            separatorBuilder: (context, index) =>
                                const Divider(height: 1, color: Color(0xFFF1F5F9)),
                            itemBuilder: (context, idx) {
                              final p = projs[idx];
                              final isSelected = _selectedProjectId == p.id ||
                                  _projectController.text.trim() == p.name;
                              return InkWell(
                                onTap: () {
                                  setState(() {
                                    _projectController.text = p.name;
                                    _selectedProjectId = p.id;
                                    _siteController.clear();
                                    _selectedSiteId = null;
                                    _sitesForSelectedProject = [];
                                    if (p.location != null &&
                                        p.location!.trim().isNotEmpty &&
                                        _locationController.text.isEmpty) {
                                      _locationController.text = p.location!.trim();
                                    }
                                  });
                                  Navigator.of(ctx).pop();
                                  _fetchSitesForProject(p.id, p.name);
                                },
                                borderRadius: BorderRadius.circular(10),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 11),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 36,
                                        height: 36,
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? const Color(0xFF4F46E5)
                                              : const Color(0xFFEEF2FF),
                                          borderRadius:
                                              BorderRadius.circular(9),
                                        ),
                                        child: Icon(
                                          Icons.business_rounded,
                                          size: 18,
                                          color: isSelected
                                              ? Colors.white
                                              : const Color(0xFF4F46E5),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              p.name,
                                              style: GoogleFonts.outfit(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w700,
                                                color: const Color(0xFF0F172A),
                                              ),
                                            ),
                                            Text(
                                              p.location ?? 'Active Site Project',
                                              style: GoogleFonts.outfit(
                                                color: const Color(0xFF64748B),
                                                fontSize: 11,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (isSelected)
                                        const Icon(
                                          Icons.check_circle_rounded,
                                          color: Color(0xFF4F46E5),
                                          size: 20,
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                  SizedBox(height: MediaQuery.of(ctx).padding.bottom + 12),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _fetchSitesForProject(String projectId, String projectName) async {
    setState(() => _isLoadingSites = true);
    try {
      final token = widget.user?['token'] ?? widget.user?['accessToken'];
      final sites = await ApiService.fetchSitesForProjectApi(
        projectId: projectId,
        token: token?.toString(),
        projectName: projectName,
      );
      if (mounted) {
        setState(() {
          _sitesForSelectedProject = sites;
          _isLoadingSites = false;
          if (sites.length == 1 && _selectedSiteId == null) {
            _selectedSiteId = sites.first.siteId;
            _siteController.text = sites.first.name;
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingSites = false);
      }
    }
  }

  void _showSiteSelectionSheet() {
    if (_selectedProjectId == null && _projectController.text.trim().isEmpty) {
      AppToast.info(context, 'Please select a Project first.', title: 'Select Project');
      _showProjectSelectionSheet();
      return;
    }

    final searchCtrl = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (sheetCtx, setModalState) {
            final query = searchCtrl.text.trim().toLowerCase();
            final sites = _sitesForSelectedProject.where((s) {
              if (query.isEmpty) return true;
              return s.name.toLowerCase().contains(query) ||
                  s.description.toLowerCase().contains(query);
            }).toList();

            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.75,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 12),
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFCBD5E1),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Select Site',
                                style: GoogleFonts.outfit(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFF0F172A),
                                ),
                              ),
                              Text(
                                'Sites under: ${_projectController.text.trim().isNotEmpty ? _projectController.text.trim() : "Selected Project"}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.outfit(
                                  color: const Color(0xFF64748B),
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          icon: const Icon(Icons.close_rounded, size: 20),
                          color: const Color(0xFF94A3B8),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Container(
                      height: 42,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.search_rounded, size: 18, color: Color(0xFF94A3B8)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: searchCtrl,
                              onChanged: (_) => setModalState(() {}),
                              style: GoogleFonts.outfit(fontSize: 13, color: const Color(0xFF0F172A)),
                              decoration: const InputDecoration(
                                hintText: 'Search site name or zone...',
                                border: InputBorder.none,
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_isLoadingSites)
                    const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(
                        child: CircularProgressIndicator(color: Color(0xFF4F46E5)),
                      ),
                    )
                  else
                    Flexible(
                      child: sites.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                children: [
                                  Icon(Icons.location_off_outlined, size: 36, color: Colors.grey.shade400),
                                  const SizedBox(height: 8),
                                  Text(
                                    'No specific sites found for this project',
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.outfit(
                                      color: const Color(0xFF64748B),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  InkWell(
                                    onTap: () {
                                      setState(() {
                                        _siteController.text = 'Main Site (${_projectController.text.trim()})';
                                        _selectedSiteId = null;
                                        if (_locationController.text.isEmpty) {
                                          _locationController.text = _siteController.text;
                                        }
                                      });
                                      Navigator.of(ctx).pop();
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFEEF2FF),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        'Use: Main Site',
                                        style: GoogleFonts.outfit(
                                          color: const Color(0xFF4F46E5),
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              itemCount: sites.length,
                              separatorBuilder: (context, index) =>
                                  const Divider(height: 1, color: Color(0xFFF1F5F9)),
                              itemBuilder: (context, idx) {
                                final s = sites[idx];
                                final isSelected = _selectedSiteId == s.siteId ||
                                    _siteController.text.trim() == s.name;
                                return InkWell(
                                  onTap: () {
                                    setState(() {
                                      _siteController.text = s.name;
                                      _selectedSiteId = s.siteId;
                                      if (_locationController.text.isEmpty) {
                                        _locationController.text = s.name;
                                      }
                                    });
                                    Navigator.of(ctx).pop();
                                  },
                                  borderRadius: BorderRadius.circular(10),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 11),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 36,
                                          height: 36,
                                          decoration: BoxDecoration(
                                            color: isSelected
                                                ? const Color(0xFF059669)
                                                : const Color(0xFFECFDF5),
                                            borderRadius: BorderRadius.circular(9),
                                          ),
                                          child: Icon(
                                            Icons.location_on_rounded,
                                            size: 18,
                                            color: isSelected
                                                ? Colors.white
                                                : const Color(0xFF059669),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                s.name,
                                                style: GoogleFonts.outfit(
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: const Color(0xFF0F172A),
                                                ),
                                              ),
                                              if (s.description.isNotEmpty)
                                                Text(
                                                  s.description,
                                                  style: GoogleFonts.outfit(
                                                    color: const Color(0xFF64748B),
                                                    fontSize: 11.5,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        if (isSelected)
                                          const Icon(
                                            Icons.check_circle_rounded,
                                            color: Color(0xFF059669),
                                            size: 20,
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  SizedBox(height: MediaQuery.of(ctx).padding.bottom + 12),
                ],
              ),
            );
          },
        );
      },
    );
  }

  String get _contractorSubcontractorDisplayText {
    final contractor = _contractorController.text.trim();
    final subCount = _selectedSubcontractors.length;
    if (contractor.isEmpty && subCount == 0) {
      return 'Select Contractor / Subcontractor';
    }
    if (contractor.isNotEmpty && subCount == 0) {
      return contractor;
    }
    if (contractor.isEmpty && subCount > 0) {
      return subCount == 1 ? _selectedSubcontractors.first : '$subCount Subcontractors';
    }
    return '$contractor + $subCount Subcon${subCount > 1 ? "s" : ""}';
  }

  void _showContractorSubcontractorSelectionSheet() {
    final searchCtrl = TextEditingController();
    final customNameCtrl = TextEditingController();
    bool isCustomMode = false;
    String customType = 'Subcontractor'; // 'Contractor' or 'Subcontractor'

    // Temporary selections while sheet is open
    // Main Contractor is our own company (fixed); subcontractors are chosen from the list
    final ownCompany = _ownCompanyName;
    String tempContractor = ownCompany.isNotEmpty ? ownCompany : _contractorController.text.trim();
    final tempSubcontractors = Set<String>.from(_selectedSubcontractors);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (sheetCtx, setModalState) {
            final query = searchCtrl.text.trim().toLowerCase();
            final allSubcons = _registeredSubcontractors
                .where((c) => tempContractor.isEmpty || c.toLowerCase().trim() != tempContractor.toLowerCase().trim())
                .toList();
            // Auto-exclude selected Main Contractor from Subcontractors set
            if (tempContractor.isNotEmpty) {
              tempSubcontractors.removeWhere((s) => s.toLowerCase().trim() == tempContractor.toLowerCase().trim());
            }
            final filteredSubcons = query.isEmpty
                ? allSubcons
                : allSubcons.where((c) => c.toLowerCase().contains(query)).toList();

            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.85,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 12),
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFCBD5E1),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),

                  // Header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Contractor / Subcontractor',
                              style: GoogleFonts.outfit(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                            Text(
                              '1 Main Contractor • Multiple Subcontractors',
                              style: GoogleFonts.outfit(
                                color: const Color(0xFF64748B),
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          icon: const Icon(Icons.close_rounded, size: 20),
                          color: const Color(0xFF94A3B8),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  if (!isCustomMode) ...[
                    // 1. MAIN CONTRACTOR SECTION (Single select)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                'MAIN CONTRACTOR (1 COMPANY)',
                                style: GoogleFonts.outfit(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFF1D4ED8),
                                  letterSpacing: 0.5,
                                ),
                              ),
                              const Spacer(),
                              if (ownCompany.isNotEmpty)
                                const Icon(Icons.lock_outline_rounded, size: 14, color: Color(0xFF94A3B8))
                              else if (tempContractor.isNotEmpty)
                                InkWell(
                                  onTap: () => setModalState(() => tempContractor = ''),
                                  child: Text(
                                    'Clear',
                                    style: GoogleFonts.outfit(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFFEF4444),
                                    ),
                                  ),
                                )
                              else
                                InkWell(
                                  onTap: () => setModalState(() {
                                    isCustomMode = true;
                                    customType = 'Contractor';
                                  }),
                                  child: Text(
                                    '+ Custom',
                                    style: GoogleFonts.outfit(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF1D4ED8),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: tempContractor.isNotEmpty
                                    ? const Color(0xFF93C5FD)
                                    : const Color(0xFFE2E8F0),
                              ),
                            ),
                            // Read-only: one company = one Main Contractor (not picked from the subcontractor list)
                            child: InkWell(
                              onTap: ownCompany.isNotEmpty || tempContractor.isNotEmpty
                                  ? null
                                  : () => setModalState(() {
                                        isCustomMode = true;
                                        customType = 'Contractor';
                                      }),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.business_rounded,
                                      size: 16,
                                      color: tempContractor.isNotEmpty ? const Color(0xFF1D4ED8) : const Color(0xFF64748B),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        tempContractor.isNotEmpty ? tempContractor : 'Tap to enter your company name',
                                        style: GoogleFonts.outfit(
                                          fontSize: 13,
                                          fontWeight: tempContractor.isNotEmpty ? FontWeight.w600 : FontWeight.w400,
                                          color: tempContractor.isNotEmpty ? const Color(0xFF0F172A) : const Color(0xFF94A3B8),
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),

                    // 2. SUBCONTRACTORS SECTION (Multi select)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'SUBCONTRACTOR(S) (MULTI-SELECT)',
                            style: GoogleFonts.outfit(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF006837),
                              letterSpacing: 0.5,
                            ),
                          ),
                          Row(
                            children: [
                              Text(
                                '${tempSubcontractors.length} of ${allSubcons.length}',
                                style: GoogleFonts.outfit(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF64748B),
                                ),
                              ),
                              const SizedBox(width: 8),
                              TextButton(
                                onPressed: () {
                                  setModalState(() {
                                    if (tempSubcontractors.length == allSubcons.length) {
                                      tempSubcontractors.clear();
                                    } else {
                                      tempSubcontractors.addAll(allSubcons);
                                    }
                                  });
                                },
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  minimumSize: Size.zero,
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: Text(
                                  tempSubcontractors.length == allSubcons.length ? 'Clear All' : 'Select All',
                                  style: GoogleFonts.outfit(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF006837),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),

                    // Search Subcontractors Bar
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Container(
                        height: 40,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.search_rounded, size: 16, color: Color(0xFF94A3B8)),
                            const SizedBox(width: 6),
                            Expanded(
                              child: TextField(
                                controller: searchCtrl,
                                onChanged: (_) => setModalState(() {}),
                                style: GoogleFonts.outfit(fontSize: 12.5, color: const Color(0xFF0F172A)),
                                decoration: const InputDecoration(
                                  hintText: 'Search subcontractors...',
                                  border: InputBorder.none,
                                  isDense: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),

                    // Subcontractors List with Checkboxes
                    Flexible(
                      child: filteredSubcons.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.all(20),
                              child: Text(
                                'No subcontractor matches "$query"',
                                style: GoogleFonts.outfit(
                                  color: const Color(0xFF94A3B8),
                                  fontSize: 12.5,
                                ),
                              ),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                              itemCount: filteredSubcons.length,
                              separatorBuilder: (context, index) =>
                                  const Divider(height: 1, color: Color(0xFFF1F5F9)),
                              itemBuilder: (context, idx) {
                                final company = filteredSubcons[idx];
                                final isSelected = tempSubcontractors.contains(company);
                                return InkWell(
                                  onTap: () {
                                    setModalState(() {
                                      if (isSelected) {
                                        tempSubcontractors.remove(company);
                                      } else {
                                        tempSubcontractors.add(company);
                                      }
                                    });
                                  },
                                  borderRadius: BorderRadius.circular(10),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 9),
                                    child: Row(
                                      children: [
                                        Icon(
                                          isSelected
                                              ? Icons.check_box_rounded
                                              : Icons.check_box_outline_blank_rounded,
                                          color: isSelected
                                              ? const Color(0xFF006837)
                                              : const Color(0xFF94A3B8),
                                          size: 20,
                                        ),
                                        const SizedBox(width: 10),
                                        Container(
                                          width: 28,
                                          height: 28,
                                          decoration: BoxDecoration(
                                            color: isSelected
                                                ? const Color(0xFFECFDF5)
                                                : const Color(0xFFF1F5F9),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          alignment: Alignment.center,
                                          child: Text(
                                            company.isNotEmpty ? company[0].toUpperCase() : 'S',
                                            style: GoogleFonts.outfit(
                                              color: isSelected
                                                  ? const Color(0xFF006837)
                                                  : const Color(0xFF475569),
                                              fontSize: 12,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            company,
                                            style: GoogleFonts.outfit(
                                              fontSize: 13,
                                              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                                              color: const Color(0xFF0F172A),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),

                    // Bottom Bar: Add Custom link + Confirm Button
                    Padding(
                      padding: EdgeInsets.fromLTRB(20, 8, 20, MediaQuery.of(ctx).padding.bottom + 12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          TextButton.icon(
                            onPressed: () => setModalState(() {
                              isCustomMode = true;
                              customType = 'Subcontractor';
                            }),
                            icon: const Icon(Icons.add_rounded, size: 18, color: Color(0xFF006837)),
                            label: Text(
                              'Add Custom Subcon',
                              style: GoogleFonts.outfit(
                                color: const Color(0xFF006837),
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          ElevatedButton(
                            onPressed: () {
                              setState(() {
                                _contractorController.text = tempContractor;
                                _selectedSubcontractors.clear();
                                _selectedSubcontractors.addAll(tempSubcontractors);
                                _subcontractorController.text = _selectedSubcontractors.join(', ');
                              });
                              Navigator.of(ctx).pop();
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF1E1B4B),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              elevation: 2,
                            ),
                            child: Text(
                              'Confirm Selection',
                              style: GoogleFonts.outfit(fontWeight: FontWeight.w700, fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    // Custom Add Form
                    Padding(
                      padding: EdgeInsets.fromLTRB(20, 10, 20, MediaQuery.of(ctx).padding.bottom + 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Enter $customType Name',
                            style: GoogleFonts.outfit(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF475569),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            height: 46,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFFCBD5E1)),
                            ),
                            child: TextField(
                              controller: customNameCtrl,
                              autofocus: true,
                              style: GoogleFonts.outfit(fontSize: 14, fontWeight: FontWeight.w600),
                              decoration: InputDecoration(
                                border: InputBorder.none,
                                hintText: customType == 'Contractor'
                                    ? 'e.g. Woh Hup Pte Ltd'
                                    : 'e.g. Apex Electricals Pte Ltd',
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              TextButton(
                                onPressed: () => setModalState(() => isCustomMode = false),
                                child: Text('Back to List', style: GoogleFonts.outfit(color: const Color(0xFF64748B))),
                              ),
                              const Spacer(),
                              ElevatedButton(
                                onPressed: () {
                                  final name = customNameCtrl.text.trim();
                                  if (name.isNotEmpty) {
                                    setModalState(() {
                                      if (customType == 'Contractor') {
                                        tempContractor = name;
                                      } else {
                                        tempSubcontractors.add(name);
                                        if (!_customSubcontractors.contains(name)) {
                                          _customSubcontractors.add(name);
                                        }
                                      }
                                      customNameCtrl.clear();
                                      isCustomMode = false;
                                    });
                                  }
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF006837),
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                child: Text('Add & Select', style: GoogleFonts.outfit(fontWeight: FontWeight.w700)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }



  void _onMeetingTypeChanged(int newIndex) {
    if (_selectedMeetingTypeIndex == newIndex) {
      // Toggle unselect when tapping the currently selected meeting type
      setState(() {
        _selectedMeetingTypeIndex = null;
        _syncTopicsController();
      });
      return;
    }
    setState(() {
      _selectedMeetingTypeIndex = newIndex;
      _syncTopicsController();
      // Fresh new meeting type: Clear previous attendees & selections so Invite/Ack/Att/Sign are empty
      _selectedWorkerIds.clear();
      _manualWorkers.clear();
      _manualWorkerIds.clear();
      _attendeeDetailsMap.clear();
      _workerAttendanceMap.clear();
      _workerSignaturesMap.clear();
      _discussedTopics.clear();
      _generatedBriefing = null;
      _savedMeetingId = null;
      _isMeetingCompleted = false;
    });
  }

  // ----------------------------------------------------
  // SETUP CONTENT (STEP 1)
  // ----------------------------------------------------
  Widget _buildSetupContent() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: ClampingScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
      children: [
        // MEETING DETAILS Card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: const [
              BoxShadow(
                color: Color(0x06000000),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'MEETING DETAILS',
                style: GoogleFonts.outfit(
                  color: const Color(0xFF64748B),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 14),

              // 1. Project / Site Linked Selection
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Project / Site',
                        style: GoogleFonts.outfit(
                          color: const Color(0xFF64748B),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 8),
                      // TBM No Tooltip Badge next to Project
                      Tooltip(
                        triggerMode: TooltipTriggerMode.tap,
                        message: _tbmNoController.text.trim().isNotEmpty
                            ? 'TBM No: ${_tbmNoController.text.trim()}'
                            : 'TBM No: Auto-generated on save',
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E1B4B),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        textStyle: GoogleFonts.outfit(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                        child: InkWell(
                          onTap: () {
                            if (_tbmNoController.text.trim().isEmpty) _loadNextTbmNo();
                          },
                          borderRadius: BorderRadius.circular(6),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: const Color(0xFFFDE68A)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.tag_rounded, size: 12, color: Color(0xFFD97706)),
                                const SizedBox(width: 3),
                                Text(
                                  _tbmNoController.text.trim().isNotEmpty
                                      ? _tbmNoController.text.trim()
                                      : 'TBM No',
                                  style: GoogleFonts.outfit(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFFB45309),
                                  ),
                                ),
                                const SizedBox(width: 3),
                                const Icon(Icons.info_outline_rounded, size: 11, color: Color(0xFFD97706)),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const Spacer(),
                      if (_isLoadingSites) ...[
                        const SizedBox(
                          width: 12,
                          height: 12,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF4F46E5)),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Loading sites...',
                          style: GoogleFonts.outfit(fontSize: 11, color: const Color(0xFF6366F1), fontWeight: FontWeight.w600),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 6),
                  // Project Selector Card
                  InkWell(
                    onTap: _showProjectSelectionSheet,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.business_rounded,
                            size: 16,
                            color: Color(0xFF4F46E5),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _projectController.text.trim().isNotEmpty
                                  ? _projectController.text.trim()
                                  : 'Select Project',
                              style: GoogleFonts.outfit(
                                color: _projectController.text.trim().isNotEmpty
                                    ? const Color(0xFF0F172A)
                                    : const Color(0xFF94A3B8),
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (_projectController.text.trim().isNotEmpty)
                            Container(
                              margin: const EdgeInsets.only(right: 6),
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEEF2FF),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: const Color(0xFFC7D2FE)),
                              ),
                              child: Text(
                                'PROJECT',
                                style: GoogleFonts.outfit(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFF4F46E5),
                                ),
                              ),
                            ),
                          const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 20,
                            color: Color(0xFF64748B),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Site Selector Card (Filtered by selected project)
                  InkWell(
                    onTap: _showSiteSelectionSheet,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: _selectedProjectId != null ? const Color(0xFFF8FAFC) : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _siteController.text.trim().isNotEmpty
                              ? const Color(0xFF059669).withValues(alpha: 0.5)
                              : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.location_city_rounded,
                            size: 16,
                            color: _selectedProjectId != null ? const Color(0xFF059669) : const Color(0xFF94A3B8),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _siteController.text.trim().isNotEmpty
                                  ? _siteController.text.trim()
                                  : (_selectedProjectId == null
                                      ? 'Select Project first to choose Site'
                                      : (_isLoadingSites
                                          ? 'Loading sites for project...'
                                          : (_sitesForSelectedProject.isEmpty
                                              ? 'No sites found (Tap to select/add)'
                                              : 'Select Site (${_sitesForSelectedProject.length} available)'))),
                              style: GoogleFonts.outfit(
                                color: _siteController.text.trim().isNotEmpty
                                    ? const Color(0xFF0F172A)
                                    : const Color(0xFF94A3B8),
                                fontSize: 13,
                                fontWeight: _siteController.text.trim().isNotEmpty ? FontWeight.w700 : FontWeight.w500,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (_siteController.text.trim().isNotEmpty)
                            Container(
                              margin: const EdgeInsets.only(right: 6),
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFECFDF5),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: const Color(0xFFA7F3D0)),
                              ),
                              child: Text(
                                'SITE',
                                style: GoogleFonts.outfit(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFF059669),
                                ),
                              ),
                            ),
                          const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 20,
                            color: Color(0xFF64748B),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // 2. Contractor / Subcontractor Single Field (Merged, not split)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Contractor / Subcontractor',
                        style: GoogleFonts.outfit(
                          color: const Color(0xFF64748B),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (_contractorController.text.trim().isNotEmpty || _selectedSubcontractors.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFFA7F3D0)),
                          ),
                          child: Text(
                            '${(_contractorController.text.trim().isNotEmpty ? 1 : 0) + _selectedSubcontractors.length}',
                            style: GoogleFonts.outfit(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF006837),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 6),
                  InkWell(
                    onTap: _showContractorSubcontractorSelectionSheet,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: (_contractorController.text.trim().isNotEmpty || _selectedSubcontractors.isNotEmpty)
                              ? const Color(0xFF006837)
                              : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.apartment_rounded,
                            size: 16,
                            color: (_contractorController.text.trim().isNotEmpty || _selectedSubcontractors.isNotEmpty)
                                ? const Color(0xFF006837)
                                : const Color(0xFF64748B),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _contractorSubcontractorDisplayText,
                              style: GoogleFonts.outfit(
                                color: (_contractorController.text.trim().isNotEmpty || _selectedSubcontractors.isNotEmpty)
                                    ? const Color(0xFF0F172A)
                                    : const Color(0xFF94A3B8),
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 20,
                            color: Color(0xFF64748B),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              // Selected Contractor & Subcontractors tags / chips
              if (_contractorController.text.trim().isNotEmpty || _selectedSubcontractors.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (_contractorController.text.trim().isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFBFDBFE)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.business_rounded, size: 12, color: Color(0xFF1D4ED8)),
                            const SizedBox(width: 4),
                            Text(
                              'Contractor: ${_contractorController.text.trim()}',
                              style: GoogleFonts.outfit(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF1D4ED8),
                              ),
                            ),
                            // Our own company is fixed, so no remove button for it
                            if (_ownCompanyName.isEmpty) ...[
                              const SizedBox(width: 4),
                              InkWell(
                                onTap: () {
                                  setState(() {
                                    _contractorController.clear();
                                  });
                                },
                                child: const Icon(
                                  Icons.close_rounded,
                                  size: 14,
                                  color: Color(0xFF1D4ED8),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ..._selectedSubcontractors.map((subcon) {
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFA7F3D0)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.engineering_outlined, size: 12, color: Color(0xFF006837)),
                            const SizedBox(width: 4),
                            Text(
                              subcon,
                              style: GoogleFonts.outfit(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF006837),
                              ),
                            ),
                            const SizedBox(width: 4),
                            InkWell(
                              onTap: () {
                                setState(() {
                                  _selectedSubcontractors.remove(subcon);
                                  _subcontractorController.text = _selectedSubcontractors.join(', ');
                                });
                              },
                              child: const Icon(
                                Icons.close_rounded,
                                size: 14,
                                color: Color(0xFF006837),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ],
              const SizedBox(height: 14),

              // 3. Date & Time Row
              Row(
                children: [
                  // Date Field
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Date',
                          style: GoogleFonts.outfit(
                            color: const Color(0xFF64748B),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        InkWell(
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _selectedDate,
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2035),
                            );
                            if (picked != null) {
                              setState(() {
                                _selectedDate = picked;
                              });
                            }
                          },
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            height: 44,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _formatDate(_selectedDate),
                                  style: GoogleFonts.outfit(
                                    color: const Color(0xFF0F172A),
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const Icon(
                                  Icons.calendar_today_outlined,
                                  size: 16,
                                  color: Color(0xFF64748B),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),

                  // Time Field
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Time',
                          style: GoogleFonts.outfit(
                            color: const Color(0xFF64748B),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        InkWell(
                          onTap: () async {
                            final picked = await showTimePicker(
                              context: context,
                              initialTime: _selectedTime,
                            );
                            if (picked != null) {
                              setState(() => _selectedTime = picked);
                            }
                          },
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            height: 44,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _formatTime(_selectedTime),
                                  style: GoogleFonts.outfit(
                                    color: const Color(0xFF0F172A),
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const Icon(
                                  Icons.access_time_rounded,
                                  size: 17,
                                  color: Color(0xFF64748B),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // 4. Location Field (with live GPS detection + Map picker)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Location',
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF64748B),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  InkWell(
                    onTap: _pickLocationOnMap,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.my_location_rounded,
                          size: 13,
                          color: _isLocatingGps ? const Color(0xFF94A3B8) : const Color(0xFF10B981),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _isLocatingGps ? 'Locating...' : 'Auto-detect GPS',
                          style: GoogleFonts.outfit(
                            color: _isLocatingGps ? const Color(0xFF94A3B8) : const Color(0xFF10B981),
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _locationController,
                        style: GoogleFonts.outfit(
                          color: const Color(0xFF0F172A),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          isDense: true,
                          hintText: 'Enter site address or tap GPS',
                          hintStyle: GoogleFonts.outfit(
                            color: const Color(0xFF94A3B8),
                            fontSize: 12,
                          ),
                          contentPadding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                    if (_isLocatingGps)
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF10B981)),
                      )
                    else
                      InkWell(
                        onTap: _pickLocationOnMap,
                        borderRadius: BorderRadius.circular(16),
                        child: const Tooltip(
                          message: 'Pick location on map',
                          child: Padding(
                            padding: EdgeInsets.all(4.0),
                            child: Icon(
                              Icons.my_location_rounded,
                              size: 17,
                              color: Color(0xFF10B981),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // 5. Conducted by Selector
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Conducted by',
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF64748B),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    'Tap to switch conductor',
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF94A3B8),
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              InkWell(
                onTap: _showChairpersonSelectionSheet,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  height: 52,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          _chairpersonController.text.trim().isNotEmpty
                              ? _chairpersonController.text.trim()[0].toUpperCase()
                              : 'C',
                          style: GoogleFonts.outfit(
                            color: const Color(0xFF92400E),
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _chairpersonController.text.trim().isNotEmpty
                                  ? _chairpersonController.text.trim()
                                  : 'Select Meeting Conductor',
                              style: GoogleFonts.outfit(
                                color: _chairpersonController.text.trim().isNotEmpty
                                    ? const Color(0xFF0F172A)
                                    : const Color(0xFF94A3B8),
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              _currentConductorRole,
                              style: GoogleFonts.outfit(
                                color: const Color(0xFF64748B),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w500,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 22,
                        color: Color(0xFF64748B),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // MEETING TYPE Card with Expand/Collapse Toggle
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _selectedMeetingTypeIndex != null
                  ? const Color(0xFFF59E0B)
                  : const Color(0xFFE2E8F0),
              width: _selectedMeetingTypeIndex != null ? 1.5 : 1,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x06000000),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              onTap: () {
                setState(() {
                  _isMeetingTypesExpanded = !_isMeetingTypesExpanded;
                });
              },
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    // Icon Box
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: _selectedMeetingTypeIndex != null
                            ? _meetingTypes[_selectedMeetingTypeIndex!].iconBg
                            : const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: Icon(
                          _selectedMeetingTypeIndex != null
                              ? _meetingTypes[_selectedMeetingTypeIndex!].icon
                              : Icons.groups_rounded,
                          color: _selectedMeetingTypeIndex != null
                              ? _meetingTypes[_selectedMeetingTypeIndex!].iconColor
                              : const Color(0xFFD97706),
                          size: 24,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),

                    // Label & Selected Type / Placeholder
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'MEETING TYPE',
                            style: GoogleFonts.outfit(
                              color: const Color(0xFF64748B),
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _selectedMeetingTypeIndex != null
                                ? _meetingTypes[_selectedMeetingTypeIndex!].title
                                : 'Select Meeting Type',
                            style: GoogleFonts.outfit(
                              color: _selectedMeetingTypeIndex != null
                                  ? const Color(0xFF0F172A)
                                  : const Color(0xFF94A3B8),
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (_selectedMeetingTypeIndex != null) ...[
                            const SizedBox(height: 5),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: _meetingTypes[_selectedMeetingTypeIndex!].durationBg,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    _meetingTypes[_selectedMeetingTypeIndex!].duration,
                                    style: GoogleFonts.outfit(
                                      color: _meetingTypes[_selectedMeetingTypeIndex!].durationColor,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEFF6FF),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    _meetingTypes[_selectedMeetingTypeIndex!].minAttendees,
                                    style: GoogleFonts.outfit(
                                      color: const Color(0xFF2563EB),
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),

                    // Arrow Icon
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: _isMeetingTypesExpanded
                            ? const Color(0xFFFEF3C7)
                            : const Color(0xFFF1F5F9),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Icon(
                          _isMeetingTypesExpanded
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                          size: 20,
                          color: _isMeetingTypesExpanded
                              ? const Color(0xFFD97706)
                              : const Color(0xFF64748B),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Meeting Type Cards
        if (_isMeetingTypesExpanded)
          ..._meetingTypes.asMap().entries.map((entry) {
          final idx = entry.key;
          final item = entry.value;
          final isSelected = _selectedMeetingTypeIndex == idx;
          final isExpanded = _expandedMeetingTypeIndex == idx;

          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Container(
              decoration: BoxDecoration(
                color: isSelected ? const Color(0xFFFFFDF8) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isSelected ? const Color(0xFFF59E0B) : const Color(0xFFE2E8F0),
                  width: isSelected ? 1.6 : 1,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x04000000),
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InkWell(
                      onTap: () => _onMeetingTypeChanged(idx),
                      borderRadius: BorderRadius.circular(12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Icon Box
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: item.iconBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Center(
                              child: Icon(item.icon, color: item.iconColor, size: 22),
                            ),
                          ),
                          const SizedBox(width: 12),

                          // Title & Subtitle
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  style: GoogleFonts.outfit(
                                    color: const Color(0xFF0F172A),
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  item.subtitle,
                                  style: GoogleFonts.outfit(
                                    color: const Color(0xFF64748B),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Radio Indicator
                          Padding(
                            padding: const EdgeInsets.only(top: 2, left: 8),
                            child: isSelected
                                ? Container(
                                    width: 22,
                                    height: 22,
                                    decoration: const BoxDecoration(
                                      color: Color(0xFFF59E0B),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Center(
                                      child: Icon(
                                        Icons.check_rounded,
                                        color: Colors.white,
                                        size: 15,
                                      ),
                                    ),
                                  )
                                : Container(
                                    width: 22,
                                    height: 22,
                                    decoration: BoxDecoration(
                                      color: Colors.transparent,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: const Color(0xFFCBD5E1),
                                        width: 1.5,
                                      ),
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Badges Row on Left, and Right Corner Down Open/Close Arrow
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Left: Badges Row (Duration + Min Attendees)
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                              decoration: BoxDecoration(
                                color: item.durationBg,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.access_time_rounded,
                                    size: 12,
                                    color: item.durationColor,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    item.duration,
                                    style: GoogleFonts.outfit(
                                      color: item.durationColor,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.people_outline_rounded,
                                    size: 12,
                                    color: Color(0xFF2563EB),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    item.minAttendees,
                                    style: GoogleFonts.outfit(
                                      color: const Color(0xFF2563EB),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),

                        // Right Corner Down: Topics Open/Close Arrow Button
                        InkWell(
                          onTap: () {
                            setState(() {
                              _expandedMeetingTypeIndex = isExpanded ? null : idx;
                            });
                            if (_selectedMeetingTypeIndex != idx) {
                              _onMeetingTypeChanged(idx);
                            }
                          },
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: isExpanded
                                  ? const Color(0xFFFEF3C7)
                                  : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: isExpanded
                                    ? const Color(0xFFF59E0B)
                                    : const Color(0xFFE2E8F0),
                                width: 1,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Topics',
                                  style: GoogleFonts.outfit(
                                    color: isExpanded
                                        ? const Color(0xFFB45309)
                                        : const Color(0xFF475569),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 3),
                                Icon(
                                  isExpanded
                                      ? Icons.keyboard_arrow_up_rounded
                                      : Icons.keyboard_arrow_down_rounded,
                                  size: 18,
                                  color: isExpanded
                                      ? const Color(0xFFB45309)
                                      : const Color(0xFF64748B),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),

                    // Topics Content when Expanded
                    if (isExpanded)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: _buildTopicsSection(item.title),
                      ),
                  ],
                ),
              ),
            ),
          );
        }),
        const SizedBox(height: 24),

        // Small "Next" Button in the empty space below Meeting Type
        Align(
          alignment: Alignment.centerRight,
          child: ElevatedButton(
            onPressed: () async {
              if (_selectedMeetingTypeIndex == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: const Color(0xFFEF4444),
                    content: Text(
                      'Please select a Meeting Type before proceeding.',
                      style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                  ),
                );
                return;
              }
              // Open the pre-meeting checklist as a side drawer; go on only after Continue
              final proceed = await showPreMeetingChecklistDrawer(
                context,
                data: _preMeetingChecklist,
              );
              if (proceed != true || !mounted) return;
              _syncChecklistToSetup();
              setState(() {
                _currentTabIndex = 1;
                _syncSelectionWithRange();
              });
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1E1B4B),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              elevation: 2,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Next',
                  style: GoogleFonts.outfit(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(Icons.arrow_forward_rounded, size: 16),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTopicsSection(String meetingType) {
    final allTopics = _getTopicsForType(meetingType);
    final selectedTopics = _getSelectedTopicsForType(meetingType);
    final isAllSelected = selectedTopics.length == allTopics.length && allTopics.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Divider(height: 1, color: Color(0xFFF1F5F9)),
        ),

        // Header: Label + Selected Count + Select/Deselect All
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Text(
                  'MEETING TOPICS',
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF64748B),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${selectedTopics.length} / ${allTopics.length} Selected',
                    style: GoogleFonts.outfit(
                      color: const Color(0xFFB45309),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            InkWell(
              onTap: () => _toggleSelectAllTopics(meetingType),
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                child: Text(
                  isAllSelected ? 'Deselect All' : 'Select All',
                  style: GoogleFonts.outfit(
                    color: const Color(0xFFF59E0B),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Checkbox Cards for Topics
        ...allTopics.map((topic) {
          final isChecked = selectedTopics.contains(topic);
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: Colors.transparent,
              child: Container(
                decoration: BoxDecoration(
                  color: isChecked ? const Color(0xFFFFFBEB) : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isChecked ? const Color(0xFFF59E0B) : const Color(0xFFE2E8F0),
                    width: isChecked ? 1.4 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => _toggleTopic(meetingType, topic),
                        borderRadius: const BorderRadius.horizontal(left: Radius.circular(10)),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                          child: Row(
                            children: [
                              Icon(
                                isChecked ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                                color: isChecked ? const Color(0xFFF59E0B) : const Color(0xFF94A3B8),
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  topic,
                                  style: GoogleFonts.outfit(
                                    color: isChecked ? const Color(0xFF0F172A) : const Color(0xFF475569),
                                    fontSize: 13,
                                    fontWeight: isChecked ? FontWeight.w700 : FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () => _deleteTopic(meetingType, topic),
                      borderRadius: BorderRadius.circular(6),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        child: Icon(
                          Icons.delete_outline_rounded,
                          color: Colors.red.shade400,
                          size: 19,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),

        const SizedBox(height: 6),

        // Add Custom Topic Input
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _customTopicInputController,
                  decoration: InputDecoration(
                    hintText: 'Add custom topic...',
                    hintStyle: GoogleFonts.outfit(
                      color: const Color(0xFF94A3B8),
                      fontSize: 12.5,
                    ),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF0F172A),
                    fontSize: 13,
                  ),
                  onSubmitted: (_) => _addCustomTopic(meetingType),
                ),
              ),
              InkWell(
                onTap: () => _addCustomTopic(meetingType),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF59E0B),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.add_rounded, color: Colors.white, size: 14),
                      const SizedBox(width: 4),
                      Text(
                        'Add',
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Splits a multi-line field into a clean list (empty lines removed).
  List<String> _linesOf(TextEditingController controller) {
    return controller.text
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
  }



  // ----------------------------------------------------
  // RADAR SCANNER CONTENT (STEP 2)
  // ----------------------------------------------------
  Widget _buildRadarContent() {
    return Column(
      children: [
        // 3 Sub-tabs matching user's image (Radar | QR Scan | Manual Add)
        _buildRadarSubTabBar(),

        // Dynamic Sub-tab Body
        Expanded(
          child: _radarSubTab == 0
              ? _buildRadarTabList()
              : _radarSubTab == 1
                  ? _buildQrScanView()
                  : _buildManualAddView(),
        ),
      ],
    );
  }

  // ----------------------------------------------------
  // SUB-TAB BAR: Radar | QR Scan | Manual Add
  // ----------------------------------------------------
  Widget _buildRadarSubTabBar() {
    final tabs = [
      {'title': 'Radar', 'icon': Icons.sensors_rounded},
      {'title': 'QR Scan', 'icon': Icons.qr_code_scanner_rounded},
      {'title': 'Manual Add', 'icon': Icons.edit_note_rounded},
    ];

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: Color(0xFFE2E8F0), width: 1.2),
        ),
      ),
      child: Row(
        children: tabs.asMap().entries.map((entry) {
          final idx = entry.key;
          final item = entry.value;
          final isSelected = _radarSubTab == idx;
          final activeColor = const Color(0xFFE11D48); // Red / Coral from user screenshot

          return Expanded(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => setState(() => _radarSubTab = idx),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: isSelected ? activeColor : Colors.transparent,
                        width: 2.8,
                      ),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        item['icon'] as IconData,
                        size: 22,
                        color: isSelected ? activeColor : const Color(0xFF475569),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item['title'] as String,
                        style: GoogleFonts.outfit(
                          color: isSelected ? activeColor : const Color(0xFF334155),
                          fontSize: 13,
                          fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // ----------------------------------------------------
  // TAB 1: RADAR LIST & ANIMATION
  // ----------------------------------------------------
  Widget _buildRadarTabList() {
    final inRangeWorkers = _inRangeWorkers;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: ClampingScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
      children: [
        // Attendee Detection Radius Selector directly on Radar Screen
        Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Attendee Detection Radius',
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF475569),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '$_selectedRadius active',
                    style: GoogleFonts.outfit(
                      color: const Color(0xFFEA580C),
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: ['25m', '50m', '100m', '150m', '200m'].map((rad) {
                  final isSel = _selectedRadius == rad;
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2.5),
                      child: InkWell(
                        onTap: () {
                          setState(() {
                            _selectedRadius = rad;
                            _syncSelectionWithRange();
                          });
                          _loadBackendRadarWorkers();
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: isSel ? const Color(0xFFFFFBEB) : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isSel ? const Color(0xFFF59E0B) : const Color(0xFFE2E8F0),
                              width: isSel ? 1.5 : 1,
                            ),
                          ),
                          child: Center(
                            child: Text(
                              rad,
                              style: GoogleFonts.outfit(
                                color: isSel ? const Color(0xFFD97706) : const Color(0xFF334155),
                                fontSize: 12.5,
                                fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),

        // Animated GPS Radar Graphic (Matching Uploaded Real-time Radar Design)
        GpsRadarDisplayWidget(
          radiusMeters: _parsedRadiusMeters,
          workers: _radarWorkers,
          selectedWorkerIds: _selectedWorkerIds,
          isLoading: _isLoadingRadarWorkers,
          onWorkerTapped: (workerId) {
            setState(() {
              if (_selectedWorkerIds.contains(workerId)) {
                _selectedWorkerIds.remove(workerId);
              } else {
                _selectedWorkerIds.add(workerId);
              }
            });
          },
        ),
        const SizedBox(height: 20),

        // Detected Workers Header matching uploaded image
        Padding(
          padding: const EdgeInsets.only(left: 4, right: 4, bottom: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                '${inRangeWorkers.length} in range · ${_selectedWorkerIds.length} selected',
                style: GoogleFonts.outfit(
                  color: const Color(0xFF0F172A),
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                ),
              ),
              InkWell(
                onTap: () {
                  setState(() {
                    if (_selectedWorkerIds.length == inRangeWorkers.length) {
                      _selectedWorkerIds.clear();
    _initMandatoryReminders();
                    } else {
                      _selectedWorkerIds.addAll(inRangeWorkers.map((w) => w.id));
                    }
                  });
                },
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Text(
                    _selectedWorkerIds.length == inRangeWorkers.length ? 'Deselect All' : 'Select All',
                    style: GoogleFonts.outfit(
                      color: const Color(0xFFEA580C),
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        if (_radarWorkers.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Center(
              child: Text(
                'No workers detected within $_selectedRadius.\nTry increasing radius or use QR Scan / Manual Add above.',
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  color: const Color(0xFF64748B),
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          )
        else
          // Show In-Range workers first, followed by Out-of-Range workers (matching screenshot)
          ..._sortedWorkersForDisplay.map((worker) => _buildWorkerSelectionCard(worker)),
      ],
    );
  }

  Widget _buildWorkerSelectionCard(_RadarWorkerItem worker) {
    final bool isInRange = worker.distanceMeters <= _parsedRadiusMeters;
    final isSelected = _selectedWorkerIds.contains(worker.id);
    final isManual = _manualWorkerIds.contains(worker.id);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isSelected
              ? (isManual ? const Color(0xFF10B981) : const Color(0xFFBFDBFE))
              : const Color(0xFFE2E8F0),
          width: isSelected ? 1.4 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            setState(() {
              if (isSelected) {
                _selectedWorkerIds.remove(worker.id);
                _manualWorkerIds.remove(worker.id);
                _manualWorkers.removeWhere((w) => w.id == worker.id);
              } else {
                _selectedWorkerIds.add(worker.id);
                if (!isInRange) {
                  _manualWorkerIds.add(worker.id);
                  if (!_manualWorkers.any((w) => w.id == worker.id)) {
                    _manualWorkers.add(worker);
                  }
                }
              }
            });

            if (!isInRange) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  backgroundColor: isSelected ? const Color(0xFF64748B) : const Color(0xFF10B981),
                  content: Text(
                    isSelected
                        ? 'Removed ${worker.name}'
                        : '${worker.name} (${worker.distanceMeters}m) manually added to attendees! ✓',
                    style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                  duration: const Duration(seconds: 2),
                ),
              );
            }
          },
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Initials Box:
                // In-Range or Selected: Warm Yellow (#FEF3C7) | Unselected Out-of-Range: Faded Grey (#F1F5F9)
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: (isInRange || isSelected) ? const Color(0xFFFEF3C7) : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Text(
                      worker.initials,
                      style: GoogleFonts.outfit(
                        color: (isInRange || isSelected) ? const Color(0xFF0F172A) : const Color(0xFF94A3B8),
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),

                // Name, Role · Company, Skills tags
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        worker.name,
                        style: GoogleFonts.outfit(
                          color: (isInRange || isSelected) ? const Color(0xFF0F172A) : const Color(0xFF64748B),
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              '${worker.role} · ${worker.company}',
                              style: GoogleFonts.outfit(
                                color: (isInRange || isSelected) ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (isSelected && !isInRange) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: const Color(0xFFECFDF5),
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: const Color(0xFFA7F3D0)),
                              ),
                              child: Text(
                                'Manual Add ✓',
                                style: GoogleFonts.outfit(
                                  color: const Color(0xFF059669),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (worker.skills.isNotEmpty) ...[
                        const SizedBox(height: 7),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: worker.skills.map((skill) {
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                              decoration: BoxDecoration(
                                color: (isInRange || isSelected) ? const Color(0xFFEFF6FF) : const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: (isInRange || isSelected)
                                      ? const Color(0xFFBFDBFE).withValues(alpha: 0.6)
                                      : const Color(0xFFE2E8F0),
                                  width: 0.8,
                                ),
                              ),
                              child: Text(
                                skill,
                                style: GoogleFonts.outfit(
                                  color: (isInRange || isSelected) ? const Color(0xFF2563EB) : const Color(0xFF94A3B8),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(width: 10),

                // Distance + Circular Selection Indicator
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    // In-Range: Green (0xFF0D9488) | Out-of-Range: Red/Salmon (0xFFF87171) matching screenshot
                    Text(
                      '${worker.distanceMeters}m',
                      style: GoogleFonts.outfit(
                        color: isInRange ? const Color(0xFF0D9488) : const Color(0xFFF87171),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isSelected
                            ? (!isInRange ? const Color(0xFF10B981) : const Color(0xFF2563EB))
                            : Colors.transparent,
                        border: Border.all(
                          color: isSelected
                              ? (!isInRange ? const Color(0xFF10B981) : const Color(0xFF2563EB))
                              : const Color(0xFFCBD5E1),
                          width: 1.8,
                        ),
                      ),
                      child: isSelected
                          ? const Center(
                              child: Icon(
                                Icons.check_rounded,
                                color: Colors.white,
                                size: 14,
                              ),
                            )
                          : null,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ----------------------------------------------------
  // TAB 2: QR SCAN VIEW
  // ----------------------------------------------------
  Widget _buildQrScanView() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: ClampingScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
      children: [
        // Camera Viewfinder Box
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            children: [
              Text(
                'WORKER BADGE QR SCANNER',
                style: GoogleFonts.outfit(
                  color: const Color(0xFF38BDF8),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Align Worker Safety Pass QR inside frame',
                style: GoogleFonts.outfit(
                  color: Colors.white,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 22),

              // Scanner Viewfinder Area
              Container(
                width: 190,
                height: 190,
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF38BDF8), width: 2),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const Icon(
                      Icons.qr_code_2_rounded,
                      color: Colors.white24,
                      size: 110,
                    ),
                    // Animated scan line
                    AnimatedBuilder(
                      animation: _radarPulseController,
                      builder: (context, child) {
                        return Positioned(
                          top: 15 + (_radarPulseController.value * 155),
                          left: 10,
                          right: 10,
                          child: Container(
                            height: 2.5,
                            decoration: BoxDecoration(
                              color: const Color(0xFF38BDF8),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF38BDF8).withValues(alpha: 0.8),
                                  blurRadius: 8,
                                  spreadRadius: 1,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              Text(
                'Scan physical safety ID card or mobile worker pass',
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  color: const Color(0xFF94A3B8),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // Quick Simulated QR Scan List
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'QUICK QR BADGE SCAN SAMPLES',
                style: GoogleFonts.outfit(
                  color: const Color(0xFF64748B),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 12),
              _buildQuickQrScanTile(
                name: 'Mohd Nurul',
                role: 'Welder',
                company: 'TechFab Pte Ltd',
                badgeCode: 'TF-WLD-841',
                skills: ['Hot Work', 'Basic Safety'],
              ),
              const SizedBox(height: 10),
              _buildQuickQrScanTile(
                name: 'David Lim',
                role: 'Scaffold Specialist',
                company: 'ScaffCo Pte Ltd',
                badgeCode: 'SC-SCF-209',
                skills: ['WAH', 'Scaffold'],
              ),
              const SizedBox(height: 10),
              _buildQuickQrScanTile(
                name: 'Siti Rahmah',
                role: 'Site Safety Coordinator',
                company: 'Apex Builders',
                badgeCode: 'AB-SFT-042',
                skills: ['Basic Safety', 'First Aid'],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildQuickQrScanTile({
    required String name,
    required String role,
    required String company,
    required String badgeCode,
    required List<String> skills,
  }) {
    final isAlreadyAdded = _radarWorkers.any((w) => w.name == name);
    final isSelected = isAlreadyAdded && _selectedWorkerIds.contains(_radarWorkers.firstWhere((w) => w.name == name).id);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: const BoxDecoration(
              color: Color(0xFFEDE9FE),
              shape: BoxShape.circle,
            ),
            child: const Center(
              child: Icon(Icons.qr_code_scanner_rounded, color: Color(0xFF7C3AED), size: 18),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF0F172A),
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '$role · $badgeCode',
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF64748B),
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isSelected ? const Color(0xFF10B981) : const Color(0xFF0284C7),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              if (isAlreadyAdded) {
                final w = _radarWorkers.firstWhere((w) => w.name == name);
                setState(() => _selectedWorkerIds.add(w.id));
              } else {
                _addManualWorker(name: name, role: role, company: company, skills: skills);
              }
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  backgroundColor: const Color(0xFF10B981),
                  content: Text(
                    'Badge $badgeCode ($name) verified via QR & added! ✓',
                    style: GoogleFonts.outfit(color: Colors.white),
                  ),
                  duration: const Duration(seconds: 2),
                ),
              );
            },
            child: Text(
              isSelected ? 'Added ✓' : 'Scan Badge',
              style: GoogleFonts.outfit(fontSize: 11.5, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------
  // TAB 3: MANUAL ADD VIEW
  // ----------------------------------------------------
  Widget _buildManualAddView() {
    final dynamicRoles = _availableRoles;
    final dynamicCompanies = _availableCompanies;

    final String? selectedRole = (_manualSelectedRole != null && dynamicRoles.contains(_manualSelectedRole))
        ? _manualSelectedRole
        : null;

    final String? selectedCompany = (_manualSelectedCompany != null && dynamicCompanies.contains(_manualSelectedCompany))
        ? _manualSelectedCompany
        : null;

    final matchingSuggestions = _manualNameController.text.trim().isNotEmpty
        ? _getMatchingWorkers(_manualNameController.text.trim())
        : <RadarWorkerData>[];

    final allSkillOptions = const [
      'Basic Safety',
      'WAH',
      'Hot Work',
      'Confined Space',
      'LOTO',
      'Scaffold',
      'Rigging',
      'Civil Works',
    ];

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: ClampingScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
      children: [
        // Quick Selection for Undetected Candidates (Outside Radius)
        if (_radarWorkers.any((w) => w.distanceMeters > _parsedRadiusMeters)) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.02),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.person_pin_circle_rounded, size: 20, color: Color(0xFFF59E0B)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Undetected Personnel (Outside $_selectedRadius)',
                        style: GoogleFonts.outfit(
                          color: const Color(0xFF0F172A),
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  'Tap to quickly include candidates in attendance:',
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF64748B),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 12),
                ..._radarWorkers
                    .where((w) => w.distanceMeters > _parsedRadiusMeters)
                    .map((w) {
                  final isSel = _selectedWorkerIds.contains(w.id);
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: isSel ? const Color(0xFFECFDF5) : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSel ? const Color(0xFFA7F3D0) : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: isSel ? const Color(0xFFD1FAE5) : const Color(0xFFE2E8F0),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Center(
                            child: Text(
                              w.initials,
                              style: GoogleFonts.outfit(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: isSel ? const Color(0xFF047857) : const Color(0xFF64748B),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                w.name,
                                style: GoogleFonts.outfit(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF0F172A),
                                ),
                              ),
                              Text(
                                '${w.role} · ${w.distanceMeters}m',
                                style: GoogleFonts.outfit(
                                  fontSize: 11.5,
                                  color: const Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isSel ? const Color(0xFF10B981) : const Color(0xFF1E1B4B),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          onPressed: () {
                            setState(() {
                              if (isSel) {
                                _selectedWorkerIds.remove(w.id);
                                _manualWorkerIds.remove(w.id);
                                _manualWorkers.removeWhere((mw) => mw.id == w.id);
                              } else {
                                _selectedWorkerIds.add(w.id);
                                _manualWorkerIds.add(w.id);
                                if (!_manualWorkers.any((mw) => mw.id == w.id)) {
                                  _manualWorkers.add(w);
                                }
                              }
                            });
                          },
                          child: Text(
                            isSel ? 'Added ✓' : '+ Add',
                            style: GoogleFonts.outfit(fontSize: 11.5, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ],

        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      color: Color(0xFFFEF2F2),
                      shape: BoxShape.circle,
                    ),
                    child: const Center(
                      child: Icon(Icons.person_add_rounded, color: Color(0xFFEF4444), size: 20),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Manual Attendee Entry',
                          style: GoogleFonts.outfit(
                            color: const Color(0xFF0F172A),
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Add personnel not detected on radar or without BLE',
                          style: GoogleFonts.outfit(
                            color: const Color(0xFF64748B),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const Divider(height: 24, color: Color(0xFFF1F5F9)),

              // Worker Full Name
              Text(
                'Worker Full Name *',
                style: GoogleFonts.outfit(
                  color: const Color(0xFF334155),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _manualNameController,
                decoration: InputDecoration(
                  hintText: 'e.g. Aung Thu / Chen Wei / Raj Kumar',
                  hintStyle: GoogleFonts.outfit(color: const Color(0xFF94A3B8), fontSize: 13.5),
                  filled: true,
                  fillColor: const Color(0xFFF8FAFC),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: Color(0xFF2563EB)),
                  ),
                ),
              ),

              // Autocomplete suggestions box when typing
              if (matchingSuggestions.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFBBF7D0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.auto_awesome_rounded, size: 14, color: Color(0xFF16A34A)),
                          const SizedBox(width: 6),
                          Text(
                            'Matched Crew in System (Tap to Auto-fill):',
                            style: GoogleFonts.outfit(
                              color: const Color(0xFF15803D),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ...matchingSuggestions.take(3).map((w) {
                        return InkWell(
                          onTap: () => _selectWorkerForManualAdd(w),
                          borderRadius: BorderRadius.circular(6),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                            child: Row(
                              children: [
                                Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFEF3C7),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Center(
                                    child: Text(
                                      w.initials,
                                      style: GoogleFonts.outfit(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: const Color(0xFF0F172A),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        w.name,
                                        style: GoogleFonts.outfit(fontSize: 13, fontWeight: FontWeight.w700),
                                      ),
                                      Text(
                                        '${w.role} · ${w.company}',
                                        style: GoogleFonts.outfit(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: const Color(0xFF2563EB),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF2563EB),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'Auto-fill ↵',
                                    style: GoogleFonts.outfit(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 16),

              // Role / Trade Dropdown with dynamic roles from database & auto-populate
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Designation / Role *',
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF334155),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (_isAutoFilled)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: const Color(0xFFA7F3D0)),
                      ),
                      child: Text(
                        'Auto-filled ✓',
                        style: GoogleFonts.outfit(
                          color: const Color(0xFF059669),
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: selectedRole,
                    hint: Text(
                      'Select a role',
                      style: GoogleFonts.outfit(color: const Color(0xFF94A3B8), fontSize: 13.5),
                    ),
                    isExpanded: true,
                    items: dynamicRoles.map((role) {
                      return DropdownMenuItem(
                        value: role,
                        child: Text(role, style: GoogleFonts.outfit(fontSize: 13.5)),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() {
                          _manualSelectedRole = val;
                          _isAutoFilled = false;
                        });
                      }
                    },
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Subcontractor / Company Dropdown with dynamic companies from database & auto-populate
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Company / Subcontractor *',
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF334155),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (_isAutoFilled)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: const Color(0xFFA7F3D0)),
                      ),
                      child: Text(
                        'Auto-filled ✓',
                        style: GoogleFonts.outfit(
                          color: const Color(0xFF059669),
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: selectedCompany,
                    hint: Text(
                      'Select a company',
                      style: GoogleFonts.outfit(color: const Color(0xFF94A3B8), fontSize: 13.5),
                    ),
                    isExpanded: true,
                    items: dynamicCompanies.map((comp) {
                      return DropdownMenuItem(
                        value: comp,
                        child: Text(comp, style: GoogleFonts.outfit(fontSize: 13.5)),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() {
                          _manualSelectedCompany = val;
                          _isAutoFilled = false;
                        });
                      }
                    },
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Skills Checklist
              Text(
                'Safety Qualifications / Tags',
                style: GoogleFonts.outfit(
                  color: const Color(0xFF334155),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: allSkillOptions.map((skill) {
                  final isSel = _manualSelectedSkills.contains(skill);
                  return FilterChip(
                    label: Text(skill, style: GoogleFonts.outfit(fontSize: 11.5, fontWeight: FontWeight.w600)),
                    selected: isSel,
                    selectedColor: const Color(0xFFDBEAFE),
                    checkmarkColor: const Color(0xFF1D4ED8),
                    labelStyle: TextStyle(color: isSel ? const Color(0xFF1E40AF) : const Color(0xFF475569)),
                    backgroundColor: const Color(0xFFF1F5F9),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    side: BorderSide(color: isSel ? const Color(0xFF93C5FD) : Colors.transparent),
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          _manualSelectedSkills.add(skill);
                        } else {
                          _manualSelectedSkills.remove(skill);
                        }
                      });
                    },
                  );
                }).toList(),
              ),

              const SizedBox(height: 24),

              // Submit Button (+ Add to Meeting matching user's image)
              Builder(
                builder: (context) {
                  final bool isReady = _manualNameController.text.trim().isNotEmpty &&
                      selectedRole != null &&
                      selectedCompany != null;

                  return SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isReady
                            ? const Color(0xFF1E1B4B)
                            : const Color(0xFFDCE4EC),
                        foregroundColor: isReady
                            ? Colors.white
                            : const Color(0xFF869AB8),
                        elevation: isReady ? 1 : 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () {
                        final name = _manualNameController.text.trim();
                        if (name.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: const Color(0xFFEF4444),
                              content: Text(
                                'Please enter the worker full name',
                                style: GoogleFonts.outfit(color: Colors.white),
                              ),
                            ),
                          );
                          return;
                        }
                        if (selectedRole == null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: const Color(0xFFEF4444),
                              content: Text(
                                'Please select a role',
                                style: GoogleFonts.outfit(color: Colors.white),
                              ),
                            ),
                          );
                          return;
                        }
                        if (selectedCompany == null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: const Color(0xFFEF4444),
                              content: Text(
                                'Please select a company',
                                style: GoogleFonts.outfit(color: Colors.white),
                              ),
                            ),
                          );
                          return;
                        }
                        _addManualWorker(
                          name: name,
                          role: selectedRole,
                          company: selectedCompany,
                          skills: _manualSelectedSkills.toList(),
                        );
                        _manualNameController.clear();
                        setState(() {
                          _manualSelectedRole = null;
                          _manualSelectedCompany = null;
                          _isAutoFilled = false;
                        });
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: const Color(0xFF10B981),
                            content: Text(
                              '$name added to meeting! ✓',
                              style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.w600),
                            ),
                            duration: const Duration(seconds: 2),
                          ),
                        );
                      },
                      icon: const Icon(Icons.add_rounded, size: 20),
                      label: Text(
                        '+ Add to Meeting',
                        style: GoogleFonts.outfit(fontSize: 14.5, fontWeight: FontWeight.w800),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _addManualWorker({
    required String name,
    required String role,
    required String company,
    required List<String> skills,
  }) {
    final trimmedName = name.trim();

    // If this name belongs to a real employee (Users list), use their real id so
    // the meeting shows up in that worker's "My Toolbox Meetings".
    UserModel? realUser;
    for (final u in ApiService.cachedUsersList) {
      if (u.id.isNotEmpty && u.name.trim().toLowerCase() == trimmedName.toLowerCase()) {
        realUser = u;
        break;
      }
    }
    final realUserId = realUser?.id;

    // Check if worker is already present (by real id first, otherwise by name)
    final existingIndex = realUserId != null
        ? _radarWorkers.indexWhere((w) => w.id == realUserId)
        : _radarWorkers.indexWhere(
            (w) => w.name.trim().toLowerCase() == trimmedName.toLowerCase(),
          );

    if (existingIndex != -1) {
      final found = _radarWorkers[existingIndex];
      // Manually added means confirmed present, so keep them inside the radius;
      // otherwise Confirm (which only saves in-range workers) would drop them.
      final existingWorker = found.distanceMeters <= 5
          ? found
          : RadarWorkerData(
              id: found.id,
              name: found.name,
              initials: found.initials,
              role: found.role,
              company: found.company,
              distanceMeters: 5,
              angle: found.angle,
              inRange: true,
              skills: found.skills,
            );
      setState(() {
        _radarWorkers[existingIndex] = existingWorker;
        _selectedWorkerIds.add(existingWorker.id);
        _manualWorkerIds.add(existingWorker.id);
        _manualWorkers.removeWhere((w) => w.id == existingWorker.id);
        _manualWorkers.insert(0, existingWorker);
        _radarSubTab = 0;
      });
      return;
    }

    final parts = trimmedName.split(' ').where((s) => s.isNotEmpty).toList();
    final initials = parts.map((p) => p[0].toUpperCase()).take(3).join();
    final newWorker = RadarWorkerData(
      id: realUserId ?? 'w_manual_${DateTime.now().millisecondsSinceEpoch}',
      name: trimmedName,
      initials: initials.isNotEmpty ? initials : 'WK',
      role: role.trim(),
      company: company.trim(),
      distanceMeters: 5,
      angle: 0,
      inRange: true,
      skills: skills,
    );
    setState(() {
      _manualWorkers.insert(0, newWorker);
      _manualWorkerIds.add(newWorker.id);
      _radarWorkers.removeWhere((w) => w.id == newWorker.id);
      _radarWorkers.insert(0, newWorker);
      _selectedWorkerIds.add(newWorker.id);
      _radarSubTab = 0;
    });
  }

  /// Last known details of every invited worker, so a worker who drops off
  /// the radar (e.g. not nearby, never opened the app) stays in the list.
  final Map<String, RadarWorkerData> _invitedWorkerCache = {};

  List<RadarWorkerData> get _confirmedInviteWorkers {
    // Both radar selected candidates AND manually added/included candidates!
    final allKnownWorkers = [
      ..._manualWorkers,
      ..._radarWorkers.where((w) => !_manualWorkers.any((m) => m.id == w.id)),
    ];
    final list = allKnownWorkers.where((w) => _selectedWorkerIds.contains(w.id)).toList();
    for (final w in list) {
      _invitedWorkerCache[w.id] = w;
    }
    final found = list.map((w) => w.id).toSet();
    for (final id in _selectedWorkerIds) {
      final cached = _invitedWorkerCache[id];
      if (!found.contains(id) && cached != null) list.add(cached);
    }
    return list;
  }

  /// True when the worker acknowledged the invite in the worker app
  /// (or signed). Workers who never acknowledged are Absent and are left
  /// out of the PDF.
  bool _hasAcknowledged(RadarWorkerData w) {
    if (_workerSignaturesMap.containsKey(w.id)) return true;
    final att = _attendeeDetailsMap[w.id];
    if (att == null) return false;
    final status = (att['status'] ?? att['attendance_status'] ?? '').toString().toUpperCase();
    if (status == 'ACKNOWLEDGED' || status == 'CHECKED_IN') return true;
    if ((att['checked_in_at'] ?? '').toString().isNotEmpty) return true;
    if ((att['signature_data'] ?? '').toString().isNotEmpty) return true;
    return false;
  }

  // ----------------------------------------------------
  // DYNAMIC TAB CONTENT ROUTER
  // ----------------------------------------------------
  Widget _buildCurrentTabContent() {
    switch (_currentTabIndex) {
      case 0:
        return _buildSetupContent();
      case 1:
        return _buildRadarContent();
      case 2:
        return _buildInviteContent();
      case 3:
        return _buildAckContent();
      case 4:
        return _buildBriefContent();
      case 5:
        return _buildAttendanceContent();
      case 6:
        return _buildSignContent();
      case 7:
        // History of completed meetings with their details & attendance
        return const ConductedMeetingsTab();
      default:
        return _buildRadarContent();
    }
  }

  // ----------------------------------------------------
  // STEP 3: INVITATION CONTENT (Matching Uploaded Design)
  // ----------------------------------------------------
  Widget _buildInviteContent() {
    final invitedWorkers = _confirmedInviteWorkers;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: ClampingScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
      children: [
        if (_isLoadingMeeting && invitedWorkers.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: CircularProgressIndicator(color: Color(0xFF1E1B4B))),
          )
        // If no workers were selected
        else if (invitedWorkers.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.person_search_rounded,
                  size: 46,
                  color: Color(0xFF94A3B8),
                ),
                const SizedBox(height: 12),
                Text(
                  'No Attendees Selected',
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF0F172A),
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Please select workers on the Radar screen or add them manually to send invitations.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF64748B),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 18),
                ElevatedButton.icon(
                  onPressed: () => setState(() => _currentTabIndex = 1),
                  icon: const Icon(Icons.arrow_back_rounded, size: 16),
                  label: const Text('Go to Radar'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1E1B4B),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          // Cards Matching User's Image (media_1794980362528_c43bd65a.png)
          ...invitedWorkers.map((worker) => _buildInviteWorkerCard(worker)),
      ],
    );
  }

  Widget _buildInviteWorkerCard(RadarWorkerData worker) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF10B981), // Distinctive green outline matching screenshot
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF10B981).withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Initials Box (warm yellow matching screenshot)
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: const Color(0xFFFEF3C7),
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: Text(
              worker.initials,
              style: GoogleFonts.outfit(
                color: const Color(0xFF0F172A),
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 14),

          // Worker Name & Role matching screenshot
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  worker.name,
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF0F172A),
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  worker.role,
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF64748B),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),

          // Pill Badge "✓ Sent" matching screenshot
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFD1FAE5),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.check_rounded,
                  color: Color(0xFF059669),
                  size: 15,
                ),
                const SizedBox(width: 5),
                Text(
                  'Sent',
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF059669),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------
  // SUBSEQUENT TABS: Ack | Brief | Att. | Sign
  // ----------------------------------------------------
  Widget _buildAckContent() {
    final invitedWorkers = _confirmedInviteWorkers;
    final presentWorkers = invitedWorkers.where((w) => !_isWorkerAbsent(w)).toList();
    final absentWorkers = invitedWorkers.where((w) => _isWorkerAbsent(w)).toList();

    int acknowledgedCount = 0;
    for (final w in presentWorkers) {
      final att = _attendeeDetailsMap[w.id];
      final status = (att?['status'] ?? '').toString().toUpperCase();
      if (status == 'ACKNOWLEDGED' || status == 'CHECKED_IN') {
        acknowledgedCount++;
      }
    }
    final pendingCount = (presentWorkers.length - acknowledgedCount).clamp(0, presentWorkers.length);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Worker Acknowledgement Tracking',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(fontSize: 15.5, fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () => _loadExistingMeeting(meetingId: _savedMeetingId),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.sync_rounded, size: 14, color: Color(0xFF64748B)),
                          const SizedBox(width: 4),
                          Text('Sync', style: GoogleFonts.outfit(fontSize: 11, color: const Color(0xFF64748B), fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                absentWorkers.isNotEmpty
                    ? '${presentWorkers.length} crew present · ${absentWorkers.length} absent'
                    : '${invitedWorkers.length} crew members invited. Tracking acknowledgement...',
                style: GoogleFonts.outfit(fontSize: 12.5, color: const Color(0xFF64748B)),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _buildStatBadge('Invited', '${invitedWorkers.length}', const Color(0xFF2563EB), const Color(0xFFEFF6FF)),
                  const SizedBox(width: 8),
                  _buildStatBadge('Pending', '$pendingCount', const Color(0xFF64748B), const Color(0xFFF1F5F9)),
                  const SizedBox(width: 8),
                  _buildStatBadge('Acknowledged', '$acknowledgedCount', const Color(0xFF10B981), const Color(0xFFD1FAE5)),
                  if (absentWorkers.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    _buildStatBadge('Absent', '${absentWorkers.length}', const Color(0xFFEF4444), const Color(0xFFFEF2F2)),
                  ],
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (invitedWorkers.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Center(
              child: Text(
                'No attendees invited yet. Go to Radar or Invite to add workers.',
                style: GoogleFonts.outfit(color: const Color(0xFF94A3B8), fontSize: 13),
              ),
            ),
          )
        else
          ...invitedWorkers.map((w) {
            final att = _attendeeDetailsMap[w.id];
            final status = (att?['status'] ?? 'INVITED').toString().toUpperCase();
            final signatureData = att?['signature_data']?.toString();
            final isAcknowledged = status == 'ACKNOWLEDGED' || status == 'CHECKED_IN';
            final isAbsent = _isWorkerAbsent(w);

            String statusLabel;
            Color statusBg;
            Color statusColor;
            IconData statusIcon;

            if (isAbsent) {
              statusLabel = 'Absent';
              statusBg = const Color(0xFFFEF2F2);
              statusColor = const Color(0xFFDC2626);
              statusIcon = Icons.person_off_rounded;
            } else if (isAcknowledged) {
              statusLabel = 'Acknowledged ✓';
              statusBg = const Color(0xFFD1FAE5);
              statusColor = const Color(0xFF059669);
              statusIcon = Icons.check_circle_rounded;
            } else {
              statusLabel = 'Pending Ack';
              statusBg = const Color(0xFFEFF6FF);
              statusColor = const Color(0xFF2563EB);
              statusIcon = Icons.hourglass_top_rounded;
            }

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isAcknowledged
                      ? const Color(0xFF10B981)
                      : const Color(0xFFE2E8F0),
                  width: isAcknowledged ? 1.4 : 1.0,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: Text(w.initials, style: GoogleFonts.outfit(fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(w.name, style: GoogleFonts.outfit(fontWeight: FontWeight.w700, fontSize: 14)),
                        const SizedBox(height: 2),
                        Text('${w.role} · ${w.company}', style: GoogleFonts.outfit(color: const Color(0xFF64748B), fontSize: 12)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: (signatureData != null && signatureData.startsWith('data:image'))
                        ? () => _showSignatureDialog(w.name, signatureData)
                        : null,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: statusBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(statusIcon, size: 13, color: statusColor),
                          const SizedBox(width: 4),
                          Text(statusLabel, style: GoogleFonts.outfit(fontSize: 11, color: statusColor, fontWeight: FontWeight.w700)),
                          if (signatureData != null && signatureData.startsWith('data:image')) ...[
                            const SizedBox(width: 4),
                            Icon(Icons.draw_rounded, size: 12, color: statusColor),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _buildBriefContent() {
    final activeType = _selectedMeetingTypeIndex != null
        ? _meetingTypes[_selectedMeetingTypeIndex!].title
        : 'Toolbox Meeting';
    final selectedTopics = _getSelectedTopicsForType(activeType).toList();
    final isBriefingReady = _generatedBriefing != null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
      children: [
        // 1. Overview Card: Meeting Info + Selected Topics (Matching Image 1)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x04000000),
                blurRadius: 6,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Center(
                      child: Icon(Icons.campaign_rounded, color: Color(0xFFD97706), size: 22),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          activeType,
                          style: GoogleFonts.outfit(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${_formatDate(_selectedDate)} · $_selectedShift · ${_locationController.text.trim().isNotEmpty ? _locationController.text.trim() : "104 Bedok North Avenue 4, Bedok South, Singapore, 460104"}',
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            color: const Color(0xFF64748B),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Selected Topics Section Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'SELECTED TOPICS (${selectedTopics.length})',
                    style: GoogleFonts.outfit(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF64748B),
                      letterSpacing: 0.6,
                    ),
                  ),
                  InkWell(
                    onTap: () => setState(() => _currentTabIndex = 0),
                    child: Text(
                      'Edit in Setup',
                      style: GoogleFonts.outfit(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFFF59E0B),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Topic Pill Badges (exactly matching Image 1)
              if (selectedTopics.isEmpty)
                Text(
                  'No topics selected yet. Go back to Setup to select safety topics.',
                  style: GoogleFonts.outfit(fontSize: 12, color: const Color(0xFF94A3B8)),
                )
              else
                Column(
                  children: selectedTopics.map((topic) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFDF8),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFFDE68A)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.check_circle_rounded, color: Color(0xFFF59E0B), size: 16),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                topic,
                                style: GoogleFonts.outfit(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF78350F),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 2. If Briefing Not Generated Yet: Show the Prompt Card (Matching Image 1)
        if (!isBriefingReady)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFDF7),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFFDE68A), width: 1.2),
            ),
            child: Column(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: const BoxDecoration(
                    color: Color(0xFFF59E0B),
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 26),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Generate AI Safety Briefing',
                  style: GoogleFonts.outfit(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'AI will generate critical hazards, required PPE, control measures, and supervisor talking points customized directly from your selected topics.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.outfit(
                    fontSize: 12.5,
                    color: const Color(0xFF64748B),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _isGeneratingBriefing ? null : _handleGenerateBriefing,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFF59E0B),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 0,
                    ),
                    child: _isGeneratingBriefing
                        ? Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.2),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                'AI Generating Briefing...',
                                style: GoogleFonts.outfit(fontWeight: FontWeight.w700, fontSize: 14),
                              ),
                            ],
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.bolt_rounded, size: 20),
                              const SizedBox(width: 6),
                              Text(
                                'Generate AI Briefing from Topics',
                                style: GoogleFonts.outfit(fontWeight: FontWeight.w800, fontSize: 14.5),
                              ),
                            ],
                          ),
                  ),
                ),
              ],
            ),
          )
        else ...[
          // 3. AI Generated Topic Cards (EXACT MATCH TO IMAGE 2!)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'AI BRIEFING TOPICS (${selectedTopics.length})',
                style: GoogleFonts.outfit(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF64748B),
                  letterSpacing: 0.6,
                ),
              ),
              InkWell(
                onTap: _isGeneratingBriefing ? null : _handleGenerateBriefing,
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  child: Row(
                    children: [
                      const Icon(Icons.refresh_rounded, size: 14, color: Color(0xFFF59E0B)),
                      const SizedBox(width: 4),
                      Text(
                        'Regenerate',
                        style: GoogleFonts.outfit(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFFF59E0B),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Render each selected topic as an expandable card matching Image 2!
          ...selectedTopics.asMap().entries.map((entry) {
            final idx = entry.key;
            final topic = entry.value;
            final isExpanded = _expandedBriefingTopicIndex == idx;
            final isDiscussed = _discussedTopics.contains(topic);
            final points = _topicAiTalkingPoints[topic] ?? _getAiTalkingPointsForTopic(topic);
            final icon = _getTopicIcon(topic);
            final iconColor = _getTopicIconColor(topic);
            final iconBg = _getTopicIconBg(topic);

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDiscussed
                        ? const Color(0xFF86EFAC)
                        : (isExpanded ? const Color(0xFFCBD5E1) : const Color(0xFFE2E8F0)),
                    width: isDiscussed ? 1.4 : 1,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x04000000),
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    // Card Header Row (Click to toggle expand/collapse)
                    InkWell(
                      onTap: () {
                        setState(() {
                          _expandedBriefingTopicIndex = isExpanded ? null : idx;
                        });
                      },
                      borderRadius: BorderRadius.circular(16),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            // Icon Box
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: iconBg,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Center(
                                child: Icon(icon, color: iconColor, size: 20),
                              ),
                            ),
                            const SizedBox(width: 12),

                            // Title & Subtitle
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    topic,
                                    style: GoogleFonts.outfit(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w800,
                                      color: const Color(0xFF0F172A),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    isDiscussed
                                        ? 'Discussed ✓'
                                        : '${points.length} AI talking points',
                                    style: GoogleFonts.outfit(
                                      fontSize: 12,
                                      fontWeight: isDiscussed ? FontWeight.w700 : FontWeight.w500,
                                      color: isDiscussed ? const Color(0xFF10B981) : const Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // Right Arrow / Chevron
                            Icon(
                              isExpanded
                                  ? Icons.keyboard_arrow_down_rounded
                                  : Icons.chevron_right_rounded,
                              color: const Color(0xFF64748B),
                              size: 20,
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Expanded Section: AI Talking Points + "Mark as Discussed" Button
                    if (isExpanded) ...[
                      const Divider(height: 1, color: Color(0xFFF1F5F9)),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Numbered Talking Points
                            ...points.asMap().entries.map((ptEntry) {
                              final ptIdx = ptEntry.key + 1;
                              final ptText = ptEntry.value;

                              return Padding(
                                padding: const EdgeInsets.only(bottom: 14),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 22,
                                      height: 22,
                                      decoration: const BoxDecoration(
                                        color: Color(0xFF1E1B4B), // Navy Circle
                                        shape: BoxShape.circle,
                                      ),
                                      child: Center(
                                        child: Text(
                                          '$ptIdx',
                                          style: GoogleFonts.outfit(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        ptText,
                                        style: GoogleFonts.outfit(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500,
                                          color: const Color(0xFF1E293B),
                                          height: 1.35,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),

                            const SizedBox(height: 4),

                            // "✓ Mark as Discussed" Button (Matching Image 2)
                            SizedBox(
                              width: double.infinity,
                              height: 44,
                              child: ElevatedButton(
                                onPressed: () => _toggleTopicDiscussed(topic, selectedTopics),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: isDiscussed
                                      ? const Color(0xFF10B981)
                                      : const Color(0xFF0F172A),
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(Icons.check_rounded, size: 18),
                                    const SizedBox(width: 6),
                                    Text(
                                      isDiscussed ? 'Discussed ✓' : 'Mark as Discussed',
                                      style: GoogleFonts.outfit(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),
        ],
      ],
    );
  }

  Widget _buildAttendanceContent() {
    final invitedWorkers = _confirmedInviteWorkers;
    // Workers who did not acknowledge are Absent automatically
    for (final w in invitedWorkers) {
      if (!_hasAcknowledged(w)) _workerAttendanceMap[w.id] = 'A';
    }
    final presentCount = invitedWorkers.where((w) => _workerAttendanceMap[w.id] == 'P').length;
    final absentCount = invitedWorkers.where((w) => _workerAttendanceMap[w.id] == 'A').length;
    final unmarkedCount = invitedWorkers.length - (presentCount + absentCount);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: ClampingScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
      children: [
        // 1. Header Card (Matching Uploaded Design)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: BoxDecoration(
            color: const Color(0xFF1E1B4B), // Deep Navy from screenshot
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [
              BoxShadow(
                color: Color(0x10000000),
                blurRadius: 8,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              // People Icon with subtle highlight container
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFF2E295E),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Center(
                  child: Icon(
                    Icons.people_outline_rounded,
                    color: Color(0xFFF59E0B),
                    size: 24,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Mark Attendance',
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      unmarkedCount > 0
                          ? '${invitedWorkers.length} invited · $presentCount present · $unmarkedCount pending'
                          : '${invitedWorkers.length} invited · $presentCount present${absentCount > 0 ? " · $absentCount absent" : ""} · Completed ✓',
                      style: GoogleFonts.outfit(
                        color: unmarkedCount > 0 ? const Color(0xFFFBBF24) : const Color(0xFF86EFAC),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // If no workers were invited
        if (invitedWorkers.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.person_off_rounded,
                  size: 44,
                  color: Color(0xFF94A3B8),
                ),
                const SizedBox(height: 12),
                Text(
                  'No Attendees Found',
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF0F172A),
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Please select workers on the Radar tab to mark their attendance.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF64748B),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => setState(() => _currentTabIndex = 1),
                  icon: const Icon(Icons.radar_rounded, size: 16),
                  label: const Text('Go to Radar'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1E1B4B),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],
            ),
          )
        else ...[
          // Section header with Quick Actions
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'INVITED WORKERS (${invitedWorkers.length})',
                style: GoogleFonts.outfit(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF64748B),
                  letterSpacing: 0.6,
                ),
              ),
              InkWell(
                onTap: () {
                  setState(() {
                    final ackWorkers = invitedWorkers.where(_hasAcknowledged).toList();
                    final allPresent = ackWorkers.every((w) => _workerAttendanceMap[w.id] == 'P');
                    for (final w in ackWorkers) {
                      _workerAttendanceMap[w.id] = allPresent ? '' : 'P';
                    }
                  });
                  if (_savedMeetingId != null && _savedMeetingId!.isNotEmpty) {
                    ApiService.updateToolboxAttendance(_savedMeetingId!, _workerAttendanceMap);
                  }
                },
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  child: Text(
                    invitedWorkers.where(_hasAcknowledged).every((w) => _workerAttendanceMap[w.id] == 'P')
                        ? 'Clear All'
                        : 'Mark All Present',
                    style: GoogleFonts.outfit(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFFF59E0B),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Worker Cards List (Matching Uploaded Screenshot!)
          ...invitedWorkers.map((w) {
            final currentStatus = _workerAttendanceMap[w.id];
            final isPresent = currentStatus == 'P';
            final isAbsent = currentStatus == 'A';
            final notAcknowledged = !_hasAcknowledged(w);

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isPresent
                        ? const Color(0xFF86EFAC)
                        : (isAbsent ? const Color(0xFFFECACA) : const Color(0xFFE2E8F0)),
                    width: (isPresent || isAbsent) ? 1.4 : 1,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x04000000),
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    // Initials Container (Pastel Yellow RK from screenshot)
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: Text(
                          w.initials.isNotEmpty ? w.initials : (w.name.isNotEmpty ? w.name[0].toUpperCase() : 'W'),
                          style: GoogleFonts.outfit(
                            color: const Color(0xFF78350F),
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),

                    // Worker Name & Role
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            w.name,
                            style: GoogleFonts.outfit(
                              color: const Color(0xFF0F172A),
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            w.role.isNotEmpty ? w.role : (w.company.isNotEmpty ? w.company : 'Site Personnel'),
                            style: GoogleFonts.outfit(
                              color: const Color(0xFF64748B),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          if (notAcknowledged) ...[
                            const SizedBox(height: 3),
                            Text(
                              'Not acknowledged · Absent',
                              style: GoogleFonts.outfit(
                                color: const Color(0xFFEF4444),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                    // "P" (Present) Button
                    InkWell(
                      onTap: () => _markWorkerAttendance(w.id, 'P'),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: isPresent ? const Color(0xFF10B981) : Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isPresent ? const Color(0xFF10B981) : const Color(0xFFE2E8F0),
                            width: 1.2,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            'P',
                            style: GoogleFonts.outfit(
                              color: isPresent ? Colors.white : const Color(0xFF64748B),
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),

                    // "A" (Absent) Button
                    InkWell(
                      onTap: () => _markWorkerAttendance(w.id, 'A'),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: isAbsent ? const Color(0xFFEF4444) : Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isAbsent ? const Color(0xFFEF4444) : const Color(0xFFE2E8F0),
                            width: 1.2,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            'A',
                            style: GoogleFonts.outfit(
                              color: isAbsent ? Colors.white : const Color(0xFF64748B),
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ],
    );
  }

  bool _isWorkerSigned(RadarWorkerData w) {
    if (_workerSignaturesMap.containsKey(w.id)) return true;
    final att = _attendeeDetailsMap[w.id];
    if (att != null) {
      final sig = att['signature_data']?.toString() ?? '';
      if (sig.isNotEmpty) return true;
    }
    return false;
  }

  bool _isWorkerAbsent(RadarWorkerData w) {
    if (_workerAttendanceMap[w.id] == 'A') return true;
    final att = _attendeeDetailsMap[w.id];
    if (att != null) {
      final attStatus = (att['status'] ?? att['attendance_status'] ?? '').toString().toUpperCase();
      if (attStatus == 'ABSENT') return true;
    }
    return false;
  }

  void _openSignaturePadForWorker(RadarWorkerData worker) {
    if (_isWorkerAbsent(worker)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${worker.name} is marked Absent. Signature is not required.'),
          backgroundColor: const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final List<Offset?> localPoints = [];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (dialogCtx, setSheetState) {
            final hasPoints = localPoints.whereType<Offset>().length >= 4;

            return Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE2E8F0),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Digital Signature',
                            style: GoogleFonts.outfit(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Sign for ${worker.name} (${worker.role})',
                            style: GoogleFonts.outfit(
                              fontSize: 12.5,
                              color: const Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(sheetContext),
                        icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Signature Canvas Box
                  Container(
                    height: 180,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFCBD5E1), width: 1.2),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      children: [
                        if (localPoints.isEmpty)
                          Center(
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.draw_rounded, color: Color(0xFF94A3B8), size: 18),
                                const SizedBox(width: 8),
                                Text(
                                  'Draw signature here with finger',
                                  style: GoogleFonts.outfit(
                                    color: const Color(0xFF94A3B8),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        GestureDetector(
                          onPanStart: (details) {
                            setSheetState(() {
                              localPoints.add(details.localPosition);
                            });
                          },
                          onPanUpdate: (details) {
                            setSheetState(() {
                              localPoints.add(details.localPosition);
                            });
                          },
                          onPanEnd: (_) {
                            setSheetState(() {
                              localPoints.add(null);
                            });
                          },
                          child: CustomPaint(
                            painter: _RealSignaturePainter(points: localPoints),
                            size: Size.infinite,
                          ),
                        ),
                        if (localPoints.isNotEmpty)
                          Positioned(
                            top: 8,
                            right: 8,
                            child: InkWell(
                              onTap: () {
                                setSheetState(() {
                                  localPoints.clear();
                                });
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: const Color(0xFFE2E8F0)),
                                ),
                                child: Text(
                                  'Clear',
                                  style: GoogleFonts.outfit(
                                    fontSize: 11,
                                    color: const Color(0xFFEF4444),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(sheetContext),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            side: const BorderSide(color: Color(0xFFCBD5E1)),
                          ),
                          child: Text(
                            'Cancel',
                            style: GoogleFonts.outfit(
                              color: const Color(0xFF64748B),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: hasPoints
                              ? () {
                                  setState(() {
                                    _workerSignaturesMap[worker.id] = 'SIGNED_LOCAL';
                                  });
                                  Navigator.pop(sheetContext);
                                }
                              : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0F172A),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          child: Text(
                            'Confirm Signature',
                            style: GoogleFonts.outfit(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSignContent() {
    final invitedWorkers = _confirmedInviteWorkers;
    final presentWorkers = invitedWorkers.where((w) => !_isWorkerAbsent(w)).toList();
    final absentWorkers = invitedWorkers.where((w) => _isWorkerAbsent(w)).toList();
    final signedCount = presentWorkers.where((w) => _isWorkerSigned(w)).length;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: ClampingScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
      children: [
        // 1. Header Card (Matching Uploaded Screenshot!)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: BoxDecoration(
            color: const Color(0xFF1E1B4B), // Deep Navy from screenshot
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [
              BoxShadow(
                color: Color(0x10000000),
                blurRadius: 8,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              // Pen / Signature Icon
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFF2E295E),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Center(
                  child: Icon(
                    Icons.draw_rounded,
                    color: Color(0xFFF59E0B),
                    size: 24,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Digital Signatures',
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      absentWorkers.isNotEmpty
                          ? '$signedCount/${presentWorkers.length} signed · ${absentWorkers.length} absent (no sign needed)'
                          : '$signedCount/${invitedWorkers.length} signed · GPS & timestamp recorded',
                      style: GoogleFonts.outfit(
                        color: const Color(0xFF94A3B8),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        if (invitedWorkers.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              children: [
                const Icon(Icons.person_off_rounded, size: 44, color: Color(0xFF94A3B8)),
                const SizedBox(height: 12),
                Text(
                  'No Attendees Found',
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF0F172A),
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Please select workers on the Radar tab to record digital signatures.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.outfit(color: const Color(0xFF64748B), fontSize: 13),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => setState(() => _currentTabIndex = 1),
                  icon: const Icon(Icons.radar_rounded, size: 16),
                  label: const Text('Go to Radar'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1E1B4B),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],
            ),
          )
        else ...[
          // Section Label
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              'ATTENDEES (${presentWorkers.length} Present${absentWorkers.isNotEmpty ? " · ${absentWorkers.length} Absent" : ""})',
              style: GoogleFonts.outfit(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF64748B),
                letterSpacing: 0.6,
              ),
            ),
          ),

          // Worker Signature Cards (Matching Uploaded Screenshot!)
          ...invitedWorkers.map((w) {
            final isAbsent = _isWorkerAbsent(w);
            final isSigned = _isWorkerSigned(w);
            final att = _attendeeDetailsMap[w.id];
            final signatureData = att?['signature_data']?.toString() ?? '';

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: isAbsent ? const Color(0xFFFAFAFA) : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isAbsent
                        ? const Color(0xFFF1F5F9)
                        : (isSigned ? const Color(0xFF86EFAC) : const Color(0xFFE2E8F0)),
                    width: isSigned && !isAbsent ? 1.4 : 1,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x04000000),
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    // Initials Container (Pastel Yellow RK from screenshot)
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: isAbsent ? const Color(0xFFF1F5F9) : const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: Text(
                          w.initials.isNotEmpty ? w.initials : (w.name.isNotEmpty ? w.name[0].toUpperCase() : 'W'),
                          style: GoogleFonts.outfit(
                            color: isAbsent ? const Color(0xFF94A3B8) : const Color(0xFF78350F),
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),

                    // Worker Name & Role
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            w.name,
                            style: GoogleFonts.outfit(
                              color: isAbsent ? const Color(0xFF64748B) : const Color(0xFF0F172A),
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isAbsent
                                ? 'Marked Absent'
                                : (w.role.isNotEmpty ? w.role : (w.company.isNotEmpty ? w.company : 'Site Personnel')),
                            style: GoogleFonts.outfit(
                              color: isAbsent ? const Color(0xFFEF4444) : const Color(0xFF64748B),
                              fontSize: 12.5,
                              fontWeight: isAbsent ? FontWeight.w600 : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Action Button / Badge
                    if (isAbsent)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFFECACA), width: 1.0),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.person_off_rounded, color: Color(0xFFEF4444), size: 14),
                            const SizedBox(width: 4),
                            Text(
                              'Absent (No sign)',
                              style: GoogleFonts.outfit(
                                color: const Color(0xFFDC2626),
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      )
                    else if (!isSigned)
                      InkWell(
                        onTap: () => _openSignaturePadForWorker(w),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0F172A), // Dark Navy button from screenshot
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'Pending',
                            style: GoogleFonts.outfit(
                              color: Colors.white,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      )
                    else
                      InkWell(
                        onTap: (signatureData.startsWith('data:image'))
                            ? () => _showSignatureDialog(w.name, signatureData)
                            : null,
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFF86EFAC), width: 1.2),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.check_rounded, color: Color(0xFF10B981), size: 16),
                              const SizedBox(width: 4),
                              Text(
                                'Signed',
                                style: GoogleFonts.outfit(
                                  color: const Color(0xFF047857),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          }),
        ],
      ],
    );
  }

  // ----------------------------------------------------
  // BOTTOM ACTION BUTTON
  // ----------------------------------------------------
  Widget _buildBottomAction() {
    String actionLabel;
    IconData actionIcon;

    final invitedForAttCheck = _confirmedInviteWorkers;
    final bool hasUnmarkedAttendance = _currentTabIndex == 5 &&
        invitedForAttCheck.isNotEmpty &&
        invitedForAttCheck.any((w) => _workerAttendanceMap[w.id] == null || _workerAttendanceMap[w.id]!.isEmpty);

    final bool isSignTab = _currentTabIndex == 6;

    if (_currentTabIndex == 0) {
      actionLabel = 'Scan for Nearby Workers →';
      actionIcon = Icons.radar_rounded;
    } else if (_currentTabIndex == 1) {
      actionLabel = 'Confirm (${_confirmedInviteWorkers.length} Selected) →';
      actionIcon = Icons.check_circle_outline_rounded;
    } else if (_currentTabIndex == 2) {
      actionLabel = 'Proceed to Acknowledgement →';
      actionIcon = Icons.thumb_up_alt_rounded;
    } else if (_currentTabIndex == 3) {
      actionLabel = 'Proceed to Briefing →';
      actionIcon = Icons.campaign_rounded;
    } else if (_currentTabIndex == 4) {
      actionLabel = 'Proceed to Attendance →';
      actionIcon = Icons.fact_check_rounded;
    } else if (_currentTabIndex == 5) {
      actionLabel = hasUnmarkedAttendance
          ? 'Mark Attendance to Proceed →'
          : 'Proceed to Signatures →';
      actionIcon = Icons.draw_rounded;
    } else {
      actionLabel = 'Complete Meeting →';
      actionIcon = Icons.check_rounded;
    }

    final Color buttonBg = isSignTab
        ? const Color(0xFF00A86B) // Bright emerald green matching Image 1!
        : (hasUnmarkedAttendance
            ? const Color(0xFF64748B)
            : const Color(0xFF1E1B4B));

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      child: SafeArea(
        top: false,
        child: SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: buttonBg,
              foregroundColor: Colors.white,
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: _isSaving
                ? null
                : () {
                    if (_currentTabIndex == 0) {
                      if (_selectedMeetingTypeIndex == null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: const Color(0xFFEF4444),
                            content: Text(
                              'Please select a Meeting Type before scanning for workers.',
                              style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.w600),
                            ),
                          ),
                        );
                        return;
                      }
                      setState(() {
                        _currentTabIndex = 1;
                        _syncSelectionWithRange();
                      });
                    } else if (_currentTabIndex == 1) {
                      _handleConfirmMeeting();
                    } else if (_currentTabIndex == 5) {
                      // Validate that attendance has been marked for all workers before allowing next
                      final invited = _confirmedInviteWorkers;
                      if (invited.isNotEmpty) {
                        final unmarked = invited.where((w) => _workerAttendanceMap[w.id] == null || _workerAttendanceMap[w.id]!.isEmpty).toList();
                        if (unmarked.isNotEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: const Color(0xFFEF4444),
                              behavior: SnackBarBehavior.floating,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              content: Row(
                                children: [
                                  const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 20),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Please mark attendance (Present or Absent) for all ${invited.length} workers before proceeding to Signatures.',
                                      style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                          return;
                        }
                      }
                      if (_savedMeetingId != null && _savedMeetingId!.isNotEmpty) {
                        ApiService.updateToolboxAttendance(_savedMeetingId!, _workerAttendanceMap);
                      }
                      setState(() => _currentTabIndex = 6);
                    } else if (_currentTabIndex == 6) {
                      _handleCompleteMeeting();
                    } else if (_currentTabIndex < 6) {
                      setState(() => _currentTabIndex++);
                    } else {
                      Navigator.of(context).pop();
                    }
                  },
            child: _isSaving
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2.2,
                    ),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        actionIcon,
                        color: Colors.white,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          actionLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Future<void> _handleCompleteMeeting() async {
    // Supervisor signs digitally before the meeting is completed
    final signature = await _askSupervisorSignature();
    if (signature == null || !mounted) return;
    _supervisorSignature = signature;

    setState(() => _isSaving = true);
    try {
      if (_savedMeetingId != null && _savedMeetingId!.isNotEmpty) {
        await ApiService.updateToolboxMeeting(_savedMeetingId!, {
          'status': 'COMPLETED',
          'discussed_topics': _discussedTopics.toList(),
          'safety_health_provisions': _provisionsJson(),
        });
      }
    } catch (e) {
      debugPrint('[ToolboxMeetingView] Error completing meeting: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _isMeetingCompleted = true;
        });
      }
    }
  }

  /// Opens the full map; the user moves the pin to the meeting place.
  Future<void> _pickLocationOnMap() async {
    final loc = RealtimeLocationService.instance.currentLocation;
    final result = await LocationPickerMapModal.show(
      context,
      initialLat: _pickedLatitude ?? loc?.latitude,
      initialLng: _pickedLongitude ?? loc?.longitude,
      initialAddress: _locationController.text.trim(),
    );
    if (result == null || !mounted) return;
    setState(() {
      _pickedLatitude = result.latitude;
      _pickedLongitude = result.longitude;
      if (result.address.trim().isNotEmpty) _locationController.text = result.address.trim();
    });
    _loadBackendRadarWorkers();
    if (_savedMeetingId != null && _savedMeetingId!.isNotEmpty) {
      ApiService.updateToolboxMeeting(_savedMeetingId!, {
        'location_name': _locationController.text.trim(),
        'latitude': result.latitude,
        'longitude': result.longitude,
      }).catchError((e) {
        debugPrint('[ToolboxMeetingView] Location save failed: $e');
        return <String, dynamic>{};
      });
    }
  }

  /// Bottom sheet where the supervisor signs the Supervisor's Declaration.
  /// Returns the signature as a PNG data URL, or null when cancelled.
  Future<String?> _askSupervisorSignature() {
    final controller = SignaturePadController();
    final name = _chairpersonController.text.trim().isNotEmpty
        ? _chairpersonController.text.trim()
        : (_loadedMeetingData?['chairperson_name']?.toString().trim() ?? '');
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      enableDrag: false, // otherwise vertical strokes drag the sheet
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        var saving = false;
        return StatefulBuilder(
          builder: (ctx, setSheet) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Supervisor's Declaration",
                    style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.w800, color: const Color(0xFF1E1B4B)),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'I declare that we have completed our works for today. I confirm that other than those listed '
                    'in the injury/ill-health above, there was no incident/accident involving any persons or equipment.',
                    style: GoogleFonts.outfit(fontSize: 12.5, color: const Color(0xFF4B5563), height: 1.35),
                  ),
                  if (name.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Supervisor: $name',
                      style: GoogleFonts.outfit(fontSize: 13, fontWeight: FontWeight.w700, color: const Color(0xFF111827)),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: const Color(0xFFD1D5DB)),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: SignaturePad(controller: controller, height: 180),
                  ),
                  const SizedBox(height: 4),
                  Text('Sign inside the box', style: GoogleFonts.outfit(fontSize: 11.5, color: const Color(0xFF9CA3AF))),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      TextButton(
                        onPressed: saving ? null : controller.clear,
                        child: Text('Clear', style: GoogleFonts.outfit(fontWeight: FontWeight.w700)),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: saving ? null : () => Navigator.of(ctx).pop(),
                        child: Text('Cancel', style: GoogleFonts.outfit(fontWeight: FontWeight.w700, color: const Color(0xFF6B7280))),
                      ),
                      const SizedBox(width: 6),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFF97316),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: saving
                            ? null
                            : () async {
                                if (controller.isEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Please sign before completing the meeting.')),
                                  );
                                  return;
                                }
                                setSheet(() => saving = true);
                                final png = await controller.toPngDataUrl();
                                if (!ctx.mounted) return;
                                if (png == null) {
                                  setSheet(() => saving = false);
                                  return;
                                }
                                Navigator.of(ctx).pop(png);
                              },
                        child: Text('Sign & Complete', style: GoogleFonts.outfit(fontWeight: FontWeight.w800)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildMeetingCompleteContent() {
    final invitedWorkers = _confirmedInviteWorkers;
    final presentWorkers = invitedWorkers.where((w) => !_isWorkerAbsent(w)).toList();
    final absentWorkers = invitedWorkers.where((w) => _isWorkerAbsent(w)).toList();
    final signedCount = presentWorkers.where((w) => _isWorkerSigned(w)).length;
    final activeTypeName = _selectedMeetingTypeIndex != null
        ? _meetingTypes[_selectedMeetingTypeIndex!].title
        : 'Toolbox Meeting';
    final selectedTopics = _getSelectedTopicsForType(activeTypeName);
    final topicList = _topicsController.text.trim().isNotEmpty
        ? _topicsController.text.split(RegExp(r'\r?\n')).map((t) => t.trim()).where((t) => t.isNotEmpty).toList()
        : selectedTopics.toList();
    final totalTopics = topicList.isNotEmpty ? topicList.length : (_discussedTopics.isNotEmpty ? _discussedTopics.length : 3);
    final discussedCount = _discussedTopics.length;

    final d = _selectedDate;
    final dateFormatted = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final timeFormatted = _formatTime(_selectedTime);

    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // 1. Green Circular Check Icon (Image 2)
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: const Color(0xFFDCFCE7),
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFF86EFAC), width: 1.5),
                ),
                child: const Center(
                  child: Icon(
                    Icons.check_rounded,
                    color: Color(0xFF10B981),
                    size: 42,
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // 2. Title: Meeting Complete (Image 2)
              Text(
                'Meeting Complete',
                style: GoogleFonts.outfit(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: const Color(0xFF0F172A),
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 6),

              // 3. Subtitle 1: Reference Code (Image 2)
              Text(
                _meetingReferenceCode,
                style: GoogleFonts.outfit(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF334155),
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 4),

              // 4. Subtitle 2: Date · Time · Meeting Type (Image 2)
              Text(
                '$dateFormatted · $timeFormatted · $activeTypeName',
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: 24),

              // 5. 2x2 Grid of 4 Stat Cards (Image 2)
              Row(
                children: [
                  Expanded(
                    child: _buildMetricTile(
                      emoji: '📡',
                      value: '${invitedWorkers.length}',
                      label: 'Invited',
                      valueColor: const Color(0xFFF59E0B),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: _buildMetricTile(
                      emoji: '✅',
                      value: '${presentWorkers.length}',
                      label: 'Present',
                      valueColor: const Color(0xFF2563EB),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _buildMetricTile(
                      emoji: '✍️',
                      value: '$signedCount',
                      label: 'Signatures',
                      valueColor: const Color(0xFF059669),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: _buildMetricTile(
                      emoji: '💬',
                      value: '$discussedCount/$totalTopics',
                      label: 'Topics',
                      valueColor: const Color(0xFF8B5CF6),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // 6. Audit Trail Banner (Image 2)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFFDCFCE7).withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFF86EFAC), width: 1.0),
                ),
                child: Text(
                  'All digital signatures captured with GPS coordinates and timestamps. Record will be submitted to WSHO for audit trail.',
                  style: GoogleFonts.outfit(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF047857),
                    height: 1.4,
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // 7. Bottom 2 Action Buttons: Dashboard and Generate PDF → (Image 2)
              Row(
                children: [
                  // Dashboard Button
                  Expanded(
                    flex: 4,
                    child: SizedBox(
                      height: 52,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFF1F5F9),
                          foregroundColor: const Color(0xFF475569),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                        child: Text(
                          'Dashboard',
                          style: GoogleFonts.outfit(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Generate PDF Button
                  Expanded(
                    flex: 6,
                    child: SizedBox(
                      height: 52,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1E1B4B),
                          foregroundColor: Colors.white,
                          elevation: 2,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () {
                          final meetingCode = _tbmNoController.text.trim().isNotEmpty
                              ? _tbmNoController.text.trim()
                              : _savedMeetingId != null
                              ? 'TBM-${_savedMeetingId!.replaceAll(RegExp(r'[^0-9]'), '').padRight(11, '0').substring(0, 11)}'
                              : 'TBM-${DateTime.now().year}${DateTime.now().month.toString().padLeft(2, '0')}${DateTime.now().day.toString().padLeft(2, '0')}001';

                          final presentWorkerMaps = presentWorkers.map((w) {
                            final att = _attendeeDetailsMap[w.id];
                            final sig = _workerSignaturesMap[w.id] ?? att?['signature_data']?.toString() ?? '';
                            final signTime = att?['acknowledged_at'] != null
                                ? DateTime.tryParse(att!['acknowledged_at'].toString())?.toLocal()
                                : null;
                            final signTimeStr = signTime != null
                                ? '${signTime.hour.toString().padLeft(2, '0')}:${signTime.minute.toString().padLeft(2, '0')}'
                                : _formatTime(_selectedTime);

                            final timeIn = ToolboxMeetingPdfService.timeOf(att?['checked_in_at']);
                            return {
                              'id': w.id,
                              'name': w.name,
                              'role': w.role,
                              'company': w.company,
                              'signature_data': sig,
                              'signed_time': signTimeStr,
                              if (timeIn.isNotEmpty) 'time_in': timeIn,
                              // End of Day Health & Fitness Declaration (filled by the worker app)
                              'time_out': ToolboxMeetingPdfService.timeOf(att?['checked_out_at']),
                              'injury': ToolboxMeetingPdfService.injuryText(
                                att?['injury_reported'],
                                att?['injury_details'],
                              ),
                              'checkout_signature': att?['checkout_signature']?.toString() ?? '',
                            };
                          }).toList();

                          final loc = RealtimeLocationService.instance.currentLocation;

                          // Toolbox Meeting Form fields for the PDF.
                          // Mandatory checks: checklist drawer answer, else the matching Setup reminder.
                          String reminderStatus(int i) {
                            final drawerAnswer = _preMeetingChecklist
                                .answers[PreMeetingChecklistData.mandatoryReminders[i]];
                            if (drawerAnswer != null && drawerAnswer.isNotEmpty) return drawerAnswer;
                            final key = i == 0 ? 'medical' : 'physical';
                            for (final r in _mandatoryReminders) {
                              if (r.title.toLowerCase().contains(key) && r.status.isNotEmpty) return r.status;
                            }
                            return '';
                          }

                          // Provisions: Setup field, else the checklist drawer value.
                          final provisionControllers = [
                            _drinkingWaterController,
                            _restAreaController,
                            _firstAidBoxController,
                            _nearestAedController,
                            _assemblyPointController,
                          ];
                          final provisionValues = [
                            for (var i = 0; i < provisionControllers.length; i++)
                              provisionControllers[i].text.trim().isNotEmpty
                                  ? provisionControllers[i].text.trim()
                                  : (_preMeetingChecklist
                                          .provisionValues[PreMeetingChecklistData.provisions[i]] ??
                                      '')
                                      .trim(),
                          ];

                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ToolboxMeetingRecordView(
                                meetingId: _savedMeetingId ?? 'tbm_${DateTime.now().millisecondsSinceEpoch}',
                                meetingCode: meetingCode,
                                meetingType: activeTypeName,
                                meetingDate: _selectedDate,
                                meetingTime: _selectedTime,
                                shift: (_loadedMeetingData?['shift']?.toString().trim().isNotEmpty == true)
                                    ? _loadedMeetingData!['shift'].toString().trim()
                                    : _selectedShift,
                                radiusMeters: _parsedRadiusMeters,
                                locationName: (_loadedMeetingData?['location_name']?.toString().trim().isNotEmpty == true)
                                    ? _loadedMeetingData!['location_name'].toString().trim()
                                    : (_locationController.text.trim().isNotEmpty
                                        ? _locationController.text.trim()
                                        : '104 Bedok North Avenue 4, Bedok South, Singapore'),
                                chairpersonName: (_loadedMeetingData?['chairperson_name']?.toString().trim().isNotEmpty == true)
                                    ? _loadedMeetingData!['chairperson_name'].toString().trim()
                                    : (_chairpersonController.text.trim().isNotEmpty
                                        ? _chairpersonController.text.trim()
                                        : 'Shiek Abhdullah'),
                                latitude: _pickedLatitude ??
                                    (_loadedMeetingData?['latitude'] != null
                                        ? double.tryParse(_loadedMeetingData!['latitude'].toString())
                                        : null) ??
                                    loc?.latitude,
                                longitude: _pickedLongitude ??
                                    (_loadedMeetingData?['longitude'] != null
                                        ? double.tryParse(_loadedMeetingData!['longitude'].toString())
                                        : null) ??
                                    loc?.longitude,
                                presentWorkers: presentWorkerMaps,
                                // Workers who never acknowledged are not printed
                                absentWorkers: absentWorkers
                                    .where(_hasAcknowledged)
                                    .map((w) => <String, dynamic>{
                                          'id': w.id,
                                          'name': w.name,
                                          'role': w.role,
                                          'company': w.company,
                                        })
                                    .toList(),
                                topics: topicList,
                                // AI discussion notes for each topic (PDF "Discussion Notes")
                                topicNotes: {
                                  for (final t in topicList)
                                    t: (_topicAiTalkingPoints[t]?.isNotEmpty ?? false)
                                        ? _topicAiTalkingPoints[t]!
                                        : _getAiTalkingPointsForTopic(t),
                                },
                                tbmNo: _tbmNoController.text.trim(),
                                projectName: _projectController.text.trim().isNotEmpty && _siteController.text.trim().isNotEmpty
                                    ? '${_projectController.text.trim()} · ${_siteController.text.trim()}'
                                    : _projectController.text.trim(),
                                contractorName: _contractorController.text.trim().isNotEmpty
                                    ? _contractorController.text.trim()
                                    : _ownCompanyName,
                                // Selected subcontractors (multi-select), else the typed value
                                subContractorName: _selectedSubcontractors.isNotEmpty
                                    ? _selectedSubcontractors.join(', ')
                                    : (_subcontractorController.text.trim().isNotEmpty
                                        ? _subcontractorController.text.trim()
                                        : (_loadedMeetingData?['sub_contractor'] ?? '').toString().trim()),
                                mandatoryChecks: [
                                  for (var i = 0; i < PreMeetingChecklistData.mandatoryReminders.length; i++)
                                    reminderStatus(i),
                                ],
                                provisionValues: provisionValues,
                                supervisorSignature: _supervisorSignature,
                              ),
                            ),
                          );
                        },
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.description_rounded,
                              color: Color(0xFFF59E0B),
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Generate PDF →',
                              style: GoogleFonts.outfit(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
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

  Widget _buildMetricTile({
    required String emoji,
    required String value,
    required String label,
    required Color valueColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF1F5F9), width: 1.2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x06000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 20)),
          const SizedBox(height: 8),
          Text(
            value,
            style: GoogleFonts.outfit(
              fontSize: 28,
              fontWeight: FontWeight.w900,
              color: valueColor,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: GoogleFonts.outfit(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: const Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }
}

class _RealSignaturePainter extends CustomPainter {
  final List<Offset?> points;
  _RealSignaturePainter({required this.points});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF0F172A)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.8;

    for (int i = 0; i < points.length - 1; i++) {
      if (points[i] != null && points[i + 1] != null) {
        canvas.drawLine(points[i]!, points[i + 1]!, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RealSignaturePainter oldDelegate) => true;
}