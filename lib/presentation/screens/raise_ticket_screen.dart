import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../core/utils/haptic.dart';
import '../../data/services/sewa_service.dart';
import '../../presentation/controllers/auth_controller.dart';

/// Step-by-step Raise a Sewa form.
class RaiseTicketScreen extends StatefulWidget {
  const RaiseTicketScreen({super.key});

  @override
  State<RaiseTicketScreen> createState() => _RaiseTicketScreenState();
}

class _RaiseTicketScreenState extends State<RaiseTicketScreen> {
  int _step = 1;
  SewaCategory? _category;
  String? _issueType;
  String _subject = '';
  String _description = '';
  String _priority = 'normal';
  bool _isSubmitting = false;
  final _subjectController = TextEditingController();
  final _descController = TextEditingController();
  late AuthController _auth;

  @override
  void initState() {
    super.initState();
    _auth = Get.isRegistered<AuthController>() ? Get.find<AuthController>() : Get.put(AuthController());
  }

  @override
  void dispose() {
    _subjectController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    HapticUtil.medium();
    setState(() => _isSubmitting = true);

    try {
      final ticket = await SewaService.instance.createTicket(
        studentId: _auth.currentUser.value?.id ?? 'demo-student',
        studentName: _auth.currentUser.value?.name ?? 'Student',
        category: _category!.id,
        issueType: _issueType!,
        subject: _subject,
        description: _description,
        priority: _priority,
      );

      setState(() => _isSubmitting = false);
      _showSuccessDialog(ticket.ticketNumber, ticket.issueType, ticket.category, ticket.createdAt);
    } catch (e) {
      setState(() => _isSubmitting = false);
      Get.snackbar('Error', 'Failed to submit ticket', snackPosition: SnackPosition.BOTTOM, backgroundColor: AppColors.danger, colorText: Colors.white);
    }
  }

  void _showSuccessDialog(String id, String issue, String category, DateTime date) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 80, height: 80,
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.check_circle_rounded, color: AppColors.success, size: 56),
              ),
              const SizedBox(height: 16),
              const Text('Sewa Raised Successfully!',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800), textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Text('Your request has been received. Support will respond soon.',
                style: TextStyle(fontSize: 13, color: Colors.black54), textAlign: TextAlign.center),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.accentPrimary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    _detailRow('Ticket ID', id),
                    const SizedBox(height: 8),
                    _detailRow('Category', category.toUpperCase()),
                    const SizedBox(height: 8),
                    _detailRow('Issue', issue),
                    const SizedBox(height: 8),
                    _detailRow('Date', '${date.day}/${date.month}/${date.year}'),
                    const SizedBox(height: 8),
                    _detailRow('Status', '🟡 Open'),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    Get.back(result: true);
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.accentPrimary, padding: const EdgeInsets.symmetric(vertical: 12)),
                  child: const Text('Done', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.black54)),
        Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
      ],
    );
  }

  void _next() {
    HapticUtil.light();
    if (_step == 1 && _category == null) return;
    if (_step == 2 && _issueType == null) return;
    if (_step == 3 && (_subject.trim().isEmpty || _description.trim().isEmpty)) {
      Get.snackbar('Missing info', 'Please fill subject and description', snackPosition: SnackPosition.BOTTOM);
      return;
    }
    setState(() => _step++);
  }

  void _back() {
    HapticUtil.light();
    if (_step > 1) setState(() => _step--);
    else Get.back();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final bgColor = isDark ? AppColors.surfaceDark : AppColors.surface;
    final cardColor = isDark ? AppColors.cardDark : Colors.white;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor, elevation: 0,
        title: const Text('Raise a Sewa', style: TextStyle(fontWeight: FontWeight.w700)),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: _back),
      ),
      body: Column(
        children: [
          _StepIndicator(current: _step, total: 4),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: _buildStep(isDark, cardColor),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _isSubmitting ? null : (_step == 4 ? _submit : _next),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accentPrimary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: _isSubmitting
                  ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text(_step == 4 ? 'Submit Sewa' : 'Continue',
                      style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep(bool isDark, Color cardColor) {
    switch (_step) {
      case 1: return _step1();
      case 2: return _step2();
      case 3: return _step3(isDark);
      case 4: return _step4(isDark);
      default: return const SizedBox.shrink();
    }
  }

  Widget _step1() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Step 1', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.black45)),
        const SizedBox(height: 4),
        const Text('Select Category', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text('Choose the area where you need help',
          style: TextStyle(fontSize: 13, color: Colors.black.withValues(alpha: 0.6))),
        const SizedBox(height: 20),
        ...SewaCategories.all.map((c) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Material(
            color: _category?.id == c.id ? c.color.withValues(alpha: 0.12) : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              onTap: () { HapticUtil.selection(); setState(() { _category = c; _issueType = null; }); },
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  border: Border.all(
                    color: _category?.id == c.id ? c.color : Colors.grey.withValues(alpha: 0.2),
                    width: _category?.id == c.id ? 2 : 1,
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 48, height: 48,
                      decoration: BoxDecoration(color: c.color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                      child: Icon(c.icon, color: c.color, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text(c.label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
                    if (_category?.id == c.id) Icon(Icons.check_circle, color: c.color),
                  ],
                ),
              ),
            ),
          ),
        )),
      ],
    );
  }

  Widget _step2() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Step 2', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.black45)),
        const SizedBox(height: 4),
        const Text('Select Issue Type', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text('From ${_category?.label ?? ''}',
          style: TextStyle(fontSize: 13, color: Colors.black.withValues(alpha: 0.6))),
        const SizedBox(height: 20),
        Wrap(
          spacing: 8, runSpacing: 8,
          children: (_category?.issueTypes ?? []).map((t) {
            final selected = _issueType == t;
            return ChoiceChip(
              label: Text(t),
              selected: selected,
              onSelected: (_) { HapticUtil.selection(); setState(() => _issueType = t); },
              selectedColor: _category?.color,
              backgroundColor: Colors.grey.withValues(alpha: 0.1),
              labelStyle: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w600,
                color: selected ? Colors.white : Colors.black87,
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _step3(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Step 3', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.black45)),
        const SizedBox(height: 4),
        const Text('Describe the Problem', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 20),
        TextField(
          controller: _subjectController,
          decoration: const InputDecoration(
            labelText: 'Subject / Title',
            hintText: 'e.g. Admit Card not showing for DBMS',
            border: OutlineInputBorder(),
          ),
          onChanged: (v) => _subject = v,
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _descController,
          maxLines: 5,
          decoration: const InputDecoration(
            labelText: 'Description',
            hintText: 'Provide as much detail as possible...',
            border: OutlineInputBorder(),
          ),
          onChanged: (v) => _description = v,
        ),
        const SizedBox(height: 20),
        const Text('Priority', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: ['low', 'normal', 'high', 'urgent'].map((p) {
            final selected = _priority == p;
            return ChoiceChip(
              label: Text(p[0].toUpperCase() + p.substring(1)),
              selected: selected,
              onSelected: (_) => setState(() => _priority = p),
              selectedColor: AppColors.accentPrimary,
              labelStyle: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w600,
                color: selected ? Colors.white : Colors.black87,
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.accentPrimary.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.accentPrimary.withValues(alpha: 0.2)),
          ),
          child: Row(
            children: [
              Icon(Icons.attach_file_rounded, color: AppColors.accentPrimary, size: 20),
              const SizedBox(width: 8),
              const Expanded(child: Text('Attachments (optional)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
              TextButton(
                onPressed: () => Get.snackbar('Coming soon', 'File upload will be available in the next update',
                  snackPosition: SnackPosition.BOTTOM, backgroundColor: AppColors.accentPrimary, colorText: Colors.white),
                child: const Text('Attach')),
            ],
          ),
        ),
      ],
    );
  }

  Widget _step4(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Step 4', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.black45)),
        const SizedBox(height: 4),
        const Text('Review & Submit', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 20),
        _reviewItem('Category', _category?.label ?? '-', Icons.category_rounded, _category?.color),
        _reviewItem('Issue Type', _issueType ?? '-', Icons.label_rounded, _category?.color),
        _reviewItem('Subject', _subject, Icons.subject_rounded, _category?.color),
        _reviewItem('Description', _description, Icons.description_rounded, _category?.color, maxLines: 4),
        _reviewItem('Priority', _priority.toUpperCase(), Icons.flag_rounded, AppColors.accentPrimary),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.success.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
          ),
          child: const Row(
            children: [
              Icon(Icons.info_outline, color: AppColors.success, size: 20),
              SizedBox(width: 8),
              Expanded(child: Text('A support team member will respond within 24-48 hours.', style: TextStyle(fontSize: 12))),
            ],
          ),
        ),
      ],
    );
  }

  Widget _reviewItem(String label, String value, IconData icon, Color? color, {int maxLines = 2}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: (color ?? AppColors.accentPrimary).withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
            child: Icon(icon, color: color ?? AppColors.accentPrimary, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 11, color: Colors.black54, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(value.isEmpty ? '-' : value, style: const TextStyle(fontSize: 14), maxLines: maxLines, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StepIndicator extends StatelessWidget {
  final int current;
  final int total;
  const _StepIndicator({required this.current, required this.total});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: List.generate(total * 2 - 1, (i) {
          if (i.isOdd) {
            return Expanded(
              child: Container(
                height: 2,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                color: i ~/ 2 < current - 1 ? AppColors.accentPrimary : Colors.grey.withValues(alpha: 0.2),
              ),
            );
          }
          final stepNum = i ~/ 2 + 1;
          final isCurrent = stepNum == current;
          final isDone = stepNum < current;
          return Container(
            width: 28, height: 28,
            decoration: BoxDecoration(
              color: isCurrent || isDone ? AppColors.accentPrimary : Colors.grey.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: isDone
              ? const Icon(Icons.check, color: Colors.white, size: 16)
              : Text('$stepNum', style: TextStyle(color: isCurrent ? Colors.white : Colors.black54, fontSize: 12, fontWeight: FontWeight.w700)),
          );
        }),
      ),
    );
  }
}
