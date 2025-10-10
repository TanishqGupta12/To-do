import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:todo_app/models.dart';
import 'package:todo_app/screens/task_form_screen.dart';
import 'package:todo_app/widgets/task_tile.dart';
import 'package:todo_app/services/notification_service.dart';
import 'package:intl/intl.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  bool _isDarkMode = false;
  List<Task> _filteredTasks = [];
  Set<Priority> _selectedPriorities = {};
  Set<Status> _selectedStatuses = {};
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;
  late Timer _timer;
  String _currentTime = '';
  String _currentDate = '';
  String _currentDay = '';

  @override
  void initState() {
    super.initState();
    _updateFilteredTasks();
    _updateDateTime();
    // Update time every second
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      _updateDateTime();
    });
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeInOut,
    ));
    _fadeController.forward();
  }

  void _updateDateTime() {
    final now = DateTime.now();
    setState(() {
      _currentTime = DateFormat('hh:mm:ss a').format(now);
      _currentDate = DateFormat('MMM dd, yyyy').format(now);
      _currentDay = DateFormat('EEEE').format(now);
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    _fadeController.dispose();
    super.dispose();
  }

  void _updateFilteredTasks() {
    try {
      final tasksBox = Hive.box<Task>('tasks');
      final allTasks = tasksBox.values.toList();
    
      if (_selectedPriorities.isEmpty && _selectedStatuses.isEmpty) {
        _filteredTasks = allTasks;
      } else {
        _filteredTasks = allTasks.where((task) {
          bool priorityMatch = _selectedPriorities.isEmpty || _selectedPriorities.contains(task.priority);
          bool statusMatch = _selectedStatuses.isEmpty || _selectedStatuses.contains(task.status);
          return priorityMatch && statusMatch;
        }).toList();
      }
    } catch (e) {
      // Hive box not initialized yet, use empty list
      _filteredTasks = [];
    }
  }

  void _showDeleteConfirmation(BuildContext context, int index, Box<Task> box) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Delete Task'),
          content: const Text('Are you sure you want to delete this task? This action cannot be undone.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final task = box.getAt(index);
                if (task != null) {
                  // Cancel notifications for the deleted task
                  NotificationService().cancelTaskNotifications(task);
                }
                box.deleteAt(index);
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Task deleted successfully'),
                    backgroundColor: Colors.red,
                    duration: Duration(seconds: 2),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final tasksBox = Hive.box<Task>('tasks');
    final allTasks = tasksBox.values.toList();
    final tasks = _filteredTasks;

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: _isDarkMode ? const Color(0xFF0A0E1A) : Colors.grey[50],
      appBar: AppBar(
        title: Text(
          "Todo App",
          style: TextStyle(
            color: _isDarkMode ? Colors.white : Colors.black87,
            fontWeight: FontWeight.w600,
            fontSize: 20,
          ),
        ),
        backgroundColor: _isDarkMode ? const Color(0xFF1A1F2E) : Colors.transparent,
        elevation: _isDarkMode ? 8 : 0,
        shadowColor: _isDarkMode ? Colors.black.withOpacity(0.3) : Colors.transparent,
        actions: [
          // Dark Theme Toggle
          Container(
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(
              color: _isDarkMode 
                  ? Colors.white.withOpacity(0.1)
                  : Colors.black.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _isDarkMode 
                    ? Colors.white.withOpacity(0.2)
                    : Colors.black.withOpacity(0.2),
                width: 1,
              ),
            ),
            child: IconButton(
              icon: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: Icon(
                  _isDarkMode ? Icons.light_mode : Icons.dark_mode,
                  key: ValueKey(_isDarkMode),
                  color: _isDarkMode ? Colors.amber[300] : Colors.indigo[700],
                ),
              ),
              onPressed: () {
                setState(() {
                  _isDarkMode = !_isDarkMode;
                });
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Row(
                      children: [
                        Icon(
                          _isDarkMode ? Icons.dark_mode : Icons.light_mode,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 8),
                        Text(_isDarkMode ? 'Dark Mode Enabled' : 'Light Mode Enabled'),
                      ],
                    ),
                    backgroundColor: _isDarkMode ? const Color(0xFF1A1F2E) : Colors.blue[600],
                    behavior: SnackBarBehavior.floating,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    duration: const Duration(seconds: 2),
                  ),
                );
              },
            ),
          ),
          // Advanced Filter
          Container(
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(
              color: _isDarkMode 
                  ? Colors.white.withOpacity(0.1)
                  : Colors.black.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _isDarkMode 
                    ? Colors.white.withOpacity(0.2)
                    : Colors.black.withOpacity(0.2),
                width: 1,
              ),
            ),
            child: IconButton(
              icon: Icon(
                Icons.filter_list,
                color: _isDarkMode ? Colors.white : Colors.black87,
              ),
              onPressed: () {
                _showAdvancedFilterDialog();
              },
            ),
          ),
          // Productivity Stats
          Container(
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(
              color: _isDarkMode 
                  ? Colors.white.withOpacity(0.1)
                  : Colors.black.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _isDarkMode 
                    ? Colors.white.withOpacity(0.2)
                    : Colors.black.withOpacity(0.2),
                width: 1,
              ),
            ),
            child: IconButton(
              icon: Icon(
                Icons.analytics,
                color: _isDarkMode ? Colors.white : Colors.black87,
              ),
              onPressed: () {
                _showProductivityAnalytics();
              },
            ),
          ),
          Container(
            margin: const EdgeInsets.only(right: 16),
            decoration: BoxDecoration(
              color: _isDarkMode 
                  ? Colors.white.withOpacity(0.1)
                  : Colors.black.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _isDarkMode 
                    ? Colors.white.withOpacity(0.2)
                    : Colors.black.withOpacity(0.2),
                width: 1,
              ),
            ),
            child: IconButton(
              icon: Icon(
                Icons.info_outline,
                color: _isDarkMode ? Colors.white : Colors.black87,
              ),
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (context) => AlertDialog(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    title: const Text('About'),
                    content: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Advanced Todo App\n',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          const Text(
                            '📱 Basic Features:',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const Text('🗑️ DELETE: Swipe left on any task to reveal delete button\n✏️ EDIT: Swipe left on any task to reveal edit button\n➕ ADD: Tap the "Add Task" button to create new tasks\n\n💡 Tip: Complete subtasks to automatically update task status!\n'),
                          const Text(
                            '📄 Document Import:',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const Text('📁 Upload .txt files to import workout plans or task lists\n\n'),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.blue[50],
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.blue[200]!),
                            ),
                            child: const Text(
                              'Required Format:\n'
                              'Task:Day 1 – Push Strength + Core\n'
                              'sub-task:Warm-up: 5 min treadmill\n'
                              'sub-task:Bench Press – 4×8–10\n\n'
                              'Rules:\n'
                              '• Main tasks start with "Task:"\n'
                              '• Subtasks start with "sub-task:"\n'
                              '• Save as .txt file before importing',
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 12,
                                color: Colors.blue,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('OK'),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: _isDarkMode 
              ? const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF0F172A),
                    Color(0xFF1E293B),
                    Color(0xFF334155),
                  ],
                )
              : const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF6366F1),
              Color(0xFF8B5CF6),
              Color(0xFFA855F7),
            ],
          ),
        ),
        child: SafeArea(
          child: ValueListenableBuilder(
            valueListenable: tasksBox.listenable(),
            builder: (context, Box<Task> box, _) {
              // Update filtered tasks when the box changes
              _updateFilteredTasks();
              final tasks = _filteredTasks;

              if (tasks.isEmpty) {
                // Check if it's truly empty or just filtered results
                final allTasks = box.values.toList();
                final isFiltered = _selectedPriorities.isNotEmpty || _selectedStatuses.isNotEmpty;
                
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Icon(
                            isFiltered ? Icons.search_off : Icons.task_alt,
                            size: 80,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          isFiltered ? "No tasks found" : "No tasks yet",
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          isFiltered 
                            ? "No tasks match your current filters.\nTry adjusting your filter criteria."
                            : "Tap the + button to create your first task",
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.white.withOpacity(0.8),
                          ),
                          textAlign: TextAlign.center,
                        ),
                        if (isFiltered) ...[
                          const SizedBox(height: 24),
                          ElevatedButton.icon(
                            onPressed: () {
                              setState(() {
                                _selectedPriorities.clear();
                                _selectedStatuses.clear();
                                _updateFilteredTasks();
                              });
                            },
                            icon: const Icon(Icons.clear_all),
                            label: const Text('Clear Filters'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white.withOpacity(0.2),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 32),
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: Colors.white.withOpacity(0.2),
                            ),
                          ),
                          child: Column(
                            children: [
                              const Text(
                                "💡 How to use:",
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                "• Swipe left on tasks to edit/delete",
                                style: TextStyle(color: Colors.white),
                              ),
                              const Text(
                                "• Complete subtasks to auto-update status",
                                style: TextStyle(color: Colors.white),
                              ),
                              const Text(
                                "• Tap info button (ℹ️) for more help",
                                style: TextStyle(color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }

              return Column(
                children: [
                  // Current Date/Time Display
                  Container(
                    margin: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.white.withOpacity(0.25),
                          Colors.white.withOpacity(0.15),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.4),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        // Clock Icon
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.3),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.access_time,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 16),
                        // Date/Time Info
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _currentDay,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _currentDate,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.white.withOpacity(0.9),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Current Time
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.3),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            _currentTime,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              letterSpacing: 1,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Header section
                  Container(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "Your Tasks",
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          "${tasks.length} task${tasks.length != 1 ? 's' : ''}",
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.white.withOpacity(0.8),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Advanced Features Dashboard
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.white.withOpacity(0.2),
                          Colors.white.withOpacity(0.1),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.3),
                        width: 1,
                      ),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _buildQuickStat('Pending', '${tasks.where((t) => t.status == Status.pending).length}', Icons.pending, Colors.grey),
                            _buildQuickStat('Completed', '${tasks.where((t) => t.status == Status.done).length}', Icons.check_circle, Colors.green),
                            _buildQuickStat('In Progress', '${tasks.where((t) => t.status == Status.inProgress).length}', Icons.schedule, Colors.orange),
                          ],
                        ),
                      ],
                    ),
                  ),
                  // Tasks list
                  Expanded(
                    child: Container(
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(24),
                          topRight: Radius.circular(24),
                        ),
                      ),
                      child: AnimatedBuilder(
                        animation: _fadeAnimation,
                        builder: (context, child) {
                          return FadeTransition(
                            opacity: _fadeAnimation,
                      child: ListView.builder(
                        padding: const EdgeInsets.all(20),
                        itemCount: tasks.length,
                              cacheExtent: 200, // Optimize for better performance
                        itemBuilder: (context, index) {
                          final task = tasks[index];

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: Slidable(
                              key: ValueKey(task.hashCode), // Use task hash for better performance
                              endActionPane: ActionPane(
                                motion: const BehindMotion(),
                                children: [
                                  SlidableAction(
                                    onPressed: (_) {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => TaskFormScreen(
                                            task: task,
                                            index: index,
                                            isDarkMode: _isDarkMode,
                                            onSave: (updatedTask) {
                                              box.putAt(index, updatedTask);
                                              // Schedule notifications for the updated task
                                              NotificationService().scheduleTaskNotification(updatedTask);
                                              // Debug: Show scheduled notifications
                                              NotificationService().showScheduledNotifications();
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                SnackBar(
                                                  content: Text('Task "${updatedTask.title}" updated successfully'),
                                                  backgroundColor: Colors.green,
                                                  duration: const Duration(seconds: 2),
                                                  behavior: SnackBarBehavior.floating,
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius: BorderRadius.circular(12),
                                                  ),
                                                ),
                                              );
                                            },
                                          ),
                                        ),
                                      );
                                    },
                                    backgroundColor: const Color(0xFF3B82F6),
                                    foregroundColor: Colors.white,
                                    icon: Icons.edit,
                                    label: 'Edit',
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  SlidableAction(
                                    onPressed: (_) => _showDeleteConfirmation(context, index, box),
                                    backgroundColor: const Color(0xFFEF4444),
                                    foregroundColor: Colors.white,
                                    icon: Icons.delete,
                                    label: 'Delete',
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ],
                              ),
                              child: TaskTile(
                                key: ValueKey(task.hashCode), // Add key for better performance
                                task: task,
                                isDarkMode: _isDarkMode,
                                onTaskUpdated: (updatedTask) {
                                  // Update the task in the Hive box
                                  box.putAt(index, updatedTask);
                                },
                              ),
                            ),
                          );
                        },
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
      floatingActionButton: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: _isDarkMode 
                  ? Colors.black.withOpacity(0.4)
                  : Colors.black.withOpacity(0.2),
              blurRadius: _isDarkMode ? 12 : 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: FloatingActionButton.extended(
          backgroundColor: _isDarkMode 
              ? const Color(0xFF3B82F6)
              : Colors.white,
          foregroundColor: _isDarkMode 
              ? Colors.white
              : const Color(0xFF3B82F6),
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => TaskFormScreen(
                  isDarkMode: _isDarkMode,
                  onSave: (newTask) {
                    tasksBox.add(newTask);
                    // Schedule notifications for the new task
                    NotificationService().scheduleTaskNotification(newTask);
                    // Debug: Show scheduled notifications
                    NotificationService().showScheduledNotifications();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Task "${newTask.title}" created successfully'),
                        backgroundColor: Colors.green,
                        duration: const Duration(seconds: 2),
                        behavior: SnackBarBehavior.floating,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    );
                  },
                ),
              ),
            );
          },
        icon: const Icon(Icons.add_rounded, size: 24),
          label: const Text(
            'Add Task',
            style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 16,
            letterSpacing: 0.5,
          ),
        ),
        ),
      ),
    );
  }

  Widget _buildQuickStat(String label, String value, IconData icon, Color color) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.2),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            icon,
            color: color,
            size: 20,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
              fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withOpacity(0.8),
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  void _showAdvancedFilterDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.filter_list, color: Colors.green),
              SizedBox(width: 8),
              Text('Advanced Filtering'),
            ],
          ),
          content: StatefulBuilder(
            builder: (context, setDialogState) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Live filter preview
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.green[50],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green[200]!),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.visibility, color: Colors.green, size: 16),
                        const SizedBox(width: 8),
                        Text(
                          'Showing ${_getFilteredCount()} of ${Hive.box<Task>('tasks').length} tasks',
                          style: const TextStyle(
                            fontWeight: FontWeight.w500,
                            color: Colors.green,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('Filter by Priority:', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  FilterChip(
                    label: const Text('High'),
                    selected: _selectedPriorities.contains(Priority.high),
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          _selectedPriorities.add(Priority.high);
                        } else {
                          _selectedPriorities.remove(Priority.high);
                        }
                        _updateFilteredTasks();
                      });
                      setDialogState(() {}); // Update dialog state
                    },
                  ),
                  FilterChip(
                    label: const Text('Medium'),
                    selected: _selectedPriorities.contains(Priority.medium),
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          _selectedPriorities.add(Priority.medium);
                        } else {
                          _selectedPriorities.remove(Priority.medium);
                        }
                        _updateFilteredTasks();
                      });
                      setDialogState(() {}); // Update dialog state
                    },
                  ),
                  FilterChip(
                    label: const Text('Low'),
                    selected: _selectedPriorities.contains(Priority.low),
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          _selectedPriorities.add(Priority.low);
                        } else {
                          _selectedPriorities.remove(Priority.low);
                        }
                        _updateFilteredTasks();
                      });
                      setDialogState(() {}); // Update dialog state
                    },
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text('Filter by Status:', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  FilterChip(
                    label: const Text('To Do'),
                    selected: _selectedStatuses.contains(Status.todo),
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          _selectedStatuses.add(Status.todo);
                        } else {
                          _selectedStatuses.remove(Status.todo);
                        }
                        _updateFilteredTasks();
                      });
                      setDialogState(() {}); // Update dialog state
                    },
                  ),
                  FilterChip(
                    label: const Text('In Progress'),
                    selected: _selectedStatuses.contains(Status.inProgress),
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          _selectedStatuses.add(Status.inProgress);
                        } else {
                          _selectedStatuses.remove(Status.inProgress);
                        }
                        _updateFilteredTasks();
                      });
                      setDialogState(() {}); // Update dialog state
                    },
                  ),
                  FilterChip(
                    label: const Text('Done'),
                    selected: _selectedStatuses.contains(Status.done),
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          _selectedStatuses.add(Status.done);
                        } else {
                          _selectedStatuses.remove(Status.done);
                        }
                        _updateFilteredTasks();
                      });
                      setDialogState(() {}); // Update dialog state
                    },
                  ),
                ],
              ),
            ],
          );
            },
          ),
          actions: [
            TextButton(
              onPressed: () {
                setState(() {
                  _selectedPriorities.clear();
                  _selectedStatuses.clear();
                  _updateFilteredTasks();
                });
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('🗑️ Filters cleared!'),
                    backgroundColor: Colors.orange,
                    duration: Duration(seconds: 2),
                  ),
                );
              },
              child: const Text('Clear All'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }


  void _showProductivityAnalytics() {
    final tasksBox = Hive.box<Task>('tasks');
    final tasks = tasksBox.values.toList();
    
    final completedTasks = tasks.where((t) => t.status == Status.done).length;
    final inProgressTasks = tasks.where((t) => t.status == Status.inProgress).length;
    final todoTasks = tasks.where((t) => t.status == Status.todo).length;
    
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.analytics, color: Colors.purple),
              SizedBox(width: 8),
              Text('Productivity Analytics'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildAnalyticsCard('📊 Total Tasks', '${tasks.length}', Colors.blue),
              const SizedBox(height: 12),
              _buildAnalyticsCard('✅ Completed', '$completedTasks', Colors.green),
              const SizedBox(height: 12),
              _buildAnalyticsCard('🔄 In Progress', '$inProgressTasks', Colors.orange),
              const SizedBox(height: 12),
              _buildAnalyticsCard('📝 To Do', '$todoTasks', Colors.grey),
              const SizedBox(height: 16),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  Widget _buildAnalyticsCard(String title, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 18,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  int _getFilteredCount() {
    final tasksBox = Hive.box<Task>('tasks');
    final allTasks = tasksBox.values.toList();
    
    if (_selectedPriorities.isEmpty && _selectedStatuses.isEmpty) {
      return allTasks.length;
    }
    
    return allTasks.where((task) {
      bool priorityMatch = _selectedPriorities.isEmpty || _selectedPriorities.contains(task.priority);
      bool statusMatch = _selectedStatuses.isEmpty || _selectedStatuses.contains(task.status);
      return priorityMatch && statusMatch;
    }).length;
  }

}