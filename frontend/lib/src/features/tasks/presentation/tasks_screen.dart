import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/api/api_client.dart';
import '../../../shared/app_scaffold.dart';
import '../../../shared/async_page.dart';
import '../../../shared/notification_helper.dart';

final tasksProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final response = await ref.watch(apiClientProvider).dio.get('/tasks');
  return List<Map<String, dynamic>>.from(response.data);
});

class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key});

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen> {
  String _statusFilter = 'all'; // all, pending, done
  String _sortBy = 'deadline'; // deadline, priority

  @override
  Widget build(BuildContext context) {
    final tasksAsync = ref.watch(tasksProvider);

    return AppScaffold(
      title: 'To-Do List',
      actions: [
        IconButton(
          onPressed: () => _createTaskDialog(context),
          icon: const Icon(Icons.add_task_rounded),
          tooltip: 'Add Task',
        ),
      ],
      child: Column(
        children: [
          // Filter & Sort Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _statusFilter,
                    decoration: const InputDecoration(
                      labelText: 'Status',
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'all', child: Text('All Tasks')),
                      DropdownMenuItem(value: 'pending', child: Text('Pending')),
                      DropdownMenuItem(value: 'done', child: Text('Completed')),
                    ],
                    onChanged: (val) {
                      if (val != null) setState(() => _statusFilter = val);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _sortBy,
                    decoration: const InputDecoration(
                      labelText: 'Sort By',
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'deadline', child: Text('Deadline')),
                      DropdownMenuItem(value: 'priority', child: Text('Priority')),
                    ],
                    onChanged: (val) {
                      if (val != null) setState(() => _sortBy = val);
                    },
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          // List
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => ref.refresh(tasksProvider.future),
              child: AsyncPage(
                value: tasksAsync,
                builder: (tasks) {
                  // Apply Filters
                  var filtered = tasks.where((t) {
                    if (_statusFilter == 'pending') return t['status'] == 'pending';
                    if (_statusFilter == 'done') return t['status'] == 'done';
                    return true;
                  }).toList();

                  // Apply Sorting
                  filtered.sort((a, b) {
                    if (_sortBy == 'deadline') {
                      final da = a['deadline'] != null ? DateTime.parse(a['deadline']) : null;
                      final db = b['deadline'] != null ? DateTime.parse(b['deadline']) : null;
                      if (da == null && db == null) return 0;
                      if (da == null) return 1;
                      if (db == null) return -1;
                      return da.compareTo(db);
                    } else {
                      // priority sorting: high -> medium -> low
                      final pMap = {'high': 3, 'medium': 2, 'low': 1};
                      final pa = pMap[a['priority'].toString().toLowerCase()] ?? 0;
                      final pb = pMap[b['priority'].toString().toLowerCase()] ?? 0;
                      return pb.compareTo(pa); // descending
                    }
                  });

                  if (filtered.isEmpty) {
                    return const Center(child: Text('No tasks matching filters.'));
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final task = filtered[index];
                      final isDone = task['status'] == 'done';
                      final priority = task['priority'].toString().toLowerCase();
                      final hasDeadline = task['deadline'] != null;
                      
                      Color priorityColor = Colors.grey;
                      if (priority == 'high') priorityColor = Colors.red;
                      if (priority == 'medium') priorityColor = Colors.orange;
                      if (priority == 'low') priorityColor = Colors.green;

                      return Dismissible(
                        key: ValueKey(task['id']),
                        background: Container(
                          color: Colors.green,
                          alignment: Alignment.centerLeft,
                          padding: const EdgeInsets.only(left: 20),
                          child: const Icon(Icons.check, color: Colors.white),
                        ),
                        secondaryBackground: Container(
                          color: Colors.red,
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          child: const Icon(Icons.delete, color: Colors.white),
                        ),
                        onDismissed: (direction) async {
                          if (direction == DismissDirection.startToEnd) {
                            await _toggleComplete(task);
                          } else {
                            await _deleteTask(task);
                          }
                        },
                        child: Card(
                          child: CheckboxListTile(
                            value: isDone,
                            onChanged: (_) => _toggleComplete(task),
                            title: Text(
                              task['title'],
                              style: TextStyle(
                                decoration: isDone ? TextDecoration.lineThrough : null,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (task['note'] != null && task['note'].toString().isNotEmpty) ...[
                                  Text(task['note'], maxLines: 2, overflow: TextOverflow.ellipsis),
                                  const SizedBox(height: 4),
                                ],
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: priorityColor.withOpacity(0.2),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        priority.toUpperCase(),
                                        style: TextStyle(color: priorityColor, fontSize: 10, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                    if (hasDeadline) ...[
                                      const SizedBox(width: 8),
                                      const Icon(Icons.access_time, size: 12, color: Colors.grey),
                                      const SizedBox(width: 2),
                                      Text(
                                        DateFormat.yMMMd().add_jm().format(DateTime.parse(task['deadline']).toLocal()),
                                        style: const TextStyle(fontSize: 11, color: Colors.grey),
                                      ),
                                    ]
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleComplete(Map<String, dynamic> task) async {
    final newStatus = task['status'] == 'done' ? 'pending' : 'done';
    await ref.read(apiClientProvider).dio.patch(
      '/tasks/${task['id']}',
      data: {'status': newStatus},
    );
    if (newStatus == 'done') {
      await NotificationHelper.instance.cancelReminder(task['id']);
    } else {
      // Re-schedule reminder if pending and has offset
      if (task['deadline'] != null && task['reminder_offset'] != null) {
        final dl = DateTime.parse(task['deadline']);
        final offset = task['reminder_offset'] as int;
        final scheduleTime = dl.subtract(Duration(minutes: offset));
        await NotificationHelper.instance.scheduleTaskReminder(
          id: task['id'],
          title: 'CuddleBook Reminder',
          body: 'Do not forget: ${task['title']}',
          scheduledTime: scheduleTime,
        );
      }
    }
    ref.invalidate(tasksProvider);
  }

  Future<void> _deleteTask(Map<String, dynamic> task) async {
    await ref.read(apiClientProvider).dio.delete('/tasks/${task['id']}');
    await NotificationHelper.instance.cancelReminder(task['id']);
    ref.invalidate(tasksProvider);
  }

  Future<void> _createTaskDialog(BuildContext context) async {
    final titleController = TextEditingController();
    final noteController = TextEditingController();
    String priority = 'medium';
    DateTime? deadlineDate;
    TimeOfDay? deadlineTime;
    int? reminderOffset; // in minutes
    final formKey = GlobalKey<FormState>();

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          Future<void> pickDate() async {
            final now = DateTime.now();
            final date = await showDatePicker(
              context: context,
              initialDate: deadlineDate ?? now,
              firstDate: now,
              lastDate: now.add(const Duration(days: 365)),
            );
            if (date != null) {
              setDialogState(() => deadlineDate = date);
            }
          }

          Future<void> pickTime() async {
            final time = await showTimePicker(
              context: context,
              initialTime: deadlineTime ?? TimeOfDay.now(),
            );
            if (time != null) {
              setDialogState(() => deadlineTime = time);
            }
          }

          return AlertDialog(
            title: const Text('Add To-Do Item'),
            content: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: titleController,
                      decoration: const InputDecoration(labelText: 'Task Title *', border: OutlineInputBorder()),
                      validator: (val) => val == null || val.trim().isEmpty ? 'Title is required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: noteController,
                      decoration: const InputDecoration(labelText: 'Optional Notes', border: OutlineInputBorder()),
                      maxLines: 2,
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: priority,
                      decoration: const InputDecoration(labelText: 'Priority', border: OutlineInputBorder()),
                      items: const [
                        DropdownMenuItem(value: 'low', child: Text('Low')),
                        DropdownMenuItem(value: 'medium', child: Text('Medium')),
                        DropdownMenuItem(value: 'high', child: Text('High')),
                      ],
                      onChanged: (val) {
                        if (val != null) setDialogState(() => priority = val);
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: pickDate,
                            icon: const Icon(Icons.calendar_today, size: 16),
                            label: Text(deadlineDate == null ? 'Set Date' : DateFormat.yMMMd().format(deadlineDate!)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: deadlineDate == null ? null : pickTime,
                            icon: const Icon(Icons.access_time, size: 16),
                            label: Text(deadlineTime == null ? 'Set Time' : deadlineTime!.format(context)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int?>(
                      value: reminderOffset,
                      decoration: const InputDecoration(labelText: 'Reminder Alert', border: OutlineInputBorder()),
                      items: const [
                        DropdownMenuItem(value: null, child: Text('No Alert')),
                        DropdownMenuItem(value: 60, child: Text('1 hour before')),
                        DropdownMenuItem(value: 1440, child: Text('1 day before')),
                      ],
                      onChanged: (val) {
                        setDialogState(() => reminderOffset = val);
                      },
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
              FilledButton(
                onPressed: () {
                  if (formKey.currentState!.validate()) {
                    Navigator.pop(context, true);
                  }
                },
                child: const Text('Add'),
              ),
            ],
          );
        },
      ),
    );

    if (result == true) {
      DateTime? finalDeadline;
      if (deadlineDate != null && deadlineTime != null) {
        finalDeadline = DateTime(
          deadlineDate!.year,
          deadlineDate!.month,
          deadlineDate!.day,
          deadlineTime!.hour,
          deadlineTime!.minute,
        );
      }

      final response = await ref.read(apiClientProvider).dio.post('/tasks', data: {
        'title': titleController.text.trim(),
        'note': noteController.text.trim().isEmpty ? null : noteController.text.trim(),
        'priority': priority,
        'deadline': finalDeadline?.toUtc().toIso8601String(),
        'reminder_offset': reminderOffset,
      });

      // Schedule local notification on device
      if (finalDeadline != null && reminderOffset != null) {
        final scheduleTime = finalDeadline.subtract(Duration(minutes: reminderOffset!));
        await NotificationHelper.instance.scheduleTaskReminder(
          id: response.data['id'] as int,
          title: 'CuddleBook Reminder',
          body: 'Do not forget: ${titleController.text.trim()}',
          scheduledTime: scheduleTime,
        );
      }

      ref.invalidate(tasksProvider);
    }
  }
}
