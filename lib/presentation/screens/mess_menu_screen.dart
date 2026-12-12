import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../data/models/hostel.dart';
import '../../data/services/hostel_service.dart';
import '../../app/theme.dart';
import '../../core/utils/extensions.dart';

class MessMenuScreen extends StatefulWidget {
  const MessMenuScreen({super.key});

  @override
  State<MessMenuScreen> createState() => _MessMenuScreenState();
}

class _MessMenuScreenState extends State<MessMenuScreen>
    with SingleTickerProviderStateMixin {
  final HostelService _hostelService = HostelService.instance;

  final RxList<MessDayMenu> weeklyMenu = <MessDayMenu>[].obs;
  final RxInt selectedDayIndex = 0.obs;
  final RxBool isLoading = true.obs;
  late TabController _tabController;

  final List<String> _days = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun'
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 7, vsync: this);
    _tabController.addListener(_onTabChanged);
    _loadMessMenu();
    _setCurrentDay();
  }

  void _setCurrentDay() {
    final today = DateTime.now().weekday;
    // Convert from DateTime weekday (1=Mon, 7=Sun) to our index (0=Mon)
    selectedDayIndex.value = today - 1;
    _tabController.animateTo(today - 1);
  }

  void _onTabChanged() {
    if (!_tabController.indexIsChanging) {
      selectedDayIndex.value = _tabController.index;
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadMessMenu() async {
    isLoading.value = true;
    try {
      final menu = await _hostelService.getMessMenu();
      weeklyMenu.value = menu;
    } finally {
      isLoading.value = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mess Menu'),
        centerTitle: true,
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.center,
          indicatorColor: AppColors.primary,
          labelColor: AppColors.primary,
          unselectedLabelColor: isDark ? Colors.grey[400] : Colors.grey[600],
          tabs: List.generate(
            7,
            (index) => Obx(() {
              final isSelected = selectedDayIndex.value == index;
              return Tab(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: isSelected
                      ? BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        )
                      : null,
                  child: Text(_days[index]),
                ),
              );
            }),
          ),
        ),
      ),
      body: Obx(() {
        if (isLoading.value) {
          return const Center(
            child: CircularProgressIndicator(),
          );
        }

        if (weeklyMenu.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.restaurant_menu,
                  size: 64,
                  color: isDark ? Colors.grey[600] : Colors.grey[400],
                ),
                const SizedBox(height: 16),
                Text(
                  'No menu available',
                  style: TextStyle(
                    color: isDark ? Colors.grey[400] : Colors.grey[600],
                  ),
                ),
              ],
            ),
          );
        }

        return TabBarView(
          controller: _tabController,
          children: weeklyMenu.map((dayMenu) {
            return _buildDayMenu(dayMenu, isDark);
          }).toList(),
        );
      }),
    );
  }

  Widget _buildDayMenu(MessDayMenu dayMenu, bool isDark) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Day Header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.primary,
                  AppColors.primary.withValues(alpha: 0.7),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.calendar_today,
                  size: 40,
                  color: Colors.white,
                ),
                const SizedBox(height: 12),
                Text(
                  dayMenu.day,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Meal Cards — category accents from the app palette (raw
          // green/purple/indigo were old-theme hues).
          _buildMealCard(
            meal: dayMenu.breakfast,
            icon: Icons.free_breakfast,
            color: AppColors.accentWarningDark,
            isDark: isDark,
          ),
          const SizedBox(height: 16),
          _buildMealCard(
            meal: dayMenu.lunch,
            icon: Icons.lunch_dining,
            color: AppColors.success,
            isDark: isDark,
          ),
          const SizedBox(height: 16),
          _buildMealCard(
            meal: dayMenu.snacks,
            icon: Icons.cookie,
            color: AppColors.accentPurple,
            isDark: isDark,
          ),
          const SizedBox(height: 16),
          _buildMealCard(
            meal: dayMenu.dinner,
            icon: Icons.dinner_dining,
            color: AppColors.accentPrimary,
            isDark: isDark,
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildMealCard({
    required MessMenuItem meal,
    required IconData icon,
    required Color color,
    required bool isDark,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // Meal Header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    icon,
                    color: color,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 16),
                Text(
                  meal.meal,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
          // Meal Items
          Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: meal.items.map((item) {
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.grey[800] : Colors.grey[100],
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.check_circle,
                        size: 14,
                        color: color,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        item,
                        style: TextStyle(
                          color: isDark
                              ? Colors.grey[300]
                              : AppColors.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}
