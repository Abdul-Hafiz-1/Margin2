import 'package:flutter/material.dart';

import '../../core/models/models.dart';
import '../../core/services/state_service.dart';
import '../../shared/components/empty_state.dart';
import '../../shared/components/margin_ui.dart';
import '../../shared/components/project_card.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';

class ProjectsScreen extends StatefulWidget {
  final ValueChanged<Project> onSelectProject;
  final VoidCallback onCreateProject;
  final VoidCallback? onOpenTasks;

  const ProjectsScreen({
    super.key,
    required this.onSelectProject,
    required this.onCreateProject,
    this.onOpenTasks,
  });

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  String _selectedFilter = 'All';
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: StateService.instance,
      builder: (context, _) {
        final state = StateService.instance;
        final projects = state.projects.where((p) {
          if (_selectedFilter == 'Active' && p.isArchived) return false;
          if (_selectedFilter == 'Archived' && !p.isArchived) return false;
          if (_searchQuery.isEmpty) return true;
          final q = _searchQuery.toLowerCase();
          return p.name.toLowerCase().contains(q) ||
              p.description.toLowerCase().contains(q) ||
              p.category.toLowerCase().contains(q);
        }).toList();

        final totalOpen = state.tasks.where((t) => !t.isCompleted).length;

        return Scaffold(
          backgroundColor: MarginColors.canvas,
          body: SafeArea(
            bottom: false,
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                  sliver: SliverList.list(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Projects',
                              style: MarginTypography.displaySmall,
                            ),
                          ),
                          const MarginScopePill(compact: true),
                          const SizedBox(width: 8),
                          FilledButton.icon(
                            onPressed: widget.onCreateProject,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 40),
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                            ),
                            icon: const Icon(Icons.add_rounded, size: 17),
                            label: const Text('New'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        state.projects.isEmpty
                            ? 'A project starts with a thought you choose to structure.'
                            : '${state.projects.length} ${state.projects.length == 1 ? 'project' : 'projects'} · $totalOpen open ${totalOpen == 1 ? 'task' : 'tasks'}',
                        style: MarginTypography.bodySmall,
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _searchController,
                        onChanged: (value) =>
                            setState(() => _searchQuery = value.trim()),
                        decoration: InputDecoration(
                          hintText: 'Search projects',
                          prefixIcon: const Icon(Icons.search_rounded, size: 19),
                          suffixIcon: _searchQuery.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Clear search',
                                  icon: const Icon(Icons.close_rounded, size: 17),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          for (final filter in const ['All', 'Active', 'Archived'])
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text(filter),
                                selected: _selectedFilter == filter,
                                onSelected: (_) =>
                                    setState(() => _selectedFilter = filter),
                              ),
                            ),
                          const Spacer(),
                          if (widget.onOpenTasks != null)
                            TextButton(
                              onPressed: widget.onOpenTasks,
                              child: const Text('All tasks'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                    ],
                  ),
                ),
                if (projects.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyStateWidget(
                      type: EmptyStateType.noProjects,
                      title: _searchQuery.isEmpty && _selectedFilter == 'All'
                          ? 'No projects yet'
                          : 'No projects match',
                      description: _searchQuery.isEmpty && _selectedFilter == 'All'
                          ? 'Projects are optional. Review a thought and choose to structure it when the work is real.'
                          : 'Try another search or filter.',
                      actionLabel: _searchQuery.isEmpty && _selectedFilter == 'All'
                          ? 'Capture a thought'
                          : 'Clear filters',
                      onActionTap: _searchQuery.isEmpty && _selectedFilter == 'All'
                          ? widget.onCreateProject
                          : () {
                              _searchController.clear();
                              setState(() {
                                _searchQuery = '';
                                _selectedFilter = 'All';
                              });
                            },
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
                    sliver: SliverList.separated(
                      itemCount: projects.length,
                      separatorBuilder: (_, _) => const Divider(
                        height: 1,
                        color: MarginColors.borderSubtle,
                      ),
                      itemBuilder: (context, index) {
                        final project = projects[index];
                        final scopedTasks = state.tasks
                            .where((t) => t.projectId == project.id)
                            .toList();
                        return ProjectCard(
                          project: project,
                          progressOverride:
                              marginProjectProgress(project, state.tasks),
                          openTaskCount:
                              scopedTasks.where((t) => !t.isCompleted).length,
                          totalTaskCount: scopedTasks.length,
                          onTap: () => widget.onSelectProject(project),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
