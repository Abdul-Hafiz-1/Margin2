import 'package:flutter/material.dart';

import '../../core/models/models.dart';
import '../../core/services/state_service.dart';
import '../../shared/components/empty_state.dart';
import '../../shared/components/journal_entry_card.dart';
import '../../shared/components/margin_ui.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';

class JournalScreen extends StatefulWidget {
  final ValueChanged<JournalEntry> onSelectEntry;
  final ValueChanged<JournalEntry> onAnalyzeEntry;
  final VoidCallback onNewEntry;
  final VoidCallback? onOpenSearch;

  const JournalScreen({
    super.key,
    required this.onSelectEntry,
    required this.onAnalyzeEntry,
    required this.onNewEntry,
    this.onOpenSearch,
  });

  @override
  State<JournalScreen> createState() => _JournalScreenState();
}

class _JournalScreenState extends State<JournalScreen> {
  static const _filters = ['All', 'Voice', 'Analysed', 'In a project', 'Drafts'];
  static const _scopes = ['Any scope', 'Personal', 'Shared'];

  String _filter = 'All';
  String _scope = 'Any scope';
  String _query = '';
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
        final entries = state.journalEntries.where(_matches).toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

        final groups = <String, List<JournalEntry>>{};
        for (final entry in entries) {
          final key = _groupLabel(entry.createdAt);
          groups.putIfAbsent(key, () => []).add(entry);
        }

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
                              'Journal',
                              style: MarginTypography.displaySmall,
                            ),
                          ),
                          const MarginScopePill(compact: true),
                          const SizedBox(width: 8),
                          FilledButton.icon(
                            onPressed: widget.onNewEntry,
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
                        '${state.journalEntries.length} ${state.journalEntries.length == 1 ? 'thought' : 'thoughts'} saved. Newest first.',
                        style: MarginTypography.bodySmall,
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _searchController,
                        onChanged: (value) => setState(() => _query = value.trim()),
                        decoration: InputDecoration(
                          hintText: 'Search your thoughts',
                          prefixIcon: const Icon(Icons.search_rounded, size: 19),
                          suffixIcon: _query.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Clear search',
                                  icon: const Icon(Icons.close_rounded, size: 17),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _query = '');
                                  },
                                ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 36,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _filters.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 6),
                          itemBuilder: (context, index) {
                            final filter = _filters[index];
                            return ChoiceChip(
                              label: Text(filter),
                              selected: _filter == filter,
                              onSelected: (_) => setState(() => _filter = filter),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Text('Scope', style: MarginTypography.micro),
                          const SizedBox(width: 8),
                          DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _scope,
                              isDense: true,
                              dropdownColor: MarginColors.surfaceHigh,
                              style: MarginTypography.caption.copyWith(
                                color: MarginColors.textPrimary,
                              ),
                              items: _scopes
                                  .map(
                                    (scope) => DropdownMenuItem(
                                      value: scope,
                                      child: Text(scope),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (value) =>
                                  setState(() => _scope = value ?? _scope),
                            ),
                          ),
                          const Spacer(),
                          if (_query.isNotEmpty || _filter != 'All' || _scope != 'Any scope')
                            TextButton(
                              onPressed: () {
                                _searchController.clear();
                                setState(() {
                                  _query = '';
                                  _filter = 'All';
                                  _scope = 'Any scope';
                                });
                              },
                              child: const Text('Reset'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                    ],
                  ),
                ),
                if (entries.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyStateWidget(
                      type: EmptyStateType.emptyJournal,
                      title: _query.isEmpty && _filter == 'All'
                          ? 'Nothing written yet'
                          : 'No thoughts match',
                      description: _query.isEmpty && _filter == 'All'
                          ? 'Capture one thought in your own words. Nothing is analysed or shared without your say.'
                          : 'Try a different search, filter, or scope.',
                      actionLabel: _query.isEmpty && _filter == 'All'
                          ? 'Capture a thought'
                          : 'Clear filters',
                      onActionTap: _query.isEmpty && _filter == 'All'
                          ? widget.onNewEntry
                          : () {
                              _searchController.clear();
                              setState(() {
                                _query = '';
                                _filter = 'All';
                                _scope = 'Any scope';
                              });
                            },
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 40),
                    sliver: SliverList.builder(
                      itemCount: groups.length,
                      itemBuilder: (context, groupIndex) {
                        final key = groups.keys.elementAt(groupIndex);
                        final groupEntries = groups[key]!;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 14, bottom: 2),
                              child: Text(
                                key.toUpperCase(),
                                style: MarginTypography.overline,
                              ),
                            ),
                            ...groupEntries.map(
                              (entry) => JournalEntryCard(
                                entry: entry,
                                onTap: () => widget.onSelectEntry(entry),
                                onAnalyzeTap: () => widget.onAnalyzeEntry(entry),
                              ),
                            ),
                          ],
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

  bool _matches(JournalEntry entry) {
    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      final matches = entry.title.toLowerCase().contains(q) ||
          entry.content.toLowerCase().contains(q) ||
          entry.tags.any((t) => t.toLowerCase().contains(q));
      if (!matches) return false;
    }
    final shared =
        entry.workspaceId != null && entry.workspaceId != 'personal_local';
    if (_scope == 'Personal' && shared) return false;
    if (_scope == 'Shared' && !shared) return false;

    switch (_filter) {
      case 'Voice':
        return entry.isVoice;
      case 'Analysed':
        return entry.isAnalyzed;
      case 'In a project':
        return entry.linkedProjectId != null;
      case 'Drafts':
        return entry.isDraft;
      default:
        return true;
    }
  }

  String _groupLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    final diff = today.difference(target).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    if (diff < 7) return '$diff days ago';
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    if (date.year == now.year) {
      return '${date.day} ${months[date.month - 1]}';
    }
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }
}
