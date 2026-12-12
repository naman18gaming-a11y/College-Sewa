import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../core/utils/haptic.dart';
import '../../data/services/career_service.dart';

class CampusPollsScreen extends StatefulWidget {
  const CampusPollsScreen({super.key});

  @override
  State<CampusPollsScreen> createState() => _CampusPollsScreenState();
}

class _CampusPollsScreenState extends State<CampusPollsScreen> {
  final RxList<Poll> _polls = <Poll>[].obs;
  final RxBool _loading = true.obs;
  final RxString _error = ''.obs;
  final RxSet<String> _votedPollIds = <String>{}.obs;
  final RxMap<String, String> _selectedOptions = <String, String>{}.obs;

  // In-memory storage for voted polls (simulates GetStorage)
  final Set<String> _votedPolls = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    _loading.value = true;
    _error.value = '';
    try {
      final list = await CareerService.instance.getPolls();
      _polls.assignAll(list);
      // Restore voted polls from memory
      for (final id in _votedPolls) {
        _votedPollIds.add(id);
      }
    } catch (e) {
      _error.value = 'Failed to load polls';
    } finally {
      _loading.value = false;
    }
  }

  List<Poll> get _activePolls => _polls.where((p) => p.isActive).toList();
  List<Poll> get _pastPolls => _polls.where((p) => !p.isActive).toList();

  void _vote(Poll poll) {
    final selected = _selectedOptions[poll.id];
    if (selected == null) {
      context.showSnackbar('Please select an option', isError: true);
      return;
    }

    if (_votedPollIds.contains(poll.id)) {
      context.showSnackbar('You have already voted on this poll', isError: true);
      return;
    }

    HapticUtil.medium();
    _votedPollIds.add(poll.id);
    _votedPolls.add(poll.id);

    // Update the poll option votes locally
    final pollIndex = _polls.indexWhere((p) => p.id == poll.id);
    if (pollIndex != -1) {
      final updatedOptions = poll.options.map((opt) {
        if (opt.id == selected) {
          return opt.copyWith(votes: opt.votes + 1);
        }
        return opt;
      }).toList();

      _polls[pollIndex] = Poll(
        id: poll.id,
        question: poll.question,
        options: updatedOptions,
        endDate: poll.endDate,
        isActive: poll.isActive,
      );
    }

    context.showSnackbar('Vote submitted! Thank you.');
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    return Scaffold(
      backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surface,
      appBar: AppBar(
        title: const Text('Campus Polls'),
        backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surface,
      ),
      body: Obx(() {
        if (_loading.value) {
          return _buildLoading();
        }
        if (_error.value.isNotEmpty) {
          return _buildError();
        }
        if (_polls.isEmpty) {
          return _buildEmpty(isDark);
        }
        return RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              if (_activePolls.isNotEmpty) ...[
                Text('Active Polls', style: context.textTheme.titleMedium),
                const SizedBox(height: AppSpacing.md),
                ..._activePolls.map((p) => Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: _PollCard(
                        poll: p,
                        hasVoted: _votedPollIds.contains(p.id),
                        selectedOption: _selectedOptions[p.id],
                        onOptionSelected: (optId) {
                          _selectedOptions[p.id] = optId;
                        },
                        onVote: () => _vote(p),
                      ),
                    )),
              ],
              if (_pastPolls.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                _PastPollsSection(
                  polls: _pastPolls,
                  votedPollIds: _votedPollIds,
                  selectedOptions: _selectedOptions,
                ),
              ],
            ],
          ),
        );
      }),
    );
  }

  Widget _buildLoading() {
    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.lg),
      itemCount: 3,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (_, __) => Container(
        height: 160,
        decoration: BoxDecoration(
          color: Theme.of(context).cardTheme.color,
          borderRadius: BorderRadius.circular(AppRadii.lg),
        ),
        child: const Center(child: CircularProgressIndicator()),
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline_rounded, size: 64, color: AppColors.danger),
            const SizedBox(height: AppSpacing.md),
            Text('Could not load polls', style: context.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            Text(_error.value, style: context.textTheme.bodySmall, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.lg),
            ElevatedButton.icon(
              onPressed: () {
                HapticUtil.light();
                _load();
              },
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmpty(bool isDark) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 80),
        const Icon(Icons.poll_outlined, size: 64, color: AppColors.textDisabled),
        const SizedBox(height: AppSpacing.md),
        Center(
          child: Text('No polls available', style: context.textTheme.titleMedium),
        ),
      ],
    );
  }
}

class _PollCard extends StatelessWidget {
  final Poll poll;
  final bool hasVoted;
  final String? selectedOption;
  final ValueChanged<String> onOptionSelected;
  final VoidCallback onVote;

  const _PollCard({
    required this.poll,
    required this.hasVoted,
    required this.selectedOption,
    required this.onOptionSelected,
    required this.onVote,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    return Card(
      color: isDark ? AppColors.cardDark : AppColors.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.lg)),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xxs),
                  decoration: BoxDecoration(
                    color: AppColors.info.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadii.sm),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.how_to_vote_rounded, size: 14, color: AppColors.info),
                      const SizedBox(width: AppSpacing.xxs),
                      Text(
                        hasVoted ? 'Voted' : 'Active',
                        style: const TextStyle(
                          color: AppColors.info,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                const Icon(Icons.schedule_rounded, size: 14, color: AppColors.textSecondary),
                const SizedBox(width: AppSpacing.xxs),
                Text(
                  'Ends ${_formatDate(poll.endDate)}',
                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(poll.question, style: context.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.md),
            ...poll.options.map((opt) => _PollOptionTile(
                  option: opt,
                  totalVotes: poll.totalVotes + (hasVoted ? 1 : 0),
                  isSelected: selectedOption == opt.id,
                  showResults: hasVoted,
                  enabled: !hasVoted,
                  onTap: () => onOptionSelected(opt.id),
                )),
            const SizedBox(height: AppSpacing.md),
            if (!hasVoted)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: selectedOption != null ? onVote : null,
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                  child: const Text('Submit Vote'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final diff = date.difference(DateTime.now());
    if (diff.isNegative) return 'Ended';
    if (diff.inDays > 0) return 'in ${diff.inDays} days';
    if (diff.inHours > 0) return 'in ${diff.inHours} hours';
    return 'soon';
  }
}

class _PollOptionTile extends StatelessWidget {
  final PollOption option;
  final int totalVotes;
  final bool isSelected;
  final bool showResults;
  final bool enabled;
  final VoidCallback onTap;

  const _PollOptionTile({
    required this.option,
    required this.totalVotes,
    required this.isSelected,
    required this.showResults,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final percentage = totalVotes > 0 ? (option.votes / totalVotes * 100) : 0.0;

    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary.withValues(alpha: 0.1)
              : (context.isDark ? AppColors.surfaceAltDark : AppColors.surfaceAlt),
          borderRadius: BorderRadius.circular(AppRadii.md),
          border: Border.all(
            color: isSelected ? AppColors.primary : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Stack(
          children: [
            // Animated progress bar
            if (showResults)
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: percentage / 100),
                duration: const Duration(milliseconds: 800),
                curve: Curves.easeOutCubic,
                builder: (context, value, _) {
                  return FractionallySizedBox(
                    widthFactor: value.clamp(0.0, 1.0),
                    child: Container(
                      height: 52,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.primary.withValues(alpha: 0.2)
                            : AppColors.textSecondary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(AppRadii.md - 1.5),
                      ),
                    ),
                  );
                },
              ),
            // Content
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.md),
              child: Row(
                children: [
                  if (!showResults)
                    Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isSelected ? AppColors.primary : AppColors.textSecondary,
                          width: 2,
                        ),
                        color: isSelected ? AppColors.primary : Colors.transparent,
                      ),
                      child: isSelected
                          ? const Icon(Icons.check_rounded, size: 14, color: Colors.white)
                          : null,
                    ),
                  if (!showResults) const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      option.label,
                      style: TextStyle(
                        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                        color: isSelected ? AppColors.primary : null,
                      ),
                    ),
                  ),
                  if (showResults) ...[
                    Text(
                      '${percentage.toStringAsFixed(1)}%',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: isSelected ? AppColors.primary : AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      '(${option.votes})',
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PastPollsSection extends StatefulWidget {
  final List<Poll> polls;
  final RxSet<String> votedPollIds;
  final RxMap<String, String> selectedOptions;

  const _PastPollsSection({
    required this.polls,
    required this.votedPollIds,
    required this.selectedOptions,
  });

  @override
  State<_PastPollsSection> createState() => _PastPollsSectionState();
}

class _PastPollsSectionState extends State<_PastPollsSection> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: () {
            HapticUtil.light();
            setState(() => _expanded = !_expanded);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Row(
              children: [
                Text('Past Polls', style: context.textTheme.titleMedium),
                const SizedBox(width: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.textSecondary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadii.full),
                  ),
                  child: Text(
                    '${widget.polls.length}',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                ),
                const Spacer(),
                AnimatedRotation(
                  turns: _expanded ? 0.5 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: const Icon(Icons.keyboard_arrow_down_rounded),
                ),
              ],
            ),
          ),
        ),
        AnimatedCrossFade(
          firstChild: const SizedBox.shrink(),
          secondChild: Column(
            children: widget.polls.map((p) => Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: _PollCard(
                    poll: p,
                    hasVoted: widget.votedPollIds.contains(p.id),
                    selectedOption: widget.selectedOptions[p.id],
                    onOptionSelected: (_) {},
                    onVote: () {},
                  ),
                )).toList(),
          ),
          crossFadeState: _expanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
          duration: const Duration(milliseconds: 250),
        ),
      ],
    );
  }
}