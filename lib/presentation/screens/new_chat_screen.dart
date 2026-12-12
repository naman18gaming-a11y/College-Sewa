import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:gap/gap.dart';

import '../../app/theme.dart';
import '../../core/constants/app_routes.dart';
import '../controllers/chat_controller.dart';

/// NewChatScreen — search students to start a new DM, or create a group.
class NewChatScreen extends StatefulWidget {
  const NewChatScreen({super.key});

  @override
  State<NewChatScreen> createState() => _NewChatScreenState();
}

class _NewChatScreenState extends State<NewChatScreen> {
  late ChatController controller;
  final searchController = TextEditingController();
  final RxList<Map<String, dynamic>> results = <Map<String, dynamic>>[].obs;
  final RxBool isSearching = false.obs;
  final RxList<Map<String, dynamic>> recentContacts = <RxMap<String, dynamic>>[].cast<RxMap<String, dynamic>>().obs;

  @override
  void initState() {
    super.initState();
    if (Get.isRegistered<ChatController>()) {
      controller = Get.find<ChatController>();
    } else {
      controller = Get.put(ChatController());
    }
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    void doSearch(String q) async {
      if (q.trim().isEmpty) {
        results.clear();
        return;
      }
      isSearching.value = true;
      try {
        final r = await controller.searchUsers(q);
        results.assignAll(r);
      } finally {
        isSearching.value = false;
      }
    }

    return Scaffold(
      backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surface,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('New Chat'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Get.back(),
        ),
      ),
      body: Column(
        children: [
          // Search bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
            child: TextField(
              controller: searchController,
              decoration: InputDecoration(
                hintText: 'Search students...',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: isDark ? AppColors.surfaceAltDark : AppColors.surfaceAlt,
                contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadii.full),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadii.full),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadii.full),
                  borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
                ),
              ),
              onChanged: doSearch,
            ),
          ),

          // Create group button
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
            child: Material(
              color: isDark ? AppColors.cardDark : AppColors.card,
              borderRadius: BorderRadius.circular(AppRadii.md),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadii.md),
                onTap: () => _showCreateGroupSheet(context, isDark),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          gradient: AppGradients.hero,
                          borderRadius: BorderRadius.circular(AppRadii.sm),
                        ),
                        child: const Icon(Icons.group_add_rounded, color: Colors.white, size: 22),
                      ),
                      const Gap(AppSpacing.md),
                      const Expanded(
                        child: Text(
                          'Create new group',
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Recent contacts / Search results
          Expanded(
            child: Obx(() {
              if (isSearching.value) {
                return const Center(child: CircularProgressIndicator(color: AppColors.primary));
              }
              final list = results.isNotEmpty ? results.toList() : recentContacts.toList();
              if (list.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.search_rounded,
                        size: 48,
                        color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondary,
                      ),
                      const Gap(AppSpacing.sm),
                      Text(
                        searchController.text.isEmpty
                            ? 'Search students to start a new conversation'
                            : 'No students found',
                        style: TextStyle(
                          color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                itemCount: list.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final u = list[index];
                  final name = (u['name'] ?? 'Unknown') as String;
                  final roll = (u['roll_number'] ?? '') as String;
                  return ListTile(
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        gradient: AppGradients.accent,
                        borderRadius: BorderRadius.circular(AppRadii.full),
                      ),
                      child: Center(
                        child: Text(
                          name.isNotEmpty ? name[0].toUpperCase() : '?',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(roll, style: const TextStyle(fontSize: 11)),
                    onTap: () async {
                      // Create or find a DM channel and navigate
                      try {
                        final newChannel = await controller.createChannel(
                          'DM: $name',
                          'Direct message with $name',
                          'general',
                        );
                        if (newChannel != null) {
                          await controller.openChannel(newChannel);
                          Get.offNamed(AppRoutes.chatConversation);
                        }
                      } catch (e) {
                        Get.snackbar('Error', 'Could not start chat: $e');
                      }
                    },
                  );
                },
              );
            }),
          ),
        ],
      ),
    );
  }

  void _showCreateGroupSheet(BuildContext context, bool isDark) {
    final nameController = TextEditingController();
    final descController = TextEditingController();
    String selectedType = 'general';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.cardDark : AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.xl)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
            left: AppSpacing.lg,
            right: AppSpacing.lg,
            top: AppSpacing.lg,
          ),
          child: StatefulBuilder(
            builder: (ctx, setSheetState) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Create New Group',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimary,
                    ),
                  ),
                  const Gap(AppSpacing.lg),
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      hintText: 'Group name',
                      filled: true,
                    ),
                  ),
                  const Gap(AppSpacing.md),
                  TextField(
                    controller: descController,
                    decoration: const InputDecoration(
                      hintText: 'Description (optional)',
                      filled: true,
                    ),
                    maxLines: 2,
                  ),
                  const Gap(AppSpacing.md),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final t in ['class', 'project', 'interest', 'general'])
                        ChoiceChip(
                          label: Text(t),
                          selected: selectedType == t,
                          onSelected: (_) => setSheetState(() => selectedType = t),
                        ),
                    ],
                  ),
                  const Gap(AppSpacing.lg),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () async {
                        if (nameController.text.trim().isEmpty) return;
                        final newCh = await controller.createChannel(
                          nameController.text.trim(),
                          descController.text.trim(),
                          selectedType,
                        );
                        if (newCh != null) {
                          Get.back();
                          await controller.openChannel(newCh);
                          Get.offNamed(AppRoutes.chatConversation);
                        }
                      },
                      child: const Text('Create Group'),
                    ),
                  ),
                  const Gap(AppSpacing.lg),
                ],
              );
            },
          ),
        );
      },
    );
  }
}
