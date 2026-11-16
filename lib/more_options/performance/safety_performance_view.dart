import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../dashboards/widgets/company_admin_drawer.dart';
import '../../auth/login/login_screen.dart';

enum PerformancePeriod { d30, d90, ytd }

class SafetyPerformanceView extends StatefulWidget {
  final Map<String, dynamic>? user;
  final VoidCallback? onBack;
  final VoidCallback? onMenuPressed;
  final ValueChanged<String>? onItemSelected;

  const SafetyPerformanceView({
    super.key,
    this.user,
    this.onBack,
    this.onMenuPressed,
    this.onItemSelected,
  });

  @override
  State<SafetyPerformanceView> createState() => _SafetyPerformanceViewState();
}

class _SafetyPerformanceViewState extends State<SafetyPerformanceView>
    with SingleTickerProviderStateMixin {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  PerformancePeriod _selectedPeriod = PerformancePeriod.d30;

  String get _roleName {
    final role = widget.user?['roleName'] ??
        widget.user?['role'] ??
        widget.user?['SignInRole_Name'] ??
        'Company Admin';
    return role.toString().trim();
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
              backgroundColor: const Color(0xFFE11D48),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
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
              style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  void _handleDrawerSelection(String item) {
    final lower = item.toLowerCase();
    if (lower.contains('performance') || lower.contains('safety performance')) {
      return;
    }
    Navigator.of(context).pop();
    widget.onItemSelected?.call(item);
  }

  // ---------------------------------------------------------------------------
  // PERIOD DATA
  // ---------------------------------------------------------------------------
  // KPI card values based on 30D / 90D / YTD screenshots
  int get _daysSinceLti => 214;

  double get _trifr {
    switch (_selectedPeriod) {
      case PerformancePeriod.d30:
        return 0.8;
      case PerformancePeriod.d90:
        return 1.1;
      case PerformancePeriod.ytd:
        return 1.4;
    }
  }

  String get _nearMissRatio {
    switch (_selectedPeriod) {
      case PerformancePeriod.d30:
        return '12:1';
      case PerformancePeriod.d90:
        return '9:1';
      case PerformancePeriod.ytd:
        return '7:1';
    }
  }

  int get _permitCompliance {
    switch (_selectedPeriod) {
      case PerformancePeriod.d30:
        return 96;
      case PerformancePeriod.d90:
        return 93;
      case PerformancePeriod.ytd:
        return 91;
    }
  }

  // Bar Chart weekly hazards (W1 - W7)
  List<int> get _weeklyHazards {
    switch (_selectedPeriod) {
      case PerformancePeriod.d30:
        return [3, 5, 4, 7, 6, 9, 8];
      case PerformancePeriod.d90:
        return [4, 3, 6, 5, 8, 7, 9];
      case PerformancePeriod.ytd:
        return [2, 4, 5, 5, 6, 8, 9];
    }
  }

  // Leading Indicators percentages
  int get _walkaroundsDone {
    switch (_selectedPeriod) {
      case PerformancePeriod.d30:
        return 92;
      case PerformancePeriod.d90:
        return 88;
      case PerformancePeriod.ytd:
        return 85;
    }
  }

  int get _tbtAttendance {
    switch (_selectedPeriod) {
      case PerformancePeriod.d30:
        return 97;
      case PerformancePeriod.d90:
        return 94;
      case PerformancePeriod.ytd:
        return 92;
    }
  }

  int get _actionsClosedOnTime {
    switch (_selectedPeriod) {
      case PerformancePeriod.d30:
        return 81;
      case PerformancePeriod.d90:
        return 77;
      case PerformancePeriod.ytd:
        return 72;
    }
  }

  int get _nearMissesReported {
    switch (_selectedPeriod) {
      case PerformancePeriod.d30:
        return 74;
      case PerformancePeriod.d90:
        return 69;
      case PerformancePeriod.ytd:
        return 61;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: const Color(0xFFF1F5F9),
      drawer: CompanyAdminDrawer(
        user: widget.user,
        activeItem: 'Safety Performance',
        onItemSelected: _handleDrawerSelection,
        onLogout: () => _showLogoutDialog(context),
      ),
      body: Column(
        children: [
          // Top Navy Header
          _buildTopNavyHeader(),

          // Main Scrollable Area
          Expanded(
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: ClampingScrollPhysics(),
              ),
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              children: [
                // 30D | 90D | YTD Animated Toggle Switcher
                _buildPeriodSwitcher(),
                const SizedBox(height: 16),

                // 2x2 Animated KPI Cards
                _buildKpiCardsGrid(),
                const SizedBox(height: 20),

                // Section: HAZARDS FOUND VS. CLOSED (WEEKLY)
                Text(
                  'HAZARDS FOUND VS. CLOSED (WEEKLY)',
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF64748B),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 10),
                _buildWeeklyHazardsChartCard(),
                const SizedBox(height: 20),

                // Section: LEADING INDICATORS
                Text(
                  'LEADING INDICATORS',
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF64748B),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 10),
                _buildLeadingIndicatorsCard(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TOP NAVY HEADER (MATCHES SCREENSHOT)
  // ---------------------------------------------------------------------------
  Widget _buildTopNavyHeader() {
    return Container(
      color: const Color(0xFF09112A),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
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

                  // Pill Badge: Company Admin
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF43F5E).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: const Color(0xFFF43F5E).withValues(alpha: 0.5),
                        width: 1,
                      ),
                    ),
                    child: Text(
                      _roleName,
                      style: GoogleFonts.outfit(
                        color: const Color(0xFFFB7185),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Row 2: (<) Back Button + Title: "Safety Performance" + Subtitle
              Row(
                children: [
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        if (widget.onBack != null) {
                          widget.onBack!();
                        } else {
                          Navigator.of(context).pop();
                        }
                      },
                      borderRadius: BorderRadius.circular(18),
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
                          'Safety Performance',
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Leading & lagging indicators',
                          style: GoogleFonts.outfit(
                            color: const Color(0xFF94A3B8),
                            fontSize: 11.5,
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
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 30D | 90D | YTD ANIMATED PERIOD SWITCHER
  // ---------------------------------------------------------------------------
  Widget _buildPeriodSwitcher() {
    return Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          _buildPeriodTab('30D', PerformancePeriod.d30),
          _buildPeriodTab('90D', PerformancePeriod.d90),
          _buildPeriodTab('YTD', PerformancePeriod.ytd),
        ],
      ),
    );
  }

  Widget _buildPeriodTab(String label, PerformancePeriod period) {
    final isSelected = _selectedPeriod == period;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (_selectedPeriod != period) {
            setState(() {
              _selectedPeriod = period;
            });
          }
        },
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeInOut,
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF0F172A) : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: const Color(0xFF0F172A).withValues(alpha: 0.2),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : [],
          ),
          child: Center(
            child: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              style: GoogleFonts.outfit(
                color: isSelected ? Colors.white : const Color(0xFF64748B),
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
              ),
              child: Text(label),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 2x2 ANIMATED KPI CARDS (MATCHES SCREENSHOT)
  // ---------------------------------------------------------------------------
  Widget _buildKpiCardsGrid() {
    return Column(
      children: [
        // Row 1: Days since last LTI (Mint) | TRIFR (per 1M hrs) (Amber)
        Row(
          children: [
            Expanded(
              child: _buildKpiCard(
                value: '$_daysSinceLti',
                label: 'Days since last LTI',
                bgColor: const Color(0xFFD1FAE5).withValues(alpha: 0.65),
                textColor: const Color(0xFF059669),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildKpiCard(
                value: _trifr.toStringAsFixed(1),
                label: 'TRIFR (per 1M hrs)',
                bgColor: const Color(0xFFFEF3C7).withValues(alpha: 0.8),
                textColor: const Color(0xFFD97706),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Row 2: Near-miss : injury (Ice Blue) | Permit compliance (Lavender)
        Row(
          children: [
            Expanded(
              child: _buildKpiCard(
                value: _nearMissRatio,
                label: 'Near-miss : injury',
                bgColor: const Color(0xFFEFF6FF),
                textColor: const Color(0xFF2563EB),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildKpiCard(
                value: '$_permitCompliance%',
                label: 'Permit compliance',
                bgColor: const Color(0xFFF5F3FF),
                textColor: const Color(0xFF7C3AED),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildKpiCard({
    required String value,
    required String label,
    required Color bgColor,
    required Color textColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: textColor.withValues(alpha: 0.12),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Animated Number Switcher
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            transitionBuilder: (child, animation) {
              return FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0.0, 0.2),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
              );
            },
            child: Text(
              value,
              key: ValueKey<String>('${_selectedPeriod.name}_$value'),
              style: GoogleFonts.outfit(
                color: textColor,
                fontSize: 26,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: GoogleFonts.outfit(
              color: const Color(0xFF64748B),
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // HAZARDS FOUND VS. CLOSED (WEEKLY) - ANIMATED BAR CHART
  // ---------------------------------------------------------------------------
  Widget _buildWeeklyHazardsChartCard() {
    final values = _weeklyHazards;
    const maxVal = 10; // max scale

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: List.generate(7, (i) {
          final weekVal = values[i];
          final weekLabel = 'W${i + 1}';
          final isHighlighted = i == 6; // W7 is amber/orange highlighted

          // Calculate height proportional to 90px max height
          final barHeight = (weekVal / maxVal) * 85 + 16;

          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Animated Value number above bar
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: Text(
                      '$weekVal',
                      key: ValueKey<String>('${_selectedPeriod.name}_w${i}_$weekVal'),
                      style: GoogleFonts.outfit(
                        color: const Color(0xFF0F172A),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),

                  // Animated Bar Height
                  TweenAnimationBuilder<double>(
                    key: ValueKey<String>('${_selectedPeriod.name}_bar_$i'),
                    tween: Tween<double>(begin: 0, end: barHeight),
                    duration: Duration(milliseconds: 350 + (i * 40)),
                    curve: Curves.easeOutCubic,
                    builder: (context, height, _) {
                      return Container(
                        height: height,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: isHighlighted
                              ? const Color(0xFFF59E0B) // Amber
                              : const Color(0xFFCBD5E1), // Slate grey
                          borderRadius: BorderRadius.circular(6),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 8),

                  // Week Label (W1, W2, ... W7)
                  Text(
                    weekLabel,
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF94A3B8),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // LEADING INDICATORS - ANIMATED PROGRESS BARS (MATCHES SCREENSHOT)
  // ---------------------------------------------------------------------------
  Widget _buildLeadingIndicatorsCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // 1. Walkarounds done
          _buildIndicatorRow(
            title: 'Walkarounds done',
            percentage: _walkaroundsDone,
            color: const Color(0xFF10B981), // Emerald green
          ),
          const SizedBox(height: 16),

          // 2. TBT attendance
          _buildIndicatorRow(
            title: 'TBT attendance',
            percentage: _tbtAttendance,
            color: const Color(0xFF10B981), // Emerald green
          ),
          const SizedBox(height: 16),

          // 3. Actions closed on time (Amber/Orange for 30D & 90D, Red for YTD)
          _buildIndicatorRow(
            title: 'Actions closed on time',
            percentage: _actionsClosedOnTime,
            color: _actionsClosedOnTime < 75
                ? const Color(0xFFEF4444) // Red for 72%
                : const Color(0xFFF59E0B), // Orange for 81%, 77%
          ),
          const SizedBox(height: 16),

          // 4. Near-misses reported (Pink/Red)
          _buildIndicatorRow(
            title: 'Near-misses reported',
            percentage: _nearMissesReported,
            color: const Color(0xFFF43F5E), // Rose red
          ),
        ],
      ),
    );
  }

  Widget _buildIndicatorRow({
    required String title,
    required int percentage,
    required Color color,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Title + Animated Percentage
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: GoogleFonts.outfit(
                color: const Color(0xFF0F172A),
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: Text(
                '$percentage%',
                key: ValueKey<String>('${_selectedPeriod.name}_${title}_$percentage'),
                style: GoogleFonts.outfit(
                  color: color,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Animated Smooth Progress Bar
        LayoutBuilder(
          builder: (context, constraints) {
            final maxWidth = constraints.maxWidth;
            final targetWidth = (percentage / 100) * maxWidth;

            return Container(
              height: 6,
              width: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(3),
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: TweenAnimationBuilder<double>(
                  key: ValueKey<String>('${_selectedPeriod.name}_$title'),
                  tween: Tween<double>(begin: 0, end: targetWidth),
                  duration: const Duration(milliseconds: 500),
                  curve: Curves.easeOutCubic,
                  builder: (context, width, _) {
                    return Container(
                      width: width,
                      height: 6,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    );
                  },
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
