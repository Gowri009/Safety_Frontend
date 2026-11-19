import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/site_model.dart';
import '../../projects/models/project_model.dart';
import '../../services/api_service.dart';
import '../../services/app_toast.dart';
import 'widgets/site_form_dialog.dart';

class SitesView extends StatefulWidget {
  final Map<String, dynamic>? user;
  final VoidCallback? onBack;
  final VoidCallback? onMenuPressed;

  const SitesView({
    super.key,
    this.user,
    this.onBack,
    this.onMenuPressed,
  });

  @override
  State<SitesView> createState() => _SitesViewState();
}

class _SitesViewState extends State<SitesView> {
  final TextEditingController _searchController = TextEditingController();
  List<SiteModel> _sites = [];
  bool _isLoading = true;

  String? get _token => widget.user?['token']?.toString();

  @override
  void initState() {
    super.initState();
    _loadSites(true);
    ApiService.sitesNotifier.addListener(_onSitesChanged);
  }

  void _onSitesChanged() {
    if (mounted) {
      if (ApiService.cachedSites != null) {
        setState(() {
          _sites = ApiService.cachedSites!;
        });
      }
      _loadSites(true);
    }
  }

  @override
  void dispose() {
    ApiService.sitesNotifier.removeListener(_onSitesChanged);
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadSites([bool forceRefresh = false]) async {
    setState(() {
      _isLoading = true;
    });

    try {
      final remoteSites = await ApiService.fetchSites(
        token: _token,
        search: _searchController.text.trim(),
        forceRefresh: forceRefresh,
      );
      if (mounted) {
        setState(() {
          _sites = remoteSites;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  List<SiteModel> get _filteredSites {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return _sites;

    return _sites.where((s) {
      final name = s.name.toLowerCase();
      final desc = s.description.toLowerCase();
      return name.contains(query) || desc.contains(query);
    }).toList();
  }

  void _openCreateSiteDialog() {
    SiteFormDialog.show(
      context,
      token: _token,
      onSaved: (newSite) {
        setState(() {
          _sites.removeWhere((s) => s.siteId == newSite.siteId);
          _sites.insert(0, newSite);
        });
        // Auto-link to matching projects if any
        final cachedProjects = ApiService.cachedProjects;
        if (cachedProjects != null) {
          for (final p in cachedProjects) {
            if (ApiService.isSiteMatchingProject(newSite.name, p.name, siteDesc: newSite.description, projectCode: p.code)) {
              ApiService.addSiteToProject(p.id, ProjectSiteItem(
                siteId: newSite.siteId,
                name: newSite.name,
                description: newSite.description,
                usersCount: 0,
              ), projectName: p.name);
            }
          }
        }
        _showToast('Site "${newSite.name}" created successfully');
      },
    );
  }

  void _openEditSiteDialog(SiteModel site) {
    SiteFormDialog.show(
      context,
      site: site,
      token: _token,
      onSaved: (updatedSite) {
        setState(() {
          final idx = _sites.indexWhere((s) => s.siteId == updatedSite.siteId);
          if (idx != -1) {
            _sites[idx] = updatedSite;
          }
        });
        _showToast('Site "${updatedSite.name}" updated successfully');
      },
    );
  }

  void _confirmDeleteSite(SiteModel site) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Delete Site',
          style: GoogleFonts.outfit(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        content: Text(
          'Are you sure you want to delete "${site.name}"? This action cannot be undone.',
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
              final siteId = site.siteId;
              final siteName = site.name;

              // 1. Instant optimistic UI removal
              setState(() {
                _sites.removeWhere((s) => s.siteId == siteId);
              });

              // 2. Instant user feedback
              _showToast('Site "$siteName" deleted successfully');

              // 3. Background delete
              ApiService.deleteSite(
                id: siteId,
                token: _token,
              ).then((res) {
                if (res['success'] != true && mounted) {
                  _loadSites(true);
                }
              }).catchError((_) {});
            },
            child: Text(
              'Delete',
              style: GoogleFonts.outfit(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  void _showToast(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: GoogleFonts.outfit(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF10B981),
          duration: const Duration(seconds: 3),
          behavior: SnackBarBehavior.floating,
        ),
      );
      AppToast.success(context, message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredSites;

    return Scaffold(
      backgroundColor: const Color(0xFF09112A),
      body: Column(
        children: [
          // Top Navy Section (Header)
          Container(
            color: const Color(0xFF09112A),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Row 1: [≡] iSafety  [Company Admin pill]
                    Row(
                      children: [
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () {
                              if (widget.onBack != null) {
                                widget.onBack!();
                              } else if (Navigator.canPop(context)) {
                                Navigator.pop(context);
                              } else {
                                widget.onMenuPressed?.call();
                              }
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
                            child: Center(
                              child: Icon(
                                widget.onBack != null
                                    ? Icons.arrow_back_ios_new_rounded
                                    : Icons.menu_rounded,
                                color: Colors.white,
                                size: widget.onBack != null ? 16 : 21,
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
                    ],
                  ),

                  const SizedBox(height: 12),

                  // Divider line below iSafety (matching home page)
                  Container(
                    height: 1.2,
                    width: double.infinity,
                    color: const Color(0xFF334155),
                  ),

                  const SizedBox(height: 14),

                  // Row 2: (<) Sites & Locations   (+)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () {
                                if (widget.onBack != null) {
                                  widget.onBack!();
                                } else if (Navigator.canPop(context)) {
                                  Navigator.pop(context);
                                }
                              },
                              borderRadius: BorderRadius.circular(18),
                              child: Container(
                                width: 36,
                                height: 36,
                                decoration: const BoxDecoration(
                                  color: Color(0xFF1E293B),
                                  shape: BoxShape.circle,
                                ),
                                child: const Center(
                                  child: Icon(
                                    Icons.chevron_left_rounded,
                                    color: Colors.white,
                                    size: 24,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Sites & Locations',
                                style: GoogleFonts.outfit(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              Text(
                                '${_sites.length} sites',
                                style: GoogleFonts.outfit(
                                  color: const Color(0xFF94A3B8),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      // Amber/Gold Circular Plus Button (+)
                      InkWell(
                        onTap: _openCreateSiteDialog,
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: const BoxDecoration(
                            color: Color(0xFFF59E0B),
                            shape: BoxShape.circle,
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.add_rounded,
                              color: Colors.black87,
                              size: 24,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  // Row 2: Search Input
                  Container(
                    height: 42,
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E293B).withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: const Color(0xFF334155).withValues(alpha: 0.5),
                        width: 1,
                      ),
                    ),
                    child: TextField(
                      controller: _searchController,
                      style: GoogleFonts.outfit(color: Colors.white, fontSize: 13.5),
                      onChanged: (val) {
                        setState(() {});
                      },
                      onSubmitted: (_) => _loadSites(),
                      decoration: InputDecoration(
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 10),
                        hintText: 'Search site name or description...',
                        hintStyle: GoogleFonts.outfit(
                          color: const Color(0xFF94A3B8),
                          fontSize: 13,
                        ),
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: Color(0xFF94A3B8),
                          size: 19,
                        ),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear_rounded, color: Color(0xFF94A3B8), size: 17),
                                onPressed: () {
                                  _searchController.clear();
                                  _loadSites();
                                },
                              )
                            : null,
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        // Bottom White Content Section
        Expanded(
          child: Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
              ),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
              ),
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: Color(0xFF059669),
                        strokeWidth: 2.5,
                      ),
                    )
                  : filtered.isEmpty
                      ? _buildEmptyState()
                      : ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(
                            parent: ClampingScrollPhysics(),
                          ),
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                              final site = filtered[index];
                              return _buildSiteCard(site);
                            },
                          ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
      children: [
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: const BoxDecoration(
                  color: Color(0xFFF0FDF4),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.location_city_rounded,
                  size: 32,
                  color: Color(0xFF059669),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'No Sites Found',
                style: GoogleFonts.outfit(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _searchController.text.isNotEmpty
                    ? 'No sites match "${_searchController.text}".'
                    : 'Get started by creating your first site or location.',
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  color: const Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: 18),
              ElevatedButton.icon(
                onPressed: _openCreateSiteDialog,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF059669),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(
                  'Create Site',
                  style: GoogleFonts.outfit(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSiteCard(SiteModel site) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.1),
        boxShadow: const [
          BoxShadow(
            color: Color(0x06000000),
            blurRadius: 5,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top: Name + Action Menu
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFBBF7D0)),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.location_on_rounded,
                      color: Color(0xFF059669),
                      size: 20,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        site.name,
                        style: GoogleFonts.outfit(
                          color: const Color(0xFF0F172A),
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        site.description.isNotEmpty ? site.description : 'No description provided',
                        style: GoogleFonts.outfit(
                          color: const Color(0xFF64748B),
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert_rounded, color: Color(0xFF94A3B8), size: 20),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  onSelected: (val) {
                    if (val == 'edit') {
                      _openEditSiteDialog(site);
                    } else if (val == 'delete') {
                      _confirmDeleteSite(site);
                    }
                  },
                  itemBuilder: (ctx) => [
                    PopupMenuItem(
                      value: 'edit',
                      child: Row(
                        children: [
                          const Icon(Icons.edit_outlined, size: 18, color: Color(0xFF0284C7)),
                          const SizedBox(width: 8),
                          Text('Edit Site', style: GoogleFonts.outfit(fontSize: 13)),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          const Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFFEF4444)),
                          const SizedBox(width: 8),
                          Text('Delete Site', style: GoogleFonts.outfit(fontSize: 13, color: const Color(0xFFEF4444))),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),

            if (site.createdAt != null) ...[
              const SizedBox(height: 10),
              const Divider(color: Color(0xFFF1F5F9), height: 1),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.access_time_rounded, size: 13, color: Color(0xFF94A3B8)),
                  const SizedBox(width: 4),
                  Text(
                    'Created: ${site.createdAt!.toLocal().toString().split('.')[0]}',
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF94A3B8),
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

