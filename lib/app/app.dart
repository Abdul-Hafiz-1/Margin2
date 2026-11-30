import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/models/models.dart';
import '../core/services/app_preferences.dart';
import '../core/services/state_service.dart';
import '../core/services/storage_service.dart';
import '../theme/colors.dart';
import '../theme/theme.dart';
import '../theme/typography.dart';
import '../shared/components/bottom_nav.dart';
import '../shared/components/margin_ui.dart';
import '../shared/components/margin_mark.dart';

// Screens
import '../features/onboarding/splash_screen.dart';
import '../features/onboarding/welcome_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/onboarding/permissions_screen.dart';
import '../features/onboarding/auth_screen.dart';
import '../features/home/home_dashboard_screen.dart';
import '../features/home/celebration_screen.dart';
import '../features/journal/journal_screen.dart';
import '../features/journal/thought_capture_screen.dart';
import '../features/journal/saved_entry_screen.dart';
import '../features/intelligence/ai_analysis_screen.dart';
import '../features/intelligence/ai_insights_screen.dart';
import '../features/intelligence/project_blueprint_screen.dart';
import '../features/projects/projects_screen.dart';
import '../features/projects/project_detail_screen.dart';
import '../features/tasks/tasks_screen.dart';
import '../features/priorities/priorities_screen.dart';
import '../features/teams/teams_screen.dart';
import '../features/teams/invite_members_sheet.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/search/search_screen.dart';
import '../features/settings/settings_screen.dart';

class MarginApp extends StatelessWidget {
  const MarginApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MARGIN',
      debugShowCheckedModeBanner: false,
      theme: MarginTheme.lightTheme,
      themeMode: ThemeMode.light,
      home: const MainNavigationShell(),
    );
  }
}

enum AppFlowStep { splash, welcome, onboarding, permissions, auth, workspace }

class MainNavigationShell extends StatefulWidget {
  final AppFlowStep? initialFlow;

  const MainNavigationShell({super.key, this.initialFlow});

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
  late AppFlowStep _currentFlow = widget.initialFlow ?? AppFlowStep.splash;
  int _selectedTab = 0;

  bool get _onboardingComplete =>
      StorageService.instance.isInitialized &&
      (StorageService.instance.settingsBox.get(
                'onboarding_complete',
                defaultValue: false,
              ) ==
              true ||
          AppPreferences.instance.onboardingComplete);

  void _finishOnboarding() {
    AppPreferences.instance.setOnboardingComplete(true);
    if (StorageService.instance.isInitialized) {
      StorageService.instance.settingsBox.put('onboarding_complete', true);
    }
    setState(() => _currentFlow = AppFlowStep.workspace);
  }

  void _navigateTo(Widget screen) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  void _openCapture({JournalEntry? entry, bool voiceMode = false}) {
    _navigateTo(
      ThoughtCaptureScreen(
        initialEntry: entry,
        startInVoiceMode: voiceMode,
        onSaved: (_) => Navigator.pop(context),
        onAnalyzeImmediately: (entryToAnalyze) {
          Navigator.pop(context);
          _startAnalysis(entryToAnalyze);
        },
      ),
    );
  }

  void _startAnalysis(JournalEntry entry, {bool forceCloud = false}) {
    _navigateTo(
      AIAnalysisScreen(
        entry: entry,
        forceCloud: forceCloud,
        onAnalysisComplete: (analysis) {
          Navigator.pop(context);
          _openInsights(entry, analysis);
        },
        onCancel: () => Navigator.pop(context),
      ),
    );
  }

  void _openInsights(JournalEntry entry, AnalysisResult analysis) {
    _navigateTo(
      AIInsightsScreen(
        entry: entry,
        analysis: analysis,
        onOpenBlueprint: () {
          _navigateTo(
            ProjectBlueprintScreen(entry: entry, analysis: analysis),
          );
        },
        onProjectCreated: (project) {
          Navigator.pop(context);
          _openProjectDetail(project);
        },
        onSavedInsight: () {
          Navigator.pop(context);
          setState(() => _selectedTab = 1);
        },
      ),
    );
  }

  void _openProjectDetail(Project project) {
    _navigateTo(
      ProjectDetailScreen(
        project: project,
        onOpenBlueprint: () {
          final linkedEntry = StateService.instance.journalEntries
              .where(
                (e) =>
                    e.id == project.sourceJournalId ||
                    project.linkedJournalIds.contains(e.id),
              )
              .firstOrNull;
          final entry = linkedEntry ??
              JournalEntry(
                id: project.sourceJournalId ?? 'proj_${project.id}',
                title: project.name,
                content: project.description,
                createdAt: DateTime.now(),
                updatedAt: project.updatedAt,
                linkedProjectId: project.id,
                linkedProjectName: project.name,
              );
          _navigateTo(
            ProjectBlueprintScreen(entry: entry, linkedProject: project),
          );
        },
        onOpenSourceThought: (entry) => _openSavedEntry(entry),
      ),
    );
  }

  void _openSavedEntry(JournalEntry entry) {
    _navigateTo(
      SavedEntryScreen(
        entry: entry,
        onEdit: () {
          Navigator.pop(context);
          _openCapture(entry: entry);
        },
        onAnalyze: () {
          Navigator.pop(context);
          _startAnalysis(entry);
        },
        onAnalyzeWithCloud: () {
          Navigator.pop(context);
          _startAnalysis(entry, forceCloud: true);
        },
        onDeleted: () => Navigator.pop(context),
        onOpenProject: (project) {
          Navigator.pop(context);
          _openProjectDetail(project);
        },
        onOpenAnalysis: (analysis) {
          Navigator.pop(context);
          _openInsights(entry, analysis);
        },
      ),
    );
  }

  void _openSearch() {
    _navigateTo(
      GlobalSearchScreen(
        onSelectProject: (project) {
          Navigator.pop(context);
          _openProjectDetail(project);
        },
        onSelectEntry: (entry) {
          Navigator.pop(context);
          _openSavedEntry(entry);
        },
      ),
    );
  }

  void _openTasks() {
    _navigateTo(
      TasksScreen(
        onOpenPriorities: () => _navigateTo(
          PrioritiesScreen(onSelectProject: _openProjectDetail),
        ),
      ),
    );
  }

  void _openSettings() {
    _navigateTo(
      SettingsScreen(
        onShowCelebration: () => _navigateTo(
          CelebrationScreen(onDismiss: () => Navigator.pop(context)),
        ),
        onSignIn: () => _navigateTo(
          AuthScreen(onAuthenticated: () => Navigator.pop(context)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: StateService.instance,
      builder: (context, _) {
        final secError = StateService.instance.storageSecurityError;
        if (secError != null) {
          return _StorageLockedScreen(error: secError);
        }

        switch (_currentFlow) {
          case AppFlowStep.splash:
            return SplashScreen(
              onContinue: () => setState(
                () => _currentFlow = _onboardingComplete
                    ? AppFlowStep.workspace
                    : AppFlowStep.welcome,
              ),
            );
          case AppFlowStep.welcome:
            return WelcomeScreen(
              onGetStarted: () =>
                  setState(() => _currentFlow = AppFlowStep.onboarding),
              onLogin: () => setState(() => _currentFlow = AppFlowStep.auth),
            );
          case AppFlowStep.onboarding:
            return OnboardingScreen(
              onFinish: () =>
                  setState(() => _currentFlow = AppFlowStep.permissions),
              onSkip: _finishOnboarding,
            );
          case AppFlowStep.permissions:
            return PermissionsScreen(
              onContinue: () =>
                  setState(() => _currentFlow = AppFlowStep.workspace),
            );
          case AppFlowStep.auth:
            return AuthScreen(
              onAuthenticated: _finishOnboarding,
              onContinueWithoutAccount: _finishOnboarding,
            );
          case AppFlowStep.workspace:
            return _buildWorkspace(context);
        }
      },
    );
  }

  Widget _buildWorkspace(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= 900;

    final activeBody = switch (_selectedTab) {
      0 => HomeDashboardScreen(
          onOpenCapture: () => _openCapture(),
          onOpenVoiceCapture: () => _openCapture(voiceMode: true),
          onOpenNotifications: () => _navigateTo(const NotificationsScreen()),
          onOpenProfile: _openSettings,
          onSelectProject: _openProjectDetail,
          onSelectEntry: _openSavedEntry,
          onSeeAllProjects: () => setState(() => _selectedTab = 2),
          onSeeJournal: () => setState(() => _selectedTab = 1),
          onSeeAllTasks: _openTasks,
          onOpenSearch: _openSearch,
        ),
      1 => JournalScreen(
          onSelectEntry: _openSavedEntry,
          onAnalyzeEntry: _startAnalysis,
          onNewEntry: () => _openCapture(),
          onOpenSearch: _openSearch,
        ),
      2 => ProjectsScreen(
          onSelectProject: _openProjectDetail,
          onCreateProject: () => _openCapture(),
          onOpenTasks: _openTasks,
        ),
      _ => TeamsScreen(onInviteTap: () => InviteMembersSheet.show(context)),
    };

    final shortcuts = <ShortcutActivator, VoidCallback>{
      const SingleActivator(LogicalKeyboardKey.keyN, control: true):
          () => _openCapture(),
      const SingleActivator(LogicalKeyboardKey.keyN, meta: true):
          () => _openCapture(),
      const SingleActivator(LogicalKeyboardKey.keyK, control: true):
          _openSearch,
      const SingleActivator(LogicalKeyboardKey.keyK, meta: true): _openSearch,
      const SingleActivator(LogicalKeyboardKey.digit1, control: true): () =>
          setState(() => _selectedTab = 0),
      const SingleActivator(LogicalKeyboardKey.digit2, control: true): () =>
          setState(() => _selectedTab = 1),
      const SingleActivator(LogicalKeyboardKey.digit3, control: true): () =>
          setState(() => _selectedTab = 2),
      const SingleActivator(LogicalKeyboardKey.digit4, control: true): () =>
          setState(() => _selectedTab = 3),
    };

    final content = isDesktop
        ? _DesktopLayout(
            selectedTab: _selectedTab,
            onTabSelected: (index) => setState(() => _selectedTab = index),
            body: activeBody,
            onCapture: () => _openCapture(),
            onSearch: _openSearch,
            onTasks: _openTasks,
            onFocus: () => _navigateTo(
              PrioritiesScreen(onSelectProject: _openProjectDetail),
            ),
            onSettings: _openSettings,
          )
        : Scaffold(
            backgroundColor: MarginColors.canvas,
            body: activeBody,
            bottomNavigationBar: MarginBottomNav(
              currentIndex: _selectedTab,
              onTabSelected: (index) =>
                  setState(() => _selectedTab = index),
              onCaptureTap: () => _openCapture(),
            ),
          );

    return CallbackShortcuts(
      bindings: shortcuts,
      child: Focus(autofocus: true, child: content),
    );
  }
}

class _DesktopLayout extends StatelessWidget {
  final int selectedTab;
  final ValueChanged<int> onTabSelected;
  final Widget body;
  final VoidCallback onCapture;
  final VoidCallback onSearch;
  final VoidCallback onTasks;
  final VoidCallback onFocus;
  final VoidCallback onSettings;

  const _DesktopLayout({
    required this.selectedTab,
    required this.onTabSelected,
    required this.body,
    required this.onCapture,
    required this.onSearch,
    required this.onTasks,
    required this.onFocus,
    required this.onSettings,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MarginColors.canvas,
      body: Row(
        children: [
          _Sidebar(
            selectedTab: selectedTab,
            onTabSelected: onTabSelected,
            onCapture: onCapture,
            onSearch: onSearch,
            onTasks: onTasks,
            onFocus: onFocus,
            onSettings: onSettings,
          ),
          const VerticalDivider(
            width: 1,
            thickness: 1,
            color: MarginColors.borderSubtle,
          ),
          Expanded(
            child: Column(
              children: [
                _DesktopCommandBar(
                  onSearch: onSearch,
                  onCapture: onCapture,
                  onNotifications: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const NotificationsScreen(),
                    ),
                  ),
                ),
                Expanded(child: body),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  final int selectedTab;
  final ValueChanged<int> onTabSelected;
  final VoidCallback onCapture;
  final VoidCallback onSearch;
  final VoidCallback onTasks;
  final VoidCallback onFocus;
  final VoidCallback onSettings;

  const _Sidebar({
    required this.selectedTab,
    required this.onTabSelected,
    required this.onCapture,
    required this.onSearch,
    required this.onTasks,
    required this.onFocus,
    required this.onSettings,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 248,
      color: MarginColors.canvasRaised,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
                      child: Row(
                        children: [
                          const MarginMark(state: MarginState.idle, size: 26),
                          const SizedBox(width: 9),
                          Text(
                            'MARGIN',
                            style: MarginTypography.navLabel.copyWith(
                              letterSpacing: 2.6,
                              color: MarginColors.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                      child: InkWell(
                        onTap: onSettings,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: MarginColors.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: MarginColors.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Workspace',
                                style: MarginTypography.micro.copyWith(
                                  color: MarginColors.textFaint,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const MarginScopePill(compact: false, showRole: true),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                      child: FilledButton.icon(
                        onPressed: onCapture,
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('New thought'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          alignment: Alignment.centerLeft,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                        ),
                      ),
                    ),
                    _SidebarItem(
                      icon: Icons.home_outlined,
                      selectedIcon: Icons.home_rounded,
                      label: 'Home',
                      selected: selectedTab == 0,
                      onTap: () => onTabSelected(0),
                    ),
                    _SidebarItem(
                      icon: Icons.menu_book_outlined,
                      selectedIcon: Icons.menu_book_rounded,
                      label: 'Journal',
                      selected: selectedTab == 1,
                      onTap: () => onTabSelected(1),
                    ),
                    _SidebarItem(
                      icon: Icons.folder_outlined,
                      selectedIcon: Icons.folder_rounded,
                      label: 'Projects',
                      selected: selectedTab == 2,
                      onTap: () => onTabSelected(2),
                    ),
                    _SidebarItem(
                      icon: Icons.people_outline_rounded,
                      selectedIcon: Icons.people_rounded,
                      label: 'Shared workspace',
                      selected: selectedTab == 3,
                      onTap: () => onTabSelected(3),
                    ),
                    const Padding(
                      padding: EdgeInsets.fromLTRB(18, 12, 18, 6),
                      child: Divider(height: 1),
                    ),
                    _SidebarItem(
                      icon: Icons.task_alt_rounded,
                      label: 'Tasks',
                      onTap: onTasks,
                    ),
                    _SidebarItem(
                      icon: Icons.bolt_outlined,
                      label: 'Focus',
                      onTap: onFocus,
                    ),
                    _SidebarItem(
                      icon: Icons.search_rounded,
                      label: 'Search',
                      trailing: '⌘K',
                      onTap: onSearch,
                    ),
                  ],
                ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 6, 4, 10),
              child: _SidebarItem(
                icon: Icons.settings_outlined,
                label: 'Settings & sync',
                onTap: onSettings,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  final IconData icon;
  final IconData? selectedIcon;
  final String label;
  final bool selected;
  final String? trailing;
  final VoidCallback onTap;

  const _SidebarItem({
    required this.icon,
    this.selectedIcon,
    required this.label,
    this.selected = false,
    this.trailing,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? MarginColors.lavender : MarginColors.textSecondary;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 1),
      child: Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
              color: selected ? MarginColors.lavenderGhost : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(selected ? (selectedIcon ?? icon) : icon, size: 18, color: color),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MarginTypography.bodySmall.copyWith(
                      color: selected ? MarginColors.textPrimary : color,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
                if (trailing != null)
                  Text(trailing!, style: MarginTypography.micro),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DesktopCommandBar extends StatelessWidget {
  final VoidCallback onSearch;
  final VoidCallback onCapture;
  final VoidCallback onNotifications;

  const _DesktopCommandBar({
    required this.onSearch,
    required this.onCapture,
    required this.onNotifications,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: MarginColors.borderSubtle)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: InkWell(
                  onTap: onSearch,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 11),
                    decoration: BoxDecoration(
                      color: MarginColors.surfaceInset,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: MarginColors.border),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.search_rounded,
                          size: 16,
                          color: MarginColors.textMuted,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Search thoughts and projects',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: MarginTypography.caption,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text('⌘K', style: MarginTypography.micro),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          IconButton(
            onPressed: onCapture,
            tooltip: 'New thought (⌘N)',
            icon: const Icon(Icons.add_rounded, size: 20),
          ),
          IconButton(
            onPressed: onNotifications,
            tooltip: 'Notifications',
            icon: const Icon(Icons.notifications_none_rounded, size: 20),
          ),
        ],
      ),
    );
  }
}

class _StorageLockedScreen extends StatelessWidget {
  final StorageSecurityException error;

  const _StorageLockedScreen({required this.error});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MarginColors.canvas,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const MarginMark(state: MarginState.error, size: 56),
                  const SizedBox(height: 18),
                  Text(
                    'Encrypted storage is locked',
                    style: MarginTypography.headingMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    error.message,
                    style: MarginTypography.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'MARGIN will not fall back to unencrypted storage.',
                    style: MarginTypography.caption,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: () => StateService.instance.initialize(),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Try unlocking again'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
