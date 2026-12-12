import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../core/utils/haptic.dart';
import '../../data/services/career_service.dart';

class FacultyRatingScreen extends StatefulWidget {
  const FacultyRatingScreen({super.key});

  @override
  State<FacultyRatingScreen> createState() => _FacultyRatingScreenState();
}

class _FacultyRatingScreenState extends State<FacultyRatingScreen> {
  final RxList<Faculty> _faculty = <Faculty>[].obs;
  final RxBool _loading = true.obs;
  final RxString _error = ''.obs;
  final RxSet<String> _ratedIds = <String>{}.obs;
  final RxMap<String, int> _ratings = <String, int>{}.obs;
  final RxMap<String, String> _feedbacks = <String, String>{}.obs;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    _loading.value = true;
    _error.value = '';
    try {
      final list = await CareerService.instance.getFaculty();
      _faculty.assignAll(list);
    } catch (e) {
      _error.value = 'Failed to load faculty';
    } finally {
      _loading.value = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    return Scaffold(
      backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surface,
      appBar: AppBar(
        title: const Text('Faculty Rating'),
        backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surface,
      ),
      body: Obx(() {
        if (_loading.value) {
          return _buildLoading();
        }
        if (_error.value.isNotEmpty) {
          return _buildError();
        }
        if (_faculty.isEmpty) {
          return _buildEmpty(isDark);
        }
        return RefreshIndicator(
          onRefresh: _load,
          child: ListView.separated(
            padding: const EdgeInsets.all(AppSpacing.lg),
            physics: const AlwaysScrollableScrollPhysics(),
            itemCount: _faculty.length,
            separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
            itemBuilder: (context, i) => _buildCard(_faculty[i], isDark),
          ),
        );
      }),
    );
  }

  Widget _buildCard(Faculty f, bool isDark) {
    return Obx(
      () => Card(
        color: isDark ? AppColors.cardDark : AppColors.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.lg)),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
          childrenPadding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
          leading: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.accentPrimary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(AppRadii.md),
            ),
            child: Center(
              child: Text(
                f.name.isNotEmpty ? f.name.substring(0, 1) : '?',
                style: const TextStyle(
                  color: AppColors.accentPrimary,
                  fontWeight: FontWeight.w800,
                  fontSize: 20,
                ),
              ),
            ),
          ),
          title: Text(f.name, style: context.textTheme.titleMedium),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 2),
              Text(f.department, style: context.textTheme.bodySmall),
              Text(f.subject, style: context.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
            ],
          ),
          trailing: Obx(
            () => _ratedIds.contains(f.id)
                ? Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppRadii.full),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.star_rounded, size: 14, color: AppColors.success),
                        const SizedBox(width: 2),
                        Text(
                          '${_ratings[f.id] ?? 0}',
                          style: const TextStyle(
                            color: AppColors.success,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  )
                : const Icon(Icons.chevron_right_rounded),
          ),
          children: [
            const Divider(),
            const SizedBox(height: AppSpacing.sm),
            // Star Rating Widget
            _StarRatingWidget(
              facultyId: f.id,
              initialRating: _ratings[f.id] ?? 0,
              onRatingChanged: (rating) {
                _ratings[f.id] = rating;
              },
            ),
            const SizedBox(height: AppSpacing.md),
            // Feedback TextField
            TextField(
              decoration: InputDecoration(
                hintText: 'Share your feedback (optional)',
                prefixIcon: const Icon(Icons.feedback_outlined, size: 20),
                filled: true,
                fillColor: isDark ? AppColors.surfaceAltDark : AppColors.surfaceAlt,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadii.md),
                  borderSide: BorderSide.none,
                ),
              ),
              maxLines: 3,
              onChanged: (val) => _feedbacks[f.id] = val,
            ),
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              width: double.infinity,
              child: Obx(
                () => ElevatedButton.icon(
                  onPressed: () => _submitRating(f.id),
                  icon: const Icon(Icons.send_rounded, size: 18),
                  label: Text(_ratedIds.contains(f.id) ? 'Update Rating' : 'Submit Rating'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accentPrimary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _submitRating(String facultyId) {
    final rating = _ratings[facultyId];
    if (rating == null || rating == 0) {
      context.showSnackbar('Please select a rating', isError: true);
      return;
    }

    HapticUtil.medium();

    if (_ratedIds.contains(facultyId)) {
      context.showSnackbar('Rating updated!');
    } else {
      _ratedIds.add(facultyId);
      context.showSnackbar('Rating submitted! Thanks for your feedback.');
    }
  }

  Widget _buildLoading() {
    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.lg),
      itemCount: 5,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (_, __) => Container(
        height: 80,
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
            Text('Could not load faculty', style: context.textTheme.titleMedium),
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
        const Icon(Icons.school_outlined, size: 64, color: AppColors.textDisabled),
        const SizedBox(height: AppSpacing.md),
        Center(
          child: Text('No faculty found', style: context.textTheme.titleMedium),
        ),
      ],
    );
  }
}

/// Animated 5-star rating widget.
class _StarRatingWidget extends StatefulWidget {
  final String facultyId;
  final int initialRating;
  final ValueChanged<int> onRatingChanged;

  const _StarRatingWidget({
    required this.facultyId,
    required this.initialRating,
    required this.onRatingChanged,
  });

  @override
  State<_StarRatingWidget> createState() => _StarRatingWidgetState();
}

class _StarRatingWidgetState extends State<_StarRatingWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  int _currentRating = 0;

  @override
  void initState() {
    super.initState();
    _currentRating = widget.initialRating;
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.3).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _animateStar(int index) {
    if (index <= _currentRating) {
      _controller.forward().then((_) => _controller.reverse());
    }
    HapticUtil.light();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Rate this faculty',
          style: context.textTheme.labelLarge,
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(5, (index) {
            final starIndex = index + 1;
            return GestureDetector(
              onTap: () {
                setState(() => _currentRating = starIndex);
                widget.onRatingChanged(starIndex);
                _animateStar(starIndex);
              },
              child: Obx(
                () => ScaleTransition(
                  scale: _scaleAnimation,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Icon(
                      starIndex <= _currentRating ? Icons.star_rounded : Icons.star_border_rounded,
                      color: starIndex <= _currentRating ? AppColors.warning : AppColors.textDisabled,
                      size: 40,
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: AppSpacing.xs),
        Obx(
          () => Center(
            child: Text(
              _getRatingText(_currentRating),
              style: TextStyle(
                color: _currentRating > 0 ? AppColors.warning : AppColors.textSecondary,
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _getRatingText(int rating) {
    switch (rating) {
      case 1:
        return 'Poor';
      case 2:
        return 'Fair';
      case 3:
        return 'Good';
      case 4:
        return 'Very Good';
      case 5:
        return 'Excellent';
      default:
        return 'Tap to rate';
    }
  }
}